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
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/snow_render_worker.dart';
import 'package:cime/utils/avalanche_risk_utils.dart';

typedef BeraBulletinGetter = BeraBulletin? Function();

/// TileProvider dynamique pour la couche « Zones à risque » (BERA + pente + exposition)
/// rendu en 64×64 sur l'Isolate persistant partagé.
final class AvalancheRiskTileProvider extends TileProvider {
  AvalancheRiskTileProvider({
    required this.demService,
    required this.beraGetter,
  });

  final DemTileService demService;
  final BeraBulletinGetter beraGetter;

  @override
  bool get supportsCancelLoading => true;

  @override
  ImageProvider<Object> getImageWithCancelLoadingSupport(
    TileCoordinates coordinates,
    TileLayer options,
    Future<void> cancelLoading,
  ) {
    return _RiskTileImageProvider(
      z: coordinates.z,
      x: coordinates.x,
      y: coordinates.y,
      demService: demService,
      bera: beraGetter(),
      cancelLoading: cancelLoading,
    );
  }
}

final class _SafeRiskCompleter extends ImageStreamCompleter {
  _SafeRiskCompleter(Future<ImageInfo?> future) {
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
          context: ErrorDescription('resolving avalanche risk tile'),
          exception: error,
          stack: stack,
          silent: true,
        );
      }
    });
  }

  bool _disposed = false;
}

final class _RiskTileImageProvider
    extends ImageProvider<_RiskTileImageProvider> {
  const _RiskTileImageProvider({
    required this.z,
    required this.x,
    required this.y,
    required this.demService,
    required this.bera,
    required this.cancelLoading,
  });

  final int z;
  final int x;
  final int y;
  final DemTileService demService;
  final BeraBulletin? bera;
  final Future<void> cancelLoading;

  static final Uint8List _emptyRgba = Uint8List(4);

  @override
  Future<_RiskTileImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_RiskTileImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _RiskTileImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return _SafeRiskCompleter(_renderTile(key));
  }

  Future<ImageInfo?> _renderTile(_RiskTileImageProvider key) async {
    final activeBera = bera;
    if (activeBera == null ||
        activeBera.riskMax <= 0 ||
        z < DemTileService.minDemZoom ||
        z > DemTileService.maxDemZoom) {
      return _decodeRgbaImage(_emptyRgba, 1, 1);
    }

    const size = 128;
    final beraKey =
        '${activeBera.massifId}_${activeBera.riskMax}_${activeBera.riskLow}_${activeBera.riskHigh}_${activeBera.altitudeLimitM ?? 0}';
    final cacheKey = 'risk_${size}_${beraKey}_${z}_${x}_$y';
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
          return SnowRenderWorker.instance.renderRiskInIsolate(
            RiskTileRenderInput(
              pngBytes: pngBytes,
              z: z,
              y: y,
              bera: activeBera,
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
    return other is _RiskTileImageProvider &&
        other.z == z &&
        other.x == x &&
        other.y == y &&
        other.bera?.massifId == bera?.massifId &&
        other.bera?.riskMax == bera?.riskMax;
  }

  @override
  int get hashCode =>
      Object.hash(z, x, y, bera?.massifId, bera?.riskMax);
}
