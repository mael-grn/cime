// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/tile_cache_service.dart';

typedef RenderedThumbnail = ({Uint8List bytes, bool isComplete});

typedef _DecodedTile = ({int tx, int ty, ui.Image image});

/// Rend une miniature PNG 256×256 (fond Plan IGN + point ou tracé) en
/// séparant strictement la phase asynchrone (chargement/décodage des tuiles)
/// de la phase synchrone d'enregistrement `PictureRecorder`, et en conservant
/// toutes les textures `ui.Image` vivantes jusqu'à la fin de la rastérisation.
abstract final class TrackThumbnailRenderer {
  static const double _size = 256.0;
  static const int _sizePx = 256;

  static Future<RenderedThumbnail?> render({
    required Track track,
    required TileCacheService cacheService,
    required HttpTileClient httpClient,
  }) async {
    final pts = track.points;
    if (pts.isEmpty) return null;

    final bounds = _computeBounds(pts);
    final zoom = _computeOptimalZoom(pts, bounds);
    final centerWorld = latLngToWorldTile(
      bounds.centerLat,
      bounds.centerLng,
      zoom,
    );

    final minTileX = (centerWorld.$1 - 0.5).floor();
    final maxTileX = (centerWorld.$1 + 0.5).floor();
    final minTileY = (centerWorld.$2 - 0.5).floor();
    final maxTileY = (centerWorld.$2 + 0.5).floor();

    final expectedTileCount =
        (maxTileX - minTileX + 1) * (maxTileY - minTileY + 1);
    final decodedTiles = <_DecodedTile>[];

    ui.Picture? picture;
    ui.Image? rendered;
    try {
      // Phase 1 : téléchargement et décodage complet avant d'ouvrir le PictureRecorder.
      for (var ty = minTileY; ty <= maxTileY; ty++) {
        for (var tx = minTileX; tx <= maxTileX; tx++) {
          final tileBytes = await _loadTileBytes(
            cacheService: cacheService,
            httpClient: httpClient,
            zoom: zoom,
            tx: tx,
            ty: ty,
          );
          if (tileBytes == null || tileBytes.isEmpty) continue;

          final image = await _decodeTileImage(tileBytes);
          if (image != null) {
            decodedTiles.add((tx: tx, ty: ty, image: image));
          }
        }
      }

      if (decodedTiles.isEmpty) return null;

      // Phase 2 : enregistrement strictement synchrone pendant que toutes les
      // textures sources restent vivantes.
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(
        recorder,
        const ui.Rect.fromLTWH(0, 0, _size, _size),
      );

      // Fond opaque pour éviter toute mémoire framebuffer non initialisée
      // sur les surfaces offscreen Impeller/Vulkan.
      canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, _size, _size),
        ui.Paint()..color = AppColors.iceMistBlue,
      );

      for (final tile in decodedTiles) {
        final dstX = (_size * 0.5) + (tile.tx - centerWorld.$1) * _size;
        final dstY = (_size * 0.5) + (tile.ty - centerWorld.$2) * _size;
        canvas.drawImageRect(
          tile.image,
          ui.Rect.fromLTWH(
            0,
            0,
            tile.image.width.toDouble(),
            tile.image.height.toDouble(),
          ),
          ui.Rect.fromLTWH(dstX, dstY, _size, _size),
          ui.Paint()..filterQuality = ui.FilterQuality.medium,
        );
      }

      _drawTrackOverlay(canvas, pts, centerWorld, zoom);

      picture = recorder.endRecording();
      rendered = await picture.toImage(_sizePx, _sizePx);
      final pngData = await rendered.toByteData(format: ui.ImageByteFormat.png);
      final bytes = pngData?.buffer.asUint8List();
      if (bytes == null || bytes.isEmpty) return null;

      return (
        bytes: bytes,
        isComplete: decodedTiles.length == expectedTileCount,
      );
    } finally {
      rendered?.dispose();
      picture?.dispose();
      for (final tile in decodedTiles) {
        tile.image.dispose();
      }
    }
  }

  static Future<Uint8List?> _loadTileBytes({
    required TileCacheService cacheService,
    required HttpTileClient httpClient,
    required int zoom,
    required int tx,
    required int ty,
  }) async {
    final cached =
        cacheService.getMemoryTile(LayerType.planIgn.id, zoom, tx, ty) ??
            await cacheService.getTile(LayerType.planIgn.id, zoom, tx, ty);
    if (cached != null) return cached;

    try {
      final url = IgnConfig.buildWmtsUrl(
        layer: LayerType.planIgn.id,
        format: LayerType.planIgn.format,
        z: zoom,
        x: tx,
        y: ty,
      );
      final fetched = await httpClient.fetchTileBytes(
        url,
        priority: TileRequestPriority.background,
      );
      cacheService.queueTileSave(
        LayerType.planIgn.id,
        zoom,
        tx,
        ty,
        fetched,
      );
      return fetched;
    } catch (_) {
      return null;
    }
  }

  static Future<ui.Image?> _decodeTileImage(Uint8List bytes) async {
    ui.Codec? codec;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    } finally {
      codec?.dispose();
    }
  }

  static void _drawTrackOverlay(
    ui.Canvas canvas,
    List<ElevationPoint> pts,
    (double, double) centerWorld,
    int zoom,
  ) {
    ui.Offset toPixel(ElevationPoint pt) {
      final w = latLngToWorldTile(pt.lat, pt.lng, zoom);
      return ui.Offset(
        (_size * 0.5) + (w.$1 - centerWorld.$1) * _size,
        (_size * 0.5) + (w.$2 - centerWorld.$2) * _size,
      );
    }

    if (pts.length == 1) {
      final pos = toPixel(pts.first);
      canvas.drawCircle(pos, 8.0, ui.Paint()..color = AppColors.pureWhite);
      canvas.drawCircle(
        pos,
        5.5,
        ui.Paint()..color = AppColors.deepMidnightBlue,
      );
      return;
    }

    final path = ui.Path();
    final firstPx = toPixel(pts.first);
    path.moveTo(firstPx.dx, firstPx.dy);
    for (var i = 1; i < pts.length; i++) {
      final px = toPixel(pts[i]);
      path.lineTo(px.dx, px.dy);
    }
    canvas.drawPath(
      path,
      ui.Paint()
        ..color = AppColors.pureWhite
        ..strokeWidth = 6.5
        ..strokeCap = ui.StrokeCap.round
        ..strokeJoin = ui.StrokeJoin.round
        ..style = ui.PaintingStyle.stroke,
    );
    canvas.drawPath(
      path,
      ui.Paint()
        ..color = AppColors.deepMidnightBlue
        ..strokeWidth = 4.0
        ..strokeCap = ui.StrokeCap.round
        ..strokeJoin = ui.StrokeJoin.round
        ..style = ui.PaintingStyle.stroke,
    );
  }

  static ({
    double minLat,
    double maxLat,
    double minLng,
    double maxLng,
    double centerLat,
    double centerLng,
  }) _computeBounds(List<ElevationPoint> pts) {
    var minLat = pts.first.lat;
    var maxLat = pts.first.lat;
    var minLng = pts.first.lng;
    var maxLng = pts.first.lng;
    for (final pt in pts) {
      if (pt.lat < minLat) minLat = pt.lat;
      if (pt.lat > maxLat) maxLat = pt.lat;
      if (pt.lng < minLng) minLng = pt.lng;
      if (pt.lng > maxLng) maxLng = pt.lng;
    }
    return (
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
      centerLat: (minLat + maxLat) * 0.5,
      centerLng: (minLng + maxLng) * 0.5,
    );
  }

  static int _computeOptimalZoom(
    List<ElevationPoint> pts,
    ({
      double minLat,
      double maxLat,
      double minLng,
      double maxLng,
      double centerLat,
      double centerLng,
    }) bounds,
  ) {
    var zoom = 14;
    if (pts.length <= 1) return zoom;
    for (var z = 16; z >= 9; z--) {
      final nw = latLngToWorldTile(bounds.maxLat, bounds.minLng, z);
      final se = latLngToWorldTile(bounds.minLat, bounds.maxLng, z);
      final pxW = (se.$1 - nw.$1).abs() * _size;
      final pxH = (se.$2 - nw.$2).abs() * _size;
      if (math.max(pxW, pxH) <= _size * 0.68) {
        return z;
      }
      zoom = z;
    }
    return zoom;
  }

  static (double x, double y) latLngToWorldTile(
    double lat,
    double lng,
    int zoom,
  ) {
    final n = math.pow(2.0, zoom).toDouble();
    final latRad = lat * math.pi / 180.0;
    final x = ((lng + 180.0) / 360.0) * n;
    final y =
        (1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) *
            0.5 *
            n;
    return (x, y);
  }
}
