// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/models/snow_depth_curve.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/snow_render_worker.dart';
import 'package:cime/utils/dem_terrain_utils.dart';

typedef SnowDepthCurveGetter = SnowDepthCurve? Function();

/// TileProvider dynamique haute performance (hauteur de neige brute) :
/// - Résolution 64×64 (16× plus léger que 256×256, filtrage bilinéaire GPU lisse)
/// - Cache LRU en RAM + Isolate persistant unique + file LIFO sérialisée
/// - Gestion sûre du cycle de vie `ImageStreamCompleter` (zéro exception disposed, zéro fuite texture).
final class SnowOverlayTileProvider extends TileProvider {
  SnowOverlayTileProvider({
    required this.demService,
    required this.curveGetter,
  });

  final DemTileService demService;
  final SnowDepthCurveGetter curveGetter;

  @override
  bool get supportsCancelLoading => true;

  @override
  ImageProvider<Object> getImageWithCancelLoadingSupport(
    TileCoordinates coordinates,
    TileLayer options,
    Future<void> cancelLoading,
  ) {
    final curve = curveGetter();
    return _SnowTileImageProvider(
      z: coordinates.z,
      x: coordinates.x,
      y: coordinates.y,
      demService: demService,
      depthCurve: curve,
      cancelLoading: cancelLoading,
    );
  }
}

/// Completer sûr qui ignore l'image si le stream a déjà été libéré (évite `Bad state: Stream has been disposed`
/// et libère immédiatement la texture GPU orpheline).
final class _SafeOneFrameCompleter extends ImageStreamCompleter {
  _SafeOneFrameCompleter(Future<ImageInfo?> future) {
    addOnLastListenerRemovedCallback(() {
      _disposed = true;
    });
    future.then((ImageInfo? info) {
      if (info == null) return;
      if (_disposed) {
        info.dispose();
        return;
      }
      setImage(info);
    }, onError: (Object error, StackTrace stack) {
      if (!_disposed) {
        reportError(
          context: ErrorDescription('resolving snow overlay tile'),
          exception: error,
          stack: stack,
          silent: true,
        );
      }
    });
  }

  bool _disposed = false;
}

final class _SnowTileImageProvider
    extends ImageProvider<_SnowTileImageProvider> {
  const _SnowTileImageProvider({
    required this.z,
    required this.x,
    required this.y,
    required this.demService,
    required this.depthCurve,
    required this.cancelLoading,
  });

  final int z;
  final int x;
  final int y;
  final DemTileService demService;
  final SnowDepthCurve? depthCurve;
  final Future<void> cancelLoading;

  static final Uint8List _emptyRgba = Uint8List(4);

  @override
  Future<_SnowTileImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_SnowTileImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _SnowTileImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return _SafeOneFrameCompleter(_renderTile(key));
  }

  Future<ImageInfo?> _renderTile(_SnowTileImageProvider key) async {
    final activeCurve = depthCurve;
    if (activeCurve == null ||
        z < DemTileService.minDemZoom ||
        z > DemTileService.maxDemZoom) {
      return _decodeRgbaImage(_emptyRgba, 1, 1);
    }

    const size = DemTerrainUtils.fastRenderSize;
    final stamp = activeCurve.computedAtUtc.millisecondsSinceEpoch;
    final cacheKey = '${activeCurve.sectorKey}_${stamp}_depth_${z}_${x}_$y';
    final cachedRgba = SnowRenderWorker.instance.getCached(cacheKey);
    if (cachedRgba != null) {
      return _decodeRgbaImage(cachedRgba, size, size);
    }

    var cancelled = false;
    var loaded = false;
    cancelLoading.then((_) {
      cancelled = true;
      if (!loaded) PaintingBinding.instance.imageCache.evict(key);
    });

    try {
      final pngBytes = await demService.fetchDemPngTile(
        z: z,
        x: x,
        y: y,
        offlineOnly: activeCurve.isOfflinePack,
        cancelLoading: cancelLoading,
      );
      if (cancelled) {
        PaintingBinding.instance.imageCache.evict(key);
        return null;
      }
      if (pngBytes == null) {
        loaded = true;
        return await _decodeRgbaImage(_emptyRgba, 1, 1);
      }

      final rgba = await SnowRenderWorker.instance.runSerializedLifo<Uint8List>(
        isCancelled: () => cancelled,
        work: () async {
          if (cancelled) return null;
          return SnowRenderWorker.instance.renderInIsolate(
            SnowTileRenderInput(
              bilBytes: pngBytes,
              z: z,
              y: y,
              depthCurve: activeCurve,
              gridSize: size,
            ),
          );
        },
      );

      if (rgba == null || cancelled) {
        PaintingBinding.instance.imageCache.evict(key);
        return null;
      }

      SnowRenderWorker.instance.putCached(cacheKey, rgba);
      loaded = true;
      return await _decodeRgbaImage(rgba, size, size);
    } on TileCancelledException {
      PaintingBinding.instance.imageCache.evict(key);
      return null;
    } on TileDownloadException catch (e) {
      if (e.statusCode == 400 || e.statusCode == 404) {
        loaded = true;
        return _decodeRgbaImage(_emptyRgba, 1, 1);
      }
      PaintingBinding.instance.imageCache.evict(key);
      rethrow;
    } catch (_) {
      PaintingBinding.instance.imageCache.evict(key);
      rethrow;
    }
  }

  Future<ImageInfo> _decodeRgbaImage(Uint8List rgba, int width, int height) {
    final completer = Completer<ImageInfo>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      (ui.Image image) {
        if (!completer.isCompleted) {
          completer.complete(ImageInfo(image: image, scale: 1.0));
        } else {
          image.dispose();
        }
      },
    );
    return completer.future;
  }

  @override
  bool operator ==(Object other) {
    return other is _SnowTileImageProvider &&
        other.z == z &&
        other.x == x &&
        other.y == y &&
        other.depthCurve?.sectorKey == depthCurve?.sectorKey &&
        other.depthCurve?.computedAtUtc == depthCurve?.computedAtUtc;
  }

  @override
  int get hashCode => Object.hash(
        z,
        x,
        y,
        depthCurve?.sectorKey,
        depthCurve?.computedAtUtc,
      );
}
