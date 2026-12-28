// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/base_tile_coverage_tracker.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/services/tile_cache_service.dart';

/// Suivi léger des tuiles réseau en cours de chargement par couche (pour les loaders UI).
final class LayerLoadingTracker extends ChangeNotifier {
  LayerLoadingTracker._();

  static final LayerLoadingTracker instance = LayerLoadingTracker._();

  final Map<LayerType, int> _inFlight = <LayerType, int>{};

  bool isLoading(LayerType layer) => (_inFlight[layer] ?? 0) > 0;

  void begin(LayerType layer) {
    final prev = _inFlight[layer] ?? 0;
    _inFlight[layer] = prev + 1;
    if (prev == 0) notifyListeners();
  }

  void end(LayerType layer) {
    final prev = _inFlight[layer] ?? 0;
    if (prev <= 1) {
      _inFlight.remove(layer);
      if (prev == 1) notifyListeners();
    } else {
      _inFlight[layer] = prev - 1;
    }
  }
}

/// Regroupe les demandes d'annulation pour une même coordonnée de tuile.
/// N'annule réellement le chargement sous-jacent (et n'évince le cache d'images)
/// que lorsque TOUS les demandeurs actifs ont été disposés, éliminant ainsi la
/// race condition `ImageCache` × `cancelLoading` lors d'un zoom/pan aller-retour.
final class _TileCancelGroup {
  int activeCount = 0;
  bool loaded = false;
  final Completer<void> cancelCompleter = Completer<void>();

  bool get isCancelled => cancelCompleter.isCompleted;

  void triggerCancel() {
    if (!cancelCompleter.isCompleted) {
      cancelCompleter.complete();
    }
  }
}

/// TileProvider 100 % Offline-First haute performance avec annulation mutualisée
/// des tuiles hors écran et gestion stricte des erreurs pour `flutter_map`.
final class CachedIgnTileProvider extends TileProvider {
  CachedIgnTileProvider({
    required this.layer,
    required this.cacheService,
    required this.httpClient,
    this.strictDownloadedOnly,
  });

  final LayerType layer;
  final TileCacheService cacheService;
  final HttpTileClient httpClient;

  /// Quand `true`, ignore totalement la RAM, le cache temporaire et le réseau :
  /// n'affiche strictement que les tuiles téléchargées (`outing_tile_refs`).
  final bool Function()? strictDownloadedOnly;

  final Map<String, _TileCancelGroup> _cancelGroups =
      <String, _TileCancelGroup>{};

  @override
  bool get supportsCancelLoading => true;

  @override
  ImageProvider<Object> getImageWithCancelLoadingSupport(
    TileCoordinates coordinates,
    TileLayer options,
    Future<void> cancelLoading,
  ) {
    final strict = strictDownloadedOnly?.call() ?? false;
    BaseTileCoverageTracker.instance.recordRequestedZoom(layer, coordinates.z);
    final groupKey =
        '${layer.id}/${coordinates.z}/${coordinates.x}/${coordinates.y}/$strict';
    var group = _cancelGroups[groupKey];
    if (group == null || group.isCancelled || group.loaded) {
      group = _TileCancelGroup();
      _cancelGroups[groupKey] = group;
    }
    group.activeCount++;

    final provider = _CachedTileImageProvider(
      layer: layer,
      z: coordinates.z,
      x: coordinates.x,
      y: coordinates.y,
      cacheService: cacheService,
      httpClient: httpClient,
      cancelGroup: group,
      strictDownloadedOnly: strict,
      onGroupFinished: () {
        if (identical(_cancelGroups[groupKey], group)) {
          _cancelGroups.remove(groupKey);
        }
      },
    );

    final boundGroup = group;
    cancelLoading.then((_) {
      boundGroup.activeCount--;
      if (boundGroup.activeCount <= 0 && !boundGroup.loaded) {
        PaintingBinding.instance.imageCache.evict(provider);
        boundGroup.triggerCancel();
        if (identical(_cancelGroups[groupKey], boundGroup)) {
          _cancelGroups.remove(groupKey);
        }
      }
    });

    return provider;
  }
}

final class _CachedTileImageProvider
    extends ImageProvider<_CachedTileImageProvider> {
  const _CachedTileImageProvider({
    required this.layer,
    required this.z,
    required this.x,
    required this.y,
    required this.cacheService,
    required this.httpClient,
    required this.cancelGroup,
    required this.strictDownloadedOnly,
    required this.onGroupFinished,
  });

  final LayerType layer;
  final int z;
  final int x;
  final int y;
  final TileCacheService cacheService;
  final HttpTileClient httpClient;
  final _TileCancelGroup cancelGroup;
  final bool strictDownloadedOnly;
  final VoidCallback onGroupFinished;

  @override
  Future<_CachedTileImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_CachedTileImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _CachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
    );
  }

  Future<ui.Codec> _loadAsync(
    _CachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    try {
      // Mode hors-ligne strict : n'affiche QUE les tuiles explicitement
      // téléchargées, ignore RAM, cache temporaire et réseau.
      if (strictDownloadedOnly) {
        final downloaded =
            await cacheService.getDownloadedTile(layer.id, z, x, y);
        cancelGroup.loaded = true;
        if (downloaded != null) {
          BaseTileCoverageTracker.instance.markOpaqueLoaded(layer, z, x, y);
        } else {
          BaseTileCoverageTracker.instance.markMissing(layer, z, x, y);
        }
        return await _decodeBytes(
          decode,
          downloaded ?? TileProvider.transparentImage,
        );
      }

      // 1. L1 RAM synchrone (+ buffer d'écriture en attente)
      Uint8List? bytes = cacheService.getMemoryTile(layer.id, z, x, y);

      // 2. L2 SQLite WAL (file FIFO dédupliquée & annulable)
      if (bytes == null) {
        bytes = await cacheService.getTile(
          layer.id,
          z,
          x,
          y,
          cancelLoading: cancelGroup.cancelCompleter.future,
        );
        if (cancelGroup.isCancelled) {
          PaintingBinding.instance.imageCache.evict(key);
          return await _decodeBytes(decode, TileProvider.transparentImage);
        }
      }

      // 3. Réseau HTTP/2 & QUIC uniquement si absente localement.
      if (bytes == null) {
        LayerLoadingTracker.instance.begin(layer);
        try {
          final url = layer == LayerType.skiResorts
              ? IgnConfig.buildOpenSnowMapUrl(z: z, x: x, y: y)
              : IgnConfig.buildWmtsUrl(
                  layer: layer.id,
                  format: layer.format,
                  z: z,
                  x: x,
                  y: y,
                );
          bytes = await httpClient.fetchTileBytes(
            url,
            cancelLoading: cancelGroup.cancelCompleter.future,
            priority: TileRequestPriority.interactive,
          );
          cacheService.queueTileSave(layer.id, z, x, y, bytes);
        } on TileCancelledException {
          PaintingBinding.instance.imageCache.evict(key);
          return await _decodeBytes(decode, TileProvider.transparentImage);
        } on TileDownloadException catch (e) {
          if (e.statusCode == 400 || e.statusCode == 404) {
            cancelGroup.loaded = true;
            BaseTileCoverageTracker.instance.markMissing(layer, z, x, y);
            return await _decodeBytes(decode, TileProvider.transparentImage);
          }
          BaseTileCoverageTracker.instance.markMissing(layer, z, x, y);
          PaintingBinding.instance.imageCache.evict(key);
          rethrow;
        } catch (_) {
          BaseTileCoverageTracker.instance.markMissing(layer, z, x, y);
          PaintingBinding.instance.imageCache.evict(key);
          rethrow;
        } finally {
          LayerLoadingTracker.instance.end(layer);
        }
      }

      final codec = await _decodeBytes(decode, bytes);
      cancelGroup.loaded = true;
      BaseTileCoverageTracker.instance.markOpaqueLoaded(layer, z, x, y);
      return codec;
    } finally {
      onGroupFinished();
    }
  }

  Future<ui.Codec> _decodeBytes(
    ImageDecoderCallback decode,
    Uint8List bytes,
  ) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    return other is _CachedTileImageProvider &&
        other.layer == layer &&
        other.z == z &&
        other.x == x &&
        other.y == y &&
        other.strictDownloadedOnly == strictDownloadedOnly;
  }

  @override
  int get hashCode => Object.hash(layer, z, x, y, strictDownloadedOnly);
}
