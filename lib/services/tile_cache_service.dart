import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/offline_region.dart';
import 'package:cime/utils/geo_utils.dart';

typedef DownloadProgressCallback = void Function(int completed, int total);

/// Gestion du cache SQLite des tuiles IGN et pré-téléchargement rate-limité.
final class TileCacheService {
  TileCacheService({
    required LocalDatabase database,
    required HttpTileClient httpClient,
  })  : _db = database,
        _httpClient = httpClient;

  final LocalDatabase _db;
  final HttpTileClient _httpClient;

  Future<Uint8List?> getTile(String layer, int z, int x, int y) async {
    final db = await _db.database;
    final rows = await db.query(
      'tiles',
      columns: const <String>['data'],
      where: 'layer = ? AND z = ? AND x = ? AND y = ?',
      whereArgs: <Object>[layer, z, x, y],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['data'];
    return raw is Uint8List ? raw : null;
  }

  Future<void> saveTile(
    String layer,
    int z,
    int x,
    int y,
    Uint8List bytes,
  ) async {
    final db = await _db.database;
    await db.insert(
      'tiles',
      <String, Object?>{
        'layer': layer,
        'z': z,
        'x': x,
        'y': y,
        'data': bytes,
        'size_bytes': bytes.lengthInBytes,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> getTotalCacheSizeBytes() async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(size_bytes), 0) AS total FROM tiles',
    );
    final raw = rows.first['total'];
    return raw is num ? raw.toInt() : 0;
  }

  Future<List<OfflineRegion>> getRegions() async {
    final db = await _db.database;
    final rows = await db.query(
      'offline_regions',
      orderBy: 'created_at DESC',
    );
    return rows.map(OfflineRegion.fromMap).toList(growable: false);
  }

  Future<OfflineRegion> downloadRegion({
    required String id,
    required String name,
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
    required int minZoom,
    required int maxZoom,
    required List<LayerType> layers,
    DownloadProgressCallback? onProgress,
  }) async {
    final coords = GeoUtils.tilesInBounds(
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
      minZoom: minZoom,
      maxZoom: maxZoom,
    );

    final jobs = <(LayerType, TileCoord)>[
      for (final layer in layers)
        for (final coord in coords) (layer, coord),
    ];

    var completed = 0;
    var totalBytes = 0;
    final total = jobs.length;

    // Rate limiting strict : paquets de maxConcurrentDownloads requêtes max.
    const batchSize = IgnConfig.maxConcurrentDownloads;
    for (var i = 0; i < jobs.length; i += batchSize) {
      final end = (i + batchSize).clamp(0, jobs.length);
      final batch = jobs.sublist(i, end);

      final sizes = await Future.wait(
        batch.map((job) => _downloadSingleTile(job.$1, job.$2)),
      );
      for (final size in sizes) {
        totalBytes += size;
        completed++;
        onProgress?.call(completed, total);
      }
    }

    final region = OfflineRegion(
      id: id,
      name: name,
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
      minZoom: minZoom,
      maxZoom: maxZoom,
      tileCount: completed,
      sizeBytes: totalBytes,
      createdAt: DateTime.now(),
    );

    final db = await _db.database;
    await db.insert(
      'offline_regions',
      region.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return region;
  }

  Future<int> _downloadSingleTile(LayerType layer, TileCoord coord) async {
    final cached = await getTile(layer.id, coord.z, coord.x, coord.y);
    if (cached != null) return cached.lengthInBytes;
    try {
      final url = IgnConfig.buildWmtsUrl(
        layer: layer.id,
        format: layer.format,
        z: coord.z,
        x: coord.x,
        y: coord.y,
      );
      final bytes = await _httpClient.fetchTileBytes(url);
      await saveTile(layer.id, coord.z, coord.x, coord.y, bytes);
      return bytes.lengthInBytes;
    } catch (_) {
      return 0;
    }
  }

  Future<void> deleteRegion(String regionId) async {
    final db = await _db.database;
    await db.delete(
      'offline_regions',
      where: 'id = ?',
      whereArgs: <Object>[regionId],
    );
  }

  Future<void> clearAllTiles() async {
    final db = await _db.database;
    await db.delete('tiles');
    await db.delete('offline_regions');
  }
}
