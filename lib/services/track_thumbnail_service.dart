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
    return File(p.join(dir.path, '$safeId.png'));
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
    final spanDeg = math.max(maxLat - minLat, maxLng - minLng);

    final int zoom;
    if (pts.length <= 1 || spanDeg < 0.012) {
      zoom = 13;
    } else if (spanDeg < 0.03) {
      zoom = 12;
    } else if (spanDeg < 0.08) {
      zoom = 11;
    } else {
      zoom = 10;
    }

    final centerWorld = _latLngToWorldTile(centerLat, centerLng, zoom);
    final tileX = centerWorld.$1.floor();
    final tileY = centerWorld.$2.floor();

    // Charge la tuile Plan IGN (RAM -> SQLite -> réseau uniquement si absente).
    Uint8List? tileBytes =
        cacheService.getMemoryTile(LayerType.planIgn.id, zoom, tileX, tileY) ??
            await cacheService.getTile(LayerType.planIgn.id, zoom, tileX, tileY);
    if (tileBytes == null) {
      try {
        final url = IgnConfig.buildWmtsUrl(
          layer: LayerType.planIgn.id,
          format: LayerType.planIgn.format,
          z: zoom,
          x: tileX,
          y: tileY,
        );
        tileBytes = await httpClient.fetchTileBytes(url);
        cacheService.queueTileSave(
          LayerType.planIgn.id,
          zoom,
          tileX,
          tileY,
          tileBytes,
        );
      } catch (_) {
        return null;
      }
    }

    final codec = await ui.instantiateImageCodec(tileBytes);
    final frame = await codec.getNextFrame();
    final bgImage = frame.image;

    const size = 256.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, size, size));

    // Dessine la tuile IGN sur le canvas 256×256.
    canvas.drawImageRect(
      bgImage,
      ui.Rect.fromLTWH(
        0,
        0,
        bgImage.width.toDouble(),
        bgImage.height.toDouble(),
      ),
      const ui.Rect.fromLTWH(0, 0, size, size),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    bgImage.dispose();

    // Projette et dessine le tracé ou le point par-dessus.
    ui.Offset toPixel(ElevationPoint pt) {
      final w = _latLngToWorldTile(pt.lat, pt.lng, zoom);
      return ui.Offset((w.$1 - tileX) * size, (w.$2 - tileY) * size);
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
