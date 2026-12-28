// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/tile_cache_service.dart';

/// Génère et met en cache localement (RAM + fichier PNG `<appDir>/track_thumbnails/`)
/// une miniature statique 256×256 (fond Plan IGN + tracé ou point) par élément.
/// Élimine tout `FlutterMap` des listes et des épingles : zéro rechargement, zéro
/// appel réseau après génération, 100 % hors-ligne.
final class TrackThumbnailService {
  TrackThumbnailService._();

  static final TrackThumbnailService instance = TrackThumbnailService._();

  final Map<String, Uint8List> _memCache = <String, Uint8List>{};
  final Map<String, Future<Uint8List?>> _inFlight =
      <String, Future<Uint8List?>>{};
  Directory? _dir;

  /// Lecture synchrone L1 RAM (0 ms, évite tout flash lors des rebuilds).
  Uint8List? getMemory(String trackId) => _memCache[trackId];

  Future<Directory> _thumbDir() async {
    final existing = _dir;
    if (existing != null) return existing;
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'track_thumbnails'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _dir = dir;
    return dir;
  }

  Future<File> _fileFor(String trackId) async {
    final dir = await _thumbDir();
    final safeId = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File(p.join(dir.path, '${safeId}_v2.png'));
  }

  /// Retourne la miniature depuis la RAM, puis le disque, sinon la génère une fois.
  Future<Uint8List?> getOrGenerate({
    required Track track,
    required TileCacheService cacheService,
    required HttpTileClient httpClient,
  }) {
    final mem = _memCache[track.id];
    if (mem != null) return Future<Uint8List?>.value(mem);

    final running = _inFlight[track.id];
    if (running != null) return running;

    final future = _loadOrBuild(
      track: track,
      cacheService: cacheService,
      httpClient: httpClient,
    );
    _inFlight[track.id] = future;
    return future.whenComplete(() => _inFlight.remove(track.id));
  }

  Future<void> delete(String trackId) async {
    _memCache.remove(trackId);
    try {
      final file = await _fileFor(trackId);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> clearAll() async {
    _memCache.clear();
    try {
      final dir = await _thumbDir();
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File) {
            await entity.delete();
          }
        }
      }
    } catch (_) {}
  }

  Future<int> totalSizeBytes() async {
    try {
      final dir = await _thumbDir();
      if (!await dir.exists()) return 0;
      var total = 0;
      await for (final entity in dir.list()) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<Uint8List?> _loadOrBuild({
    required Track track,
    required TileCacheService cacheService,
    required HttpTileClient httpClient,
  }) async {
    try {
      final file = await _fileFor(track.id);
      if (await file.exists()) {
        final diskBytes = await file.readAsBytes();
        if (diskBytes.isNotEmpty) {
          _memCache[track.id] = diskBytes;
          return diskBytes;
        }
      }
    } catch (_) {}

    final generated = await _generatePng(
      track: track,
      cacheService: cacheService,
      httpClient: httpClient,
    );
    if (generated == null) return null;

    _memCache[track.id] = generated;
    try {
      final file = await _fileFor(track.id);
      await file.writeAsBytes(generated, flush: false);
    } catch (_) {}
    return generated;
  }

  Future<Uint8List?> _generatePng({
    required Track track,
    required TileCacheService cacheService,
    required HttpTileClient httpClient,
  }) async {
    final pts = track.points;
    if (pts.isEmpty) return null;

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

    final centerLat = (minLat + maxLat) * 0.5;
    final centerLng = (minLng + maxLng) * 0.5;

    // Choisit le zoom exact pour que le tracé occupe ~65 % du carré 256×256.
    const size = 256.0;
    int zoom = 14;
    if (pts.length > 1) {
      for (var z = 16; z >= 9; z--) {
        final nw = _latLngToWorldTile(maxLat, minLng, z);
        final se = _latLngToWorldTile(minLat, maxLng, z);
        final pxW = (se.$1 - nw.$1).abs() * size;
        final pxH = (se.$2 - nw.$2).abs() * size;
        if (math.max(pxW, pxH) <= size * 0.68) {
          zoom = z;
          break;
        }
        zoom = z;
      }
    }

    final centerWorld = _latLngToWorldTile(centerLat, centerLng, zoom);
    final minTileX = (centerWorld.$1 - 0.5).floor();
    final maxTileX = (centerWorld.$1 + 0.5).floor();
    final minTileY = (centerWorld.$2 - 0.5).floor();
    final maxTileY = (centerWorld.$2 + 0.5).floor();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, size, size));

    // Dessine les 1 à 4 tuiles couvrant le cadre exactement centré sur le tracé.
    var drewAnyTile = false;
    for (var ty = minTileY; ty <= maxTileY; ty++) {
      for (var tx = minTileX; tx <= maxTileX; tx++) {
        Uint8List? tileBytes =
            cacheService.getMemoryTile(LayerType.planIgn.id, zoom, tx, ty) ??
                await cacheService.getTile(LayerType.planIgn.id, zoom, tx, ty);
        if (tileBytes == null) {
          try {
            final url = IgnConfig.buildWmtsUrl(
              layer: LayerType.planIgn.id,
              format: LayerType.planIgn.format,
              z: zoom,
              x: tx,
              y: ty,
            );
            tileBytes = await httpClient.fetchTileBytes(
              url,
              priority: TileRequestPriority.background,
            );
            cacheService.queueTileSave(
              LayerType.planIgn.id,
              zoom,
              tx,
              ty,
              tileBytes,
            );
          } catch (_) {
            continue;
          }
        }
        final codec = await ui.instantiateImageCodec(tileBytes);
        final frame = await codec.getNextFrame();
        final tileImg = frame.image;
        final dstX = (size * 0.5) + (tx - centerWorld.$1) * size;
        final dstY = (size * 0.5) + (ty - centerWorld.$2) * size;
        canvas.drawImageRect(
          tileImg,
          ui.Rect.fromLTWH(
            0,
            0,
            tileImg.width.toDouble(),
            tileImg.height.toDouble(),
          ),
          ui.Rect.fromLTWH(dstX, dstY, size, size),
          ui.Paint()..filterQuality = ui.FilterQuality.medium,
        );
        tileImg.dispose();
        drewAnyTile = true;
      }
    }
    if (!drewAnyTile) return null;

    // Projette chaque point exactement par rapport au centre du canvas (128, 128).
    ui.Offset toPixel(ElevationPoint pt) {
      final w = _latLngToWorldTile(pt.lat, pt.lng, zoom);
      return ui.Offset(
        (size * 0.5) + (w.$1 - centerWorld.$1) * size,
        (size * 0.5) + (w.$2 - centerWorld.$2) * size,
      );
    }

    if (pts.length == 1) {
      final pos = toPixel(pts.first);
      canvas.drawCircle(
        pos,
        8.0,
        ui.Paint()..color = AppColors.pureWhite,
      );
      canvas.drawCircle(
        pos,
        5.5,
        ui.Paint()..color = AppColors.deepMidnightBlue,
      );
    } else {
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

    final picture = recorder.endRecording();
    final rendered = await picture.toImage(256, 256);
    final pngData = await rendered.toByteData(format: ui.ImageByteFormat.png);
    rendered.dispose();
    return pngData?.buffer.asUint8List();
  }

  static (double x, double y) _latLngToWorldTile(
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
