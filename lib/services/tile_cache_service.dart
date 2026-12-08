import 'dart:async';
import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/core/provider/tile_memory_cache.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/offline_region.dart';
import 'package:cime/utils/geo_utils.dart';

typedef DownloadProgressCallback = void Function(int completed, int total);

final class _PendingTileWrite {
  const _PendingTileWrite(
    this.layer,
    this.z,
    this.x,
    this.y,
    this.bytes, {
    required this.isDownloaded,
  });

  final String layer;
  final int z;
  final int x;
  final int y;
  final Uint8List bytes;
  final bool isDownloaded;
}

/// Cache 2 niveaux (L1 LRU RAM + L2 SQLite WAL avec écritures batchées).
final class TileCacheService {
  TileCacheService({
    required LocalDatabase database,
    required HttpTileClient httpClient,
    TileMemoryCache? memoryCache,
  })  : _db = database,
        _httpClient = httpClient,
        _memoryCache = memoryCache ?? TileMemoryCache();

  static const int _batchFlushThreshold = 25;
  static const Duration _batchFlushDelay = Duration(milliseconds: 400);

  final LocalDatabase _db;
  final HttpTileClient _httpClient;
  final TileMemoryCache _memoryCache;
  final List<_PendingTileWrite> _writeQueue = <_PendingTileWrite>[];
  Timer? _flushTimer;

  /// Lecture synchrone L1 RAM (zéro I/O disque).
  Uint8List? getMemoryTile(String layer, int z, int x, int y) {
    return _memoryCache.get(TileMemoryCache.keyOf(layer, z, x, y));
  }

  Future<Uint8List?> getTile(String layer, int z, int x, int y) async {
    final memKey = TileMemoryCache.keyOf(layer, z, x, y);
    final memHit = _memoryCache.get(memKey);
    if (memHit != null) return memHit;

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
    if (raw is Uint8List) {
      _memoryCache.put(memKey, raw);
      return raw;
    }
    return null;
  }

  /// Lecture stricte pour le mode hors-ligne : retourne uniquement les tuiles
  /// explicitement téléchargées (`is_downloaded = 1`), jamais le cache de navigation.
  Future<Uint8List?> getDownloadedTile(
    String layer,
    int z,
    int x,
    int y,
  ) async {
    final db = await _db.database;
    final rows = await db.query(
      'tiles',
      columns: const <String>['data'],
      where: 'layer = ? AND z = ? AND x = ? AND y = ? AND is_downloaded = 1',
      whereArgs: <Object>[layer, z, x, y],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['data'];
    return raw is Uint8List ? raw : null;
  }

  /// Met immédiatement en cache RAM et planifie l'écriture SQLite en batch
  /// sans jamais bloquer le décodage ni l'affichage de la tuile.
  void queueTileSave(
    String layer,
    int z,
    int x,
    int y,
    Uint8List bytes, {
    bool isDownloaded = false,
  }) {
    _memoryCache.put(TileMemoryCache.keyOf(layer, z, x, y), bytes);
    _writeQueue.add(
      _PendingTileWrite(layer, z, x, y, bytes, isDownloaded: isDownloaded),
    );

    if (_writeQueue.length >= _batchFlushThreshold) {
      unawaited(flushPendingWrites());
      return;
    }
    _flushTimer ??= Timer(_batchFlushDelay, () {
      _flushTimer = null;
      unawaited(flushPendingWrites());
    });
  }

  Future<void> flushPendingWrites() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_writeQueue.isEmpty) return;

    final items = List<_PendingTileWrite>.of(_writeQueue);
    _writeQueue.clear();

    try {
      final db = await _db.database;
      final now = DateTime.now().millisecondsSinceEpoch;
      final batch = db.batch();
      for (final item in items) {
        batch.rawInsert(
          '''
          INSERT INTO tiles (layer, z, x, y, data, size_bytes, updated_at, is_downloaded)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?)
          ON CONFLICT(layer, z, x, y) DO UPDATE SET
            data = excluded.data,
            size_bytes = excluded.size_bytes,
            updated_at = excluded.updated_at,
            is_downloaded = MAX(tiles.is_downloaded, excluded.is_downloaded)
          ''',
          <Object>[
            item.layer,
            item.z,
            item.x,
            item.y,
            item.bytes,
            item.bytes.lengthInBytes,
            now,
            item.isDownloaded ? 1 : 0,
          ],
        );
      }
      await batch.commit(noResult: true);
    } catch (_) {
      // Échec disque non bloquant : la tuile reste en cache RAM L1.
    }
  }

  Future<int> getTotalCacheSizeBytes() async {
    await flushPendingWrites();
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
    void Function(int completed, int total, int downloadedBytes)? onByteProgress,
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
        onByteProgress?.call(completed, total, totalBytes);
      }
    }

    await flushPendingWrites();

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
    if (cached != null) {
      // Marque la tuile déjà en cache comme officiellement téléchargée hors-ligne.
      queueTileSave(
        layer.id,
        coord.z,
        coord.x,
        coord.y,
        cached,
        isDownloaded: true,
      );
      return cached.lengthInBytes;
    }
    try {
      final url = IgnConfig.buildWmtsUrl(
        layer: layer.id,
        format: layer.format,
        z: coord.z,
        x: coord.x,
        y: coord.y,
      );
      final bytes = await _httpClient.fetchTileBytes(url);
      queueTileSave(
        layer.id,
        coord.z,
        coord.x,
        coord.y,
        bytes,
        isDownloaded: true,
      );
      return bytes.lengthInBytes;
    } catch (_) {
      return 0;
    }
  }

  Future<void> deleteRegion(String regionId) async {
    final db = await _db.database;
    final rows = await db.query(
      'offline_regions',
      where: 'id = ?',
      whereArgs: <Object>[regionId],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      final region = OfflineRegion.fromMap(rows.first);
      final coords = GeoUtils.tilesInBounds(
        minLat: region.minLat,
        maxLat: region.maxLat,
        minLng: region.minLng,
        maxLng: region.maxLng,
        minZoom: region.minZoom,
        maxZoom: region.maxZoom,
      );
      final batch = db.batch();
      for (final coord in coords) {
        batch.update(
          'tiles',
          const <String, Object?>{'is_downloaded': 0},
          where: 'z = ? AND x = ? AND y = ?',
          whereArgs: <Object>[coord.z, coord.x, coord.y],
        );
      }
      await batch.commit(noResult: true);
    }
    await db.delete(
      'offline_regions',
      where: 'id = ?',
      whereArgs: <Object>[regionId],
    );
  }

  Future<void> clearAllTiles() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    _writeQueue.clear();
    _memoryCache.clear();
    final db = await _db.database;
    await db.delete('tiles');
    await db.delete('offline_regions');
  }
}
