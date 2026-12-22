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
  static const int _maxConcurrentReads = 4;
  static const int _livePruneCheckBytes = 10 * 1024 * 1024;
  static const double _pruneHysteresisRatio = 0.90;

  final LocalDatabase _db;
  final HttpTileClient _httpClient;
  final TileMemoryCache _memoryCache;
  final List<_PendingTileRead> _readQueue = <_PendingTileRead>[];
  int _activeReads = 0;
  final List<_PendingTileWrite> _writeQueue = <_PendingTileWrite>[];
  Timer? _flushTimer;
  int? _tempCacheLimitMb;
  int _tempBytesWrittenSincePrune = 0;
  bool _isPruning = false;

  /// Met à jour la limite de cache temporaire utilisée par la purge automatique à chaud.
  void setTemporaryCacheLimitMb(int limitMb) {
    _tempCacheLimitMb = limitMb > 0 ? limitMb : null;
  }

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
      var writtenTempBytes = 0;
      for (final item in items) {
        if (!item.isDownloaded) {
          writtenTempBytes += item.bytes.lengthInBytes;
        }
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

      final limitMb = _tempCacheLimitMb;
      if (limitMb != null && writtenTempBytes > 0) {
        _tempBytesWrittenSincePrune += writtenTempBytes;
        if (_tempBytesWrittenSincePrune >= _livePruneCheckBytes && !_isPruning) {
          _tempBytesWrittenSincePrune = 0;
          unawaited(
            _pruneTemporaryCache(limitMb, targetRatio: _pruneHysteresisRatio),
          );
        }
      }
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
    bool includeDem = false,
    bool Function()? isCancelled,
    DownloadProgressCallback? onProgress,
    void Function(int completed, int total, int downloadedBytes)? onByteProgress,
    void Function(int networkRequests, int cacheHits)? onRequestStats,
  }) async {
    final baseCoords = GeoUtils.tilesInBounds(
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
      minZoom: minZoom,
      maxZoom: maxZoom,
    );
    // Les calques vectoriels/overlay (pentes, traces, pistes) sont pleinement lisibles
    // jusqu'à z=15 : les plafonner divise par ~4 leur nombre de requêtes (192 tuiles économisées / zone).
    final overlayMaxZoom = maxZoom > 15 ? 15 : maxZoom;
    final overlayCoords = overlayMaxZoom < maxZoom
        ? GeoUtils.tilesInBounds(
            minLat: minLat,
            maxLat: maxLat,
            minLng: minLng,
            maxLng: maxLng,
            minZoom: minZoom,
            maxZoom: overlayMaxZoom,
          )
        : baseCoords;

    final demCoords = includeDem
        ? GeoUtils.tilesInBounds(
            minLat: minLat,
            maxLat: maxLat,
            minLng: minLng,
            maxLng: maxLng,
            minZoom: 12,
            maxZoom: 13,
          )
        : const <TileCoord>[];

    final jobs = <(String layerId, String url, TileCoord coord)>[
      for (final layer in layers)
        for (final coord in (layer == LayerType.planIgn ||
                layer == LayerType.ortho)
            ? baseCoords
            : overlayCoords)
          (
            layer.id,
            layer == LayerType.skiResorts
                ? IgnConfig.buildOpenSnowMapUrl(
                    z: coord.z,
                    x: coord.x,
                    y: coord.y,
                  )
                : IgnConfig.buildWmtsUrl(
                    layer: layer.id,
                    format: layer.format,
                    z: coord.z,
                    x: coord.x,
                    y: coord.y,
                  ),
            coord,
          ),
      for (final coord in demCoords)
        (
          IgnConfig.terrariumDemLayer,
          IgnConfig.buildTerrariumUrl(z: coord.z, x: coord.x, y: coord.y),
          coord,
        ),
    ];

    var completed = 0;
    var totalBytes = 0;
    var networkRequests = 0;
    var cacheHits = 0;
    final total = jobs.length;
    var nextIndex = 0;

    // Pool glissant de workers (plus d'attente en fin de vague sur la tuile la plus lente).
    final workerCount =
        jobs.length < IgnConfig.maxConcurrentDownloads
            ? jobs.length
            : IgnConfig.maxConcurrentDownloads;

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() == true) return;
        final idx = nextIndex;
        if (idx >= jobs.length) return;
        nextIndex++;
        final job = jobs[idx];
        final res = await _downloadSingleTile(job.$1, job.$2, job.$3);
        if (isCancelled?.call() == true) return;
        totalBytes += res.bytes;
        if (res.fromNetwork) {
          networkRequests++;
        } else {
          cacheHits++;
        }
        completed++;
        onProgress?.call(completed, total);
        onByteProgress?.call(completed, total, totalBytes);
      }
    }

    await Future.wait(
      List<Future<void>>.generate(workerCount, (_) => worker()),
    );

    onRequestStats?.call(networkRequests, cacheHits);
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

    if (isCancelled?.call() != true) {
      final db = await _db.database;
      await db.insert(
        'offline_regions',
        region.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    return region;
  }

  Future<({int bytes, bool fromNetwork})> _downloadSingleTile(
    String layerId,
    String url,
    TileCoord coord,
  ) async {
    final cached = await getTile(layerId, coord.z, coord.x, coord.y);
    if (cached != null) {
      // Marque la tuile déjà en cache comme officiellement téléchargée hors-ligne.
      queueTileSave(
        layerId,
        coord.z,
        coord.x,
        coord.y,
        cached,
        isDownloaded: true,
      );
      return (bytes: cached.lengthInBytes, fromNetwork: false);
    }
    try {
      final bytes = await _httpClient.fetchTileBytes(url);
      queueTileSave(
        layerId,
        coord.z,
        coord.x,
        coord.y,
        bytes,
        isDownloaded: true,
      );
      return (bytes: bytes.lengthInBytes, fromNetwork: true);
    } catch (_) {
      return (bytes: 0, fromNetwork: true);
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

  /// Purge les plus anciennes tuiles temporaires si elles dépassent `limitMb`
  /// et mémorise la limite pour la purge automatique en cours d'utilisation.
  Future<void> pruneTemporaryCacheToLimit(int limitMb) {
    setTemporaryCacheLimitMb(limitMb);
    _tempBytesWrittenSincePrune = 0;
    return _pruneTemporaryCache(limitMb, targetRatio: 1.0);
  }

  Future<void> _pruneTemporaryCache(
    int limitMb, {
    required double targetRatio,
  }) async {
    if (_isPruning || limitMb <= 0) return;
    _isPruning = true;
    try {
      final limitBytes = limitMb * 1024 * 1024;
      final stats = await getStorageStats();
      if (stats.tempBytes <= limitBytes) return;

      final targetBytes = (limitBytes * targetRatio).round();
      final db = await _db.database;
      final toFree = stats.tempBytes - targetBytes;
      final oldest = await db.query(
        'tiles',
        columns: const <String>['layer', 'z', 'x', 'y', 'size_bytes'],
        where: 'is_downloaded = 0',
        orderBy: 'updated_at ASC',
      );
      var freed = 0;
      final batch = db.batch();
      final evictedKeys = <String>[];
      for (final row in oldest) {
        if (freed >= toFree) break;
        final layer = row['layer'] as String;
        final z = row['z'] as int;
        final x = row['x'] as int;
        final y = row['y'] as int;
        batch.delete(
          'tiles',
          where: 'layer = ? AND z = ? AND x = ? AND y = ?',
          whereArgs: <Object>[layer, z, x, y],
        );
        evictedKeys.add(TileMemoryCache.keyOf(layer, z, x, y));
        freed += (row['size_bytes'] as int?) ?? 0;
      }
      await batch.commit(noResult: true);
      for (final key in evictedKeys) {
        _memoryCache.remove(key);
      }
    } catch (_) {
      // Purge opportuniste : ne bloque jamais la navigation.
    } finally {
      _isPruning = false;
    }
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
