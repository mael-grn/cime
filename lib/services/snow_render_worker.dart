// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:collection';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:cime/utils/avalanche_risk_utils.dart';
import 'package:cime/utils/dem_terrain_utils.dart';

final class _WorkerRequest {
  const _WorkerRequest(this.id, this.input);

  final int id;
  final SnowTileRenderInput input;
}

final class _RiskWorkerRequest {
  const _RiskWorkerRequest(this.id, this.input);

  final int id;
  final RiskTileRenderInput input;
}

final class _WorkerResponse {
  const _WorkerResponse(this.id, this.rgba);

  final int id;
  final TransferableTypedData rgba;
}

/// Worker Isolate persistant unique + cache LRU RAM (max ~6 Mo) pour le rendu neige.
/// Évite totalement le spawn/destroy de `compute()` et les pics CPU/GPU/thermiques.
final class SnowRenderWorker {
  SnowRenderWorker._();

  static final SnowRenderWorker instance = SnowRenderWorker._();

  static const int _maxCacheEntries = 96; // 96 × 64 Ko ≈ 6 Mo

  final LinkedHashMap<String, Uint8List> _lru =
      LinkedHashMap<String, Uint8List>();
  final Map<int, Completer<Uint8List>> _pending = <int, Completer<Uint8List>>{};
  final List<_SerialJob> _queue = <_SerialJob>[];

  Isolate? _isolate;
  SendPort? _sendPort;
  ReceivePort? _receivePort;
  Future<void>? _starting;
  bool _pumping = false;
  int _nextId = 1;

  Uint8List? getCached(String cacheKey) {
    final hit = _lru.remove(cacheKey);
    if (hit != null) {
      _lru[cacheKey] = hit;
    }
    return hit;
  }

  void putCached(String cacheKey, Uint8List rgba) {
    _lru.remove(cacheKey);
    _lru[cacheKey] = rgba;
    while (_lru.length > _maxCacheEntries) {
      _lru.remove(_lru.keys.first);
    }
  }

  void clearCache() {
    _lru.clear();
  }

  /// Exécute une tâche sérialisée en priorité LIFO (les tuiles visibles passent en premier,
  /// les tuiles annulées hors écran sont abandonnées sans aucun travail GPU/CPU).
  Future<T?> runSerializedLifo<T>({
    required Future<T?> Function() work,
    required bool Function() isCancelled,
  }) {
    final completer = Completer<T?>();
    _queue.add(
      _SerialJob(
        isCancelled: isCancelled,
        execute: () async {
          if (isCancelled()) {
            if (!completer.isCompleted) completer.complete(null);
            return;
          }
          try {
            final res = await work();
            if (!completer.isCompleted) completer.complete(res);
          } catch (e, st) {
            if (!completer.isCompleted) completer.completeError(e, st);
          }
        },
      ),
    );
    _pumpQueue();
    return completer.future;
  }

  /// Rend une tuile Terrarium PNG -> Neige RGBA sur l'Isolate persistant unique (100 % CPU).
  Future<Uint8List> renderInIsolate(SnowTileRenderInput input) async {
    await _ensureStarted();
    final port = _sendPort;
    if (port == null) {
      return DemTerrainUtils.renderSnowTileFromTerrariumPng(input);
    }
    final id = _nextId++;
    final completer = Completer<Uint8List>();
    _pending[id] = completer;
    port.send(_WorkerRequest(id, input));
    return completer.future;
  }

  /// Rend une tuile Terrarium PNG -> Zones à risque RGBA sur l'Isolate persistant unique.
  Future<Uint8List> renderRiskInIsolate(RiskTileRenderInput input) async {
    await _ensureStarted();
    final port = _sendPort;
    if (port == null) {
      return AvalancheRiskUtils.renderRiskTileFromTerrariumPng(input);
    }
    final id = _nextId++;
    final completer = Completer<Uint8List>();
    _pending[id] = completer;
    port.send(_RiskWorkerRequest(id, input));
    return completer.future;
  }

  void _pumpQueue() {
    if (_pumping) return;
    _pumping = true;
    Future<void>(() async {
      try {
        while (_queue.isNotEmpty) {
          // LIFO : traite en priorité les tuiles actuellement à l'écran.
          final job = _queue.removeLast();
          if (job.isCancelled()) {
            await job.execute();
            continue;
          }
          await job.execute();
        }
      } finally {
        _pumping = false;
        if (_queue.isNotEmpty) _pumpQueue();
      }
    });
  }

  Future<void> _ensureStarted() {
    if (_sendPort != null) return Future<void>.value();
    final existing = _starting;
    if (existing != null) return existing;

    final future = _spawn();
    _starting = future;
    return future.whenComplete(() => _starting = null);
  }

  Future<void> _spawn() async {
    final ready = Completer<SendPort>();
    final receive = ReceivePort();
    _receivePort = receive;

    receive.listen((Object? message) {
      if (message is SendPort) {
        if (!ready.isCompleted) ready.complete(message);
      } else if (message is _WorkerResponse) {
        final completer = _pending.remove(message.id);
        if (completer != null && !completer.isCompleted) {
          completer.complete(message.rgba.materialize().asUint8List());
        }
      }
    });

    _isolate = await Isolate.spawn<SendPort>(
      _workerEntryPoint,
      receive.sendPort,
      debugName: 'cime_snow_worker',
    );
    _sendPort = await ready.future;
  }

  static void _workerEntryPoint(SendPort mainPort) {
    final workerReceive = ReceivePort();
    mainPort.send(workerReceive.sendPort);

    workerReceive.listen((Object? message) {
      if (message is _WorkerRequest) {
        final rgba = DemTerrainUtils.renderSnowTileFromTerrariumPng(
          message.input,
        );
        mainPort.send(
          _WorkerResponse(
            message.id,
            TransferableTypedData.fromList(<TypedData>[rgba]),
          ),
        );
      } else if (message is _RiskWorkerRequest) {
        final rgba = AvalancheRiskUtils.renderRiskTileFromTerrariumPng(
          message.input,
        );
        mainPort.send(
          _WorkerResponse(
            message.id,
            TransferableTypedData.fromList(<TypedData>[rgba]),
          ),
        );
      }
    });
  }

  void dispose() {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _receivePort?.close();
    _receivePort = null;
    _sendPort = null;
    _lru.clear();
  }
}

final class _SerialJob {
  const _SerialJob({
    required this.isCancelled,
    required this.execute,
  });

  final bool Function() isCancelled;
  final Future<void> Function() execute;
}
