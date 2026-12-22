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

final class _PendingTileRead {
  _PendingTileRead(this.layer, this.z, this.x, this.y);

  final String layer;
  final int z;
  final int x;
  final int y;
  final Completer<Uint8List?> completer = Completer<Uint8List?>();
  bool isCancelled = false;
}

/// Cache 2 niveaux (L1 LRU RAM + L2 SQLite WAL avec file de lecture LIFO annulable
/// et écritures batchées différées hors lecture active).
final class TileCacheService {
  TileCacheService({
    required LocalDatabase database,
    required HttpTileClient httpClient,
    TileMemoryCache? memoryCache,
  })  : _db = database,
        _httpClient = httpClient,
        _memoryCache = memoryCache ?? TileMemoryCache();

  static const int _batchFlushThreshold = 60;
  static const Duration _batchFlushDelay = Duration(milliseconds: 1400);
  static const int _maxConcurrentReads = 2;

  final LocalDatabase _db;
  final HttpTileClient _httpClient;
  final TileMemoryCache _memoryCache;
  final List<_PendingTileRead> _readQueue = <_PendingTileRead>[];
  int _activeReads = 0;
  final List<_PendingTileWrite> _writeQueue = <_PendingTileWrite>[];
  Timer? _flushTimer;

  /// Lecture synchrone L1 RAM (zéro I/O disque).
  Uint8List? getMemoryTile(String layer, int z, int x, int y) {
    return _memoryCache.get(TileMemoryCache.keyOf(layer, z, x, y));
  }

  Future<Uint8List?> getTile(
    String layer,
    int z,
    int x,
    int y, {
    Future<void>? cancelLoading,
  }) {
    final memKey = TileMemoryCache.keyOf(layer, z, x, y);
    final memHit = _memoryCache.get(memKey);
    if (memHit != null) return Future<Uint8List?>.value(memHit);

    final job = _PendingTileRead(layer, z, x, y);
    cancelLoading?.then((_) {
      job.isCancelled = true;
      if (_readQueue.remove(job) && !job.completer.isCompleted) {
        job.completer.complete(null);
      }
    });

    _readQueue.add(job);
    _pumpReadQueue();
    return job.completer.future;
  }

  void _pumpReadQueue() {
    while (_activeReads < _maxConcurrentReads && _readQueue.isNotEmpty) {
      // LIFO : les tuiles actuellement visibles à l'écran passent en premier.
      final job = _readQueue.removeLast();
      if (job.isCancelled) {
        if (!job.completer.isCompleted) job.completer.complete(null);
        continue;
      }

      _activeReads++;
      _readFromSqlite(job).then(
        (bytes) {
          if (!job.completer.isCompleted) job.completer.complete(bytes);
        },
        onError: (Object err, StackTrace st) {
          if (!job.completer.isCompleted) job.completer.complete(null);
        },
      ).whenComplete(() {
        _activeReads--;
        _pumpReadQueue();
      });
    }
  }

  Future<Uint8List?> _readFromSqlite(_PendingTileRead job) async {
    if (job.isCancelled) return null;
    final memKey = TileMemoryCache.keyOf(job.layer, job.z, job.x, job.y);
    final memHit = _memoryCache.get(memKey);
    if (memHit != null) return memHit;

    final db = await _db.database;
    final rows = await db.query(
      'tiles',
      columns: const <String>['data'],
      where: 'layer = ? AND z = ? AND x = ? AND y = ?',
      whereArgs: <Object>[job.layer, job.z, job.x, job.y],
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

  /// Calcule le poids réel et le nombre de tuiles du cache temporaire et des
  /// zones hors-ligne téléchargées.
  Future<TileStorageStats> getStorageStats() async {
    await flushPendingWrites();
    final db = await _db.database;
    final rows = await db.rawQuery('''
      SELECT
        is_downloaded,
        COALESCE(SUM(size_bytes), 0) AS total_bytes,
        COUNT(*) AS tile_count
      FROM tiles
      GROUP BY is_downloaded
    ''');
    var tempBytes = 0;
    var tempCount = 0;
    var dlBytes = 0;
    var dlCount = 0;
    for (final row in rows) {
      final isDl = (row['is_downloaded'] as int?) == 1;
      final bytes = (row['total_bytes'] as int?) ?? 0;
      final count = (row['tile_count'] as int?) ?? 0;
      if (isDl) {
        dlBytes = bytes;
        dlCount = count;
      } else {
        tempBytes = bytes;
        tempCount = count;
      }
    }
    return TileStorageStats(
      tempBytes: tempBytes,
      tempTileCount: tempCount,
      downloadedBytes: dlBytes,
      downloadedTileCount: dlCount,
    );
  }

  /// Vide uniquement le cache temporaire de navigation (`is_downloaded = 0`)
  /// sans toucher aux cartes hors-ligne téléchargées.
  Future<void> clearTemporaryCache() async {
    await flushPendingWrites();
    _memoryCache.clear();
    final db = await _db.database;
    await db.delete('tiles', where: 'is_downloaded = 0');
  }

  /// Supprime uniquement les cartes hors-ligne téléchargées (`is_downloaded = 1`).
  Future<void> clearDownloadedTiles() async {
    await flushPendingWrites();
    _memoryCache.clear();
    final db = await _db.database;
    await db.delete('tiles', where: 'is_downloaded = 1');
    await db.delete('offline_regions');
  }

  /// Purge les plus anciennes tuiles temporaires si elles dépassent `limitMb`.
  Future<void> pruneTemporaryCacheToLimit(int limitMb) async {
    final limitBytes = limitMb * 1024 * 1024;
    final stats = await getStorageStats();
    if (stats.tempBytes <= limitBytes) return;

    final db = await _db.database;
    final toFree = stats.tempBytes - limitBytes;
    final oldest = await db.query(
      'tiles',
      columns: const <String>['layer', 'z', 'x', 'y', 'size_bytes'],
      where: 'is_downloaded = 0',
      orderBy: 'updated_at ASC',
    );
    var freed = 0;
    final batch = db.batch();
    for (final row in oldest) {
      if (freed >= toFree) break;
      batch.delete(
        'tiles',
        where: 'layer = ? AND z = ? AND x = ? AND y = ?',
        whereArgs: <Object>[
          row['layer'] as Object,
          row['z'] as Object,
          row['x'] as Object,
          row['y'] as Object,
        ],
      );
      freed += (row['size_bytes'] as int?) ?? 0;
    }
    await batch.commit(noResult: true);
    _memoryCache.clear();
  }
}

/// Statistiques réelles d'occupation du stockage local des tuiles.
final class TileStorageStats {
  const TileStorageStats({
    required this.tempBytes,
    required this.tempTileCount,
    required this.downloadedBytes,
    required this.downloadedTileCount,
  });

  final int tempBytes;
  final int tempTileCount;
  final int downloadedBytes;
  final int downloadedTileCount;

  int get totalBytes => tempBytes + downloadedBytes;
}
