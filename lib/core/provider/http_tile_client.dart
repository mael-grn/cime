// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';
import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:http/http.dart' as http;
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/exceptions/cime_exception.dart';

/// Priorité d'une requête de tuile : les tuiles interactives visibles à l'écran
/// passent toujours avant les téléchargements hors-ligne et vignettes.
enum TileRequestPriority {
  interactive,
  background,
}

final class _TileJob {
  _TileJob(this.url, this.host, this.priority);

  final String url;
  final String host;
  TileRequestPriority priority;
  final Set<Completer<Uint8List>> subscribers = <Completer<Uint8List>>{};
  final Completer<void> abortCompleter = Completer<void>();
  bool isCancelled = false;
  bool isRunning = false;

  void abort() {
    isCancelled = true;
    if (!abortCompleter.isCompleted) {
      abortCompleter.complete();
    }
  }
}

/// Client HTTP/2 & QUIC natif avec :
/// - déduplication en vol par URL avec comptage de références
/// - files FIFO par priorité (interactif > arrière-plan) et par hôte (zéro famine)
/// - annulation réelle (`AbortableRequest`) + fermeture propre des streams.
final class HttpTileClient {
  HttpTileClient({http.Client? client})
      : _client = client ?? _createNativeClient();

  static const int _maxConcurrentPerHost = 12;
  static const int _maxBackgroundPerHost = 6;

  final http.Client _client;
  final Map<String, _TileJob> _inFlightByUrl = <String, _TileJob>{};
  final Map<String, Queue<_TileJob>> _interactiveQueues =
      <String, Queue<_TileJob>>{};
  final Map<String, Queue<_TileJob>> _backgroundQueues =
      <String, Queue<_TileJob>>{};
  final Map<String, int> _activeByHost = <String, int>{};
  final Map<String, int> _activeBgByHost = <String, int>{};

  static http.Client _createNativeClient() {
    if (Platform.isAndroid) {
      final engine = CronetEngine.build(
        cacheMode: CacheMode.disabled,
        enableHttp2: true,
        enableQuic: true,
        userAgent: IgnConfig.userAgent,
      );
      return CronetClient.fromCronetEngine(engine, closeEngine: true);
    }
    if (Platform.isIOS || Platform.isMacOS) {
      final config = URLSessionConfiguration.ephemeralSessionConfiguration();
      return CupertinoClient.fromSessionConfiguration(config);
    }
    return http.Client();
  }

  /// Télécharge une tuile en mutualisant les requêtes identiques en vol.
  /// L'annulation d'un appelant ne coupe la requête réseau que si aucun autre
  /// appelant actif n'attend encore cette même URL.
  Future<Uint8List> fetchTileBytes(
    String url, {
    Future<void>? cancelLoading,
    TileRequestPriority priority = TileRequestPriority.interactive,
  }) {
    final caller = Completer<Uint8List>();
    final host = Uri.parse(url).host;

    var job = _inFlightByUrl[url];
    if (job != null && !job.isCancelled) {
      job.subscribers.add(caller);
      // Promotion si un appelant interactif rejoint un job d'arrière-plan en attente.
      if (priority == TileRequestPriority.interactive &&
          job.priority == TileRequestPriority.background &&
          !job.isRunning) {
        _backgroundQueues[host]?.remove(job);
        job.priority = TileRequestPriority.interactive;
        _queueFor(host, TileRequestPriority.interactive).addLast(job);
      }
    } else {
      job = _TileJob(url, host, priority)..subscribers.add(caller);
      _inFlightByUrl[url] = job;
      _queueFor(host, priority).addLast(job);
    }

    final boundJob = job;
    cancelLoading?.then((_) {
      if (!boundJob.subscribers.remove(caller)) return;
      if (!caller.isCompleted) {
        caller.completeError(const TileCancelledException());
      }
      if (boundJob.subscribers.isEmpty) {
        _cancelJob(boundJob);
      }
    });

    _pumpHost(host);
    return caller.future;
  }

  Queue<_TileJob> _queueFor(String host, TileRequestPriority priority) {
    final map = priority == TileRequestPriority.interactive
        ? _interactiveQueues
        : _backgroundQueues;
    return map.putIfAbsent(host, () => Queue<_TileJob>());
  }

  void _cancelJob(_TileJob job) {
    job.abort();
    if (_inFlightByUrl[job.url] == job) {
      _inFlightByUrl.remove(job.url);
    }
    if (!job.isRunning) {
      _interactiveQueues[job.host]?.remove(job);
      _backgroundQueues[job.host]?.remove(job);
    }
  }

  void _pumpHost(String host) {
    final interactiveQ = _interactiveQueues[host];
    final backgroundQ = _backgroundQueues[host];

    while ((_activeByHost[host] ?? 0) < _maxConcurrentPerHost) {
      _TileJob? job;
      if (interactiveQ != null && interactiveQ.isNotEmpty) {
        job = interactiveQ.removeFirst();
      } else if (backgroundQ != null &&
          backgroundQ.isNotEmpty &&
          (_activeBgByHost[host] ?? 0) < _maxBackgroundPerHost) {
        job = backgroundQ.removeFirst();
      } else {
        break;
      }

      if (job.isCancelled || job.subscribers.isEmpty) {
        _cancelJob(job);
        continue;
      }

      job.isRunning = true;
      final isBg = job.priority == TileRequestPriority.background;
      _activeByHost[host] = (_activeByHost[host] ?? 0) + 1;
      if (isBg) {
        _activeBgByHost[host] = (_activeBgByHost[host] ?? 0) + 1;
      }

      final activeJob = job;
      _executeWithRetry(activeJob).then(
        (bytes) {
          if (_inFlightByUrl[activeJob.url] == activeJob) {
            _inFlightByUrl.remove(activeJob.url);
          }
          for (final sub in List<Completer<Uint8List>>.of(activeJob.subscribers)) {
            if (!sub.isCompleted) sub.complete(bytes);
          }
          activeJob.subscribers.clear();
        },
        onError: (Object err, StackTrace st) {
          if (_inFlightByUrl[activeJob.url] == activeJob) {
            _inFlightByUrl.remove(activeJob.url);
          }
          for (final sub in List<Completer<Uint8List>>.of(activeJob.subscribers)) {
            if (!sub.isCompleted) sub.completeError(err, st);
          }
          activeJob.subscribers.clear();
        },
      ).whenComplete(() {
        final cur = _activeByHost[host] ?? 1;
        if (cur <= 1) {
          _activeByHost.remove(host);
        } else {
          _activeByHost[host] = cur - 1;
        }
        if (isBg) {
          final curBg = _activeBgByHost[host] ?? 1;
          if (curBg <= 1) {
            _activeBgByHost.remove(host);
          } else {
            _activeBgByHost[host] = curBg - 1;
          }
        }
        _pumpHost(host);
      });
    }
  }

  Future<Uint8List> _executeWithRetry(_TileJob job) async {
    const backoffMs = <int>[250, 650];

    for (var attempt = 0; attempt <= backoffMs.length; attempt++) {
      if (job.isCancelled) {
        throw const TileCancelledException();
      }
      final attemptAbort = Completer<void>();
      void triggerAttemptAbort() {
        if (!attemptAbort.isCompleted) attemptAbort.complete();
      }

      unawaited(job.abortCompleter.future.then((_) => triggerAttemptAbort()));

      try {
        final request = http.AbortableRequest(
          'GET',
          Uri.parse(job.url),
          abortTrigger: attemptAbort.future,
        )..headers['User-Agent'] = IgnConfig.userAgent;

        final streamed =
            await _client.send(request).timeout(IgnConfig.tileRequestTimeout);
        if (job.isCancelled) {
          unawaited(streamed.stream.listen((_) {}).cancel());
          throw const TileCancelledException();
        }
        final response = await http.Response.fromStream(streamed)
            .timeout(IgnConfig.tileRequestTimeout);

        if (response.statusCode == 200) {
          return response.bodyBytes;
        }
        if ((response.statusCode == 429 || response.statusCode == 503) &&
            attempt < backoffMs.length) {
          await _delayUnlessCancelled(job, backoffMs[attempt]);
          continue;
        }
        throw TileDownloadException(
          'HTTP ${response.statusCode} sur ${job.url}',
          statusCode: response.statusCode,
        );
      } on TileCancelledException {
        rethrow;
      } on TileDownloadException {
        rethrow;
      } on http.RequestAbortedException {
        if (job.isCancelled) {
          throw const TileCancelledException();
        }
        throw const TileDownloadException('Requête tuile interrompue');
      } on TimeoutException catch (e) {
        triggerAttemptAbort();
        if (job.isCancelled) {
          throw const TileCancelledException();
        }
        if (attempt < backoffMs.length) {
          await _delayUnlessCancelled(job, backoffMs[attempt]);
          continue;
        }
        throw TileDownloadException('Timeout tuile IGN', cause: e);
      } catch (e) {
        if (job.isCancelled) {
          throw const TileCancelledException();
        }
        throw TileDownloadException('Erreur réseau tuile IGN', cause: e);
      }
    }
    throw const TileDownloadException('Échec téléchargement tuile IGN');
  }

  Future<void> _delayUnlessCancelled(_TileJob job, int ms) {
    return Future.any<void>(<Future<void>>[
      Future<void>.delayed(Duration(milliseconds: ms)),
      job.abortCompleter.future,
    ]);
  }

  void dispose() => _client.close();
}
