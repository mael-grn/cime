// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/cache_database.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/provider/tile_memory_cache.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/utils/geo_utils.dart';

typedef DownloadProgressCallback = void Function(int completed, int total);

final class _PendingTileWrite {
  const _PendingTileWrite(
    this.key,
    this.layer,
    this.z,
    this.x,
    this.y,
    this.bytes, {
    this.outingId,
  });

  final String key;
  final String layer;
  final int z;
  final int x;
  final int y;
  final Uint8List bytes;
  final String? outingId;
}

final class _PendingTileRead {
  _PendingTileRead(this.key, this.layer, this.z, this.x, this.y);

  final String key;
  final String layer;
  final int z;
  final int x;
  final int y;
  final Set<Completer<Uint8List?>> subscribers = <Completer<Uint8List?>>{};
  bool isCancelled = false;
  bool isRunning = false;
}

/// Cache 2 niveaux (L1 LRU RAM + L2 SQLite WAL `cime_cache.db`) avec comptage
/// de références par sortie (`outing_tile_refs`) pour une suppression exacte,
/// sans orphelin et sans impact sur les sorties voisines qui se chevauchent.
final class TileCacheService {
  TileCacheService({
    required CacheDatabase database,
    required HttpTileClient httpClient,
    TileMemoryCache? memoryCache,
  })  : _db = database,
        _httpClient = httpClient,
        _memoryCache = memoryCache ?? TileMemoryCache();

  static const int _batchFlushThreshold = 24;
  static const Duration _batchFlushDelay = Duration(milliseconds: 800);
  static const int _maxConcurrentReads = 2;
  static const int _livePruneCheckBytes = 10 * 1024 * 1024;
  static const double _pruneHysteresisRatio = 0.90;
  static const int _pruneChunkSize = 200;

  final CacheDatabase _db;
  final HttpTileClient _httpClient;
  final TileMemoryCache _memoryCache;
  final Queue<_PendingTileRead> _readQueue = Queue<_PendingTileRead>();
  final Map<String, _PendingTileRead> _inFlightReads =
      <String, _PendingTileRead>{};
  int _activeReads = 0;
  final List<_PendingTileWrite> _writeQueue = <_PendingTileWrite>[];
  final Map<String, Uint8List> _pendingWritesByKey = <String, Uint8List>{};
  Timer? _flushTimer;
  Timer? _deferredPruneTimer;
  Future<void>? _flushInFlight;
  int? _tempCacheLimitMb;
  int _tempBytesWrittenSincePrune = 0;
  bool _isPruning = false;

  void setTemporaryCacheLimitMb(int limitMb) {
    _tempCacheLimitMb = limitMb > 0 ? limitMb : null;
  }

  /// Programme l'élagage initial après le démarrage afin de ne pas bloquer
  /// les premières lectures de tuiles sur le thread unique SQLite.
  void scheduleDeferredPrune(
    int limitMb, {
    Duration delay = const Duration(seconds: 6),
  }) {
    setTemporaryCacheLimitMb(limitMb);
    _deferredPruneTimer?.cancel();
    if (limitMb <= 0) return;
    _deferredPruneTimer = Timer(delay, () {
      _deferredPruneTimer = null;
      unawaited(pruneTemporaryCacheToLimit(limitMb));
    });
  }

  void clearMemoryCache() => _memoryCache.clear();

  /// Lecture synchrone L1 RAM + buffer d'écriture en attente (zéro I/O disque).
  Uint8List? getMemoryTile(String layer, int z, int x, int y) {
    final key = TileMemoryCache.keyOf(layer, z, x, y);
    return _memoryCache.get(key) ?? _pendingWritesByKey[key];
  }

  Future<Uint8List?> getTile(
    String layer,
    int z,
    int x,
    int y, {
    Future<void>? cancelLoading,
  }) {
    final memKey = TileMemoryCache.keyOf(layer, z, x, y);
    final memHit = _memoryCache.get(memKey) ?? _pendingWritesByKey[memKey];
    if (memHit != null) return Future<Uint8List?>.value(memHit);

    final caller = Completer<Uint8List?>();
    var job = _inFlightReads[memKey];
    if (job != null && !job.isCancelled) {
      job.subscribers.add(caller);
    } else {
      job = _PendingTileRead(memKey, layer, z, x, y)..subscribers.add(caller);
      _inFlightReads[memKey] = job;
      _readQueue.addLast(job);
    }

    final boundJob = job;
    cancelLoading?.then((_) {
      if (!boundJob.subscribers.remove(caller)) return;
      if (!caller.isCompleted) caller.complete(null);
      if (boundJob.subscribers.isEmpty) {
        boundJob.isCancelled = true;
        if (_inFlightReads[boundJob.key] == boundJob) {
          _inFlightReads.remove(boundJob.key);
        }
        if (!boundJob.isRunning) {
          _readQueue.remove(boundJob);
        }
      }
    });

    _pumpReadQueue();
    return caller.future;
  }

  void _pumpReadQueue() {
    while (_activeReads < _maxConcurrentReads && _readQueue.isNotEmpty) {
      final job = _readQueue.removeFirst();
      if (job.isCancelled || job.subscribers.isEmpty) {
        if (_inFlightReads[job.key] == job) {
          _inFlightReads.remove(job.key);
        }
        continue;
      }

      job.isRunning = true;
      _activeReads++;
      _readFromSqlite(job).then(
        (bytes) {
          if (_inFlightReads[job.key] == job) {
            _inFlightReads.remove(job.key);
          }
          for (final sub in List<Completer<Uint8List?>>.of(job.subscribers)) {
            if (!sub.isCompleted) sub.complete(bytes);
          }
          job.subscribers.clear();
        },
        onError: (Object err, StackTrace st) {
          if (_inFlightReads[job.key] == job) {
            _inFlightReads.remove(job.key);
          }
          for (final sub in List<Completer<Uint8List?>>.of(job.subscribers)) {
            if (!sub.isCompleted) sub.complete(null);
          }
          job.subscribers.clear();
        },
      ).whenComplete(() {
        _activeReads--;
        _pumpReadQueue();
      });
    }
  }

  Future<Uint8List?> _readFromSqlite(_PendingTileRead job) async {
    if (job.isCancelled) return null;
    final memHit = _memoryCache.get(job.key) ?? _pendingWritesByKey[job.key];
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
      _memoryCache.put(job.key, raw);
      return raw;
    }
    return null;
  }

  /// Lecture stricte pour le mode hors-ligne : retourne uniquement les tuiles
  /// référencées par au moins une sortie hors-ligne active.
  Future<Uint8List?> getDownloadedTile(
    String layer,
    int z,
    int x,
    int y,
  ) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      '''
      SELECT t.data
      FROM tiles t
      INNER JOIN outing_tile_refs r
        ON r.layer = t.layer AND r.z = t.z AND r.x = t.x AND r.y = t.y
      WHERE t.layer = ? AND t.z = ? AND t.x = ? AND t.y = ?
      LIMIT 1
      ''',
      <Object>[layer, z, x, y],
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['data'];
    return raw is Uint8List ? raw : null;
  }

  void queueTileSave(
    String layer,
    int z,
    int x,
    int y,
    Uint8List bytes, {
    String? outingId,
    bool cacheInMemory = true,
  }) {
    final key = TileMemoryCache.keyOf(layer, z, x, y);
    if (cacheInMemory) {
      _memoryCache.put(key, bytes);
    }
    _pendingWritesByKey[key] = bytes;
    _writeQueue.add(
      _PendingTileWrite(key, layer, z, x, y, bytes, outingId: outingId),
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

  Future<void> flushPendingWrites() {
    _flushTimer?.cancel();
    _flushTimer = null;
    final inFlight = _flushInFlight;
    if (inFlight != null) {
      return inFlight.then((_) => _writeQueue.isEmpty ? null : flushPendingWrites());
    }
    if (_writeQueue.isEmpty) return Future<void>.value();

    final future = _drainWriteQueue();
    _flushInFlight = future;
    return future.whenComplete(() {
      if (identical(_flushInFlight, future)) {
        _flushInFlight = null;
      }
    });
  }

  Future<void> _drainWriteQueue() async {
    while (_writeQueue.isNotEmpty) {
      final count = _writeQueue.length > _batchFlushThreshold
          ? _batchFlushThreshold
          : _writeQueue.length;
      final items = _writeQueue.sublist(0, count);
      _writeQueue.removeRange(0, count);

      try {
        final db = await _db.database;
        final now = DateTime.now().millisecondsSinceEpoch;
        final batch = db.batch();
        var writtenTempBytes = 0;
        for (final item in items) {
          if (item.outingId == null) {
            writtenTempBytes += item.bytes.lengthInBytes;
          }
          batch.rawInsert(
            '''
            INSERT INTO tiles (layer, z, x, y, data, size_bytes, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(layer, z, x, y) DO UPDATE SET
              data = excluded.data,
              size_bytes = excluded.size_bytes,
              updated_at = excluded.updated_at
            ''',
            <Object>[
              item.layer,
              item.z,
              item.x,
              item.y,
              item.bytes,
              item.bytes.lengthInBytes,
              now,
            ],
          );
          final oid = item.outingId;
          if (oid != null) {
            batch.rawInsert(
              '''
              INSERT OR IGNORE INTO outing_tile_refs (outing_id, layer, z, x, y)
              VALUES (?, ?, ?, ?, ?)
              ''',
              <Object>[oid, item.layer, item.z, item.x, item.y],
            );
          }
        }
        await batch.commit(noResult: true);
        for (final item in items) {
          if (identical(_pendingWritesByKey[item.key], item.bytes)) {
            _pendingWritesByKey.remove(item.key);
          }
        }

        final limitMb = _tempCacheLimitMb;
        if (limitMb != null && writtenTempBytes > 0) {
          _tempBytesWrittenSincePrune += writtenTempBytes;
          if (_tempBytesWrittenSincePrune >= _livePruneCheckBytes &&
              !_isPruning) {
            _tempBytesWrittenSincePrune = 0;
            unawaited(
              _pruneTemporaryCache(limitMb, targetRatio: _pruneHysteresisRatio),
            );
          }
        }
      } catch (e) {
        debugPrint('TileCacheService.flushPendingWrites error: $e');
      }

      if (_writeQueue.isNotEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
    }
  }

  /// Télécharge toutes les tuiles d'une sortie et les référence sous [outingId].
  Future<({int completed, int totalBytes, int networkRequests, int cacheHits})>
      downloadOutingTiles({
    required String outingId,
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
    required int minZoom,
    required int maxZoom,
    required List<LayerType> layers,
    bool includeDem = true,
    bool Function()? isCancelled,
    void Function(int completed, int total, int downloadedBytes)? onByteProgress,
  }) async {
    final baseCoords = GeoUtils.tilesInBounds(
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
      minZoom: minZoom,
      maxZoom: maxZoom,
    );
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

    final workerCount = jobs.length < IgnConfig.maxConcurrentDownloads
        ? jobs.length
        : IgnConfig.maxConcurrentDownloads;

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() == true) return;
        final idx = nextIndex;
        if (idx >= jobs.length) return;
        nextIndex++;
        final job = jobs[idx];
        final res = await _downloadSingleTile(outingId, job.$1, job.$2, job.$3);
        if (isCancelled?.call() == true) return;
        totalBytes += res.bytes;
        if (res.fromNetwork) {
          networkRequests++;
        } else {
          cacheHits++;
        }
        completed++;
        onByteProgress?.call(completed, total, totalBytes);
      }
    }

    await Future.wait(
      List<Future<void>>.generate(workerCount, (_) => worker()),
    );
    await flushPendingWrites();

    return (
      completed: completed,
      totalBytes: totalBytes,
      networkRequests: networkRequests,
      cacheHits: cacheHits,
    );
  }

  Future<({int bytes, bool fromNetwork})> _downloadSingleTile(
    String outingId,
    String layerId,
    String url,
    TileCoord coord,
  ) async {
    final cached = await getTile(layerId, coord.z, coord.x, coord.y);
    if (cached != null) {
      queueTileSave(
        layerId,
        coord.z,
        coord.x,
        coord.y,
        cached,
        outingId: outingId,
        cacheInMemory: false,
      );
      return (bytes: cached.lengthInBytes, fromNetwork: false);
    }
    try {
      final bytes = await _httpClient.fetchTileBytes(
        url,
        priority: TileRequestPriority.background,
      );
      queueTileSave(
        layerId,
        coord.z,
        coord.x,
        coord.y,
        bytes,
        outingId: outingId,
        cacheInMemory: false,
      );
      return (bytes: bytes.lengthInBytes, fromNetwork: true);
    } catch (_) {
      return (bytes: 0, fromNetwork: true);
    }
  }

  /// Supprime les références de [outingId] et uniquement les tuiles qui ne sont
  /// plus référencées par aucune autre sortie (sans toucher au cache temporaire).
  Future<void> deleteOutingTiles(String outingId) async {
    _writeQueue.removeWhere((w) {
      if (w.outingId == outingId) {
        if (identical(_pendingWritesByKey[w.key], w.bytes)) {
          _pendingWritesByKey.remove(w.key);
        }
        return true;
      }
      return false;
    });
    await flushPendingWrites();
    _memoryCache.clear();
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.rawDelete(
        '''
        DELETE FROM tiles
        WHERE EXISTS (
          SELECT 1 FROM outing_tile_refs r
          WHERE r.outing_id = ?
            AND r.layer = tiles.layer
            AND r.z = tiles.z
            AND r.x = tiles.x
            AND r.y = tiles.y
        )
        AND NOT EXISTS (
          SELECT 1 FROM outing_tile_refs r2
          WHERE r2.outing_id != ?
            AND r2.layer = tiles.layer
            AND r2.z = tiles.z
            AND r2.x = tiles.x
            AND r2.y = tiles.y
        )
        ''',
        <Object>[outingId, outingId],
      );
      await txn.delete(
        'outing_tile_refs',
        where: 'outing_id = ?',
        whereArgs: <Object>[outingId],
      );
    });
  }

  /// Vide uniquement le cache temporaire de navigation (tuiles non référencées
  /// par une sortie hors-ligne).
  Future<void> clearTemporaryCache() async {
    _writeQueue.removeWhere((w) {
      if (w.outingId == null) {
        if (identical(_pendingWritesByKey[w.key], w.bytes)) {
          _pendingWritesByKey.remove(w.key);
        }
        return true;
      }
      return false;
    });
    await flushPendingWrites();
    _memoryCache.clear();
    final db = await _db.database;
    await db.rawDelete('''
      DELETE FROM tiles
      WHERE NOT EXISTS (
        SELECT 1 FROM outing_tile_refs r
        WHERE r.layer = tiles.layer
          AND r.z = tiles.z
          AND r.x = tiles.x
          AND r.y = tiles.y
      )
    ''');
  }

  /// Supprime toutes les tuiles référencées par des sorties hors-ligne
  /// sans toucher au cache temporaire.
  Future<void> clearAllDownloadedTiles() async {
    _writeQueue.removeWhere((w) {
      if (w.outingId != null) {
        if (identical(_pendingWritesByKey[w.key], w.bytes)) {
          _pendingWritesByKey.remove(w.key);
        }
        return true;
      }
      return false;
    });
    await flushPendingWrites();
    _memoryCache.clear();
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.rawDelete('''
        DELETE FROM tiles
        WHERE EXISTS (
          SELECT 1 FROM outing_tile_refs r
          WHERE r.layer = tiles.layer
            AND r.z = tiles.z
            AND r.x = tiles.x
            AND r.y = tiles.y
        )
      ''');
      await txn.delete('outing_tile_refs');
    });
  }

  /// Supprime l'intégralité des tuiles (temporaires et hors-ligne).
  Future<void> clearAllTiles() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    _deferredPruneTimer?.cancel();
    _deferredPruneTimer = null;
    _writeQueue.clear();
    _pendingWritesByKey.clear();
    _memoryCache.clear();
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete('outing_tile_refs');
      await txn.delete('tiles');
    });
  }

  Future<TileStorageStats> getStorageStats() async {
    await flushPendingWrites();
    final db = await _db.database;
    final dlRows = await db.rawQuery('''
      SELECT COALESCE(SUM(t.size_bytes), 0) AS total_bytes, COUNT(*) AS tile_count
      FROM tiles t
      WHERE EXISTS (
        SELECT 1 FROM outing_tile_refs r
        WHERE r.layer = t.layer AND r.z = t.z AND r.x = t.x AND r.y = t.y
      )
    ''');
    final tempRows = await db.rawQuery('''
      SELECT COALESCE(SUM(t.size_bytes), 0) AS total_bytes, COUNT(*) AS tile_count
      FROM tiles t
      WHERE NOT EXISTS (
        SELECT 1 FROM outing_tile_refs r
        WHERE r.layer = t.layer AND r.z = t.z AND r.x = t.x AND r.y = t.y
      )
    ''');
    return TileStorageStats(
      tempBytes: (tempRows.first['total_bytes'] as num?)?.toInt() ?? 0,
      tempTileCount: (tempRows.first['tile_count'] as num?)?.toInt() ?? 0,
      downloadedBytes: (dlRows.first['total_bytes'] as num?)?.toInt() ?? 0,
      downloadedTileCount: (dlRows.first['tile_count'] as num?)?.toInt() ?? 0,
    );
  }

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
      var freed = 0;

      while (freed < toFree) {
        final oldest = await db.rawQuery(
          '''
          SELECT t.layer, t.z, t.x, t.y, t.size_bytes
          FROM tiles t
          WHERE NOT EXISTS (
            SELECT 1 FROM outing_tile_refs r
            WHERE r.layer = t.layer AND r.z = t.z AND r.x = t.x AND r.y = t.y
          )
          ORDER BY t.updated_at ASC
          LIMIT ?
          ''',
          <Object>[_pruneChunkSize],
        );
        if (oldest.isEmpty) break;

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
        if (freed < toFree) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      }
    } catch (e) {
      debugPrint('TileCacheService._pruneTemporaryCache error: $e');
    } finally {
      _isPruning = false;
    }
  }
}

/// Statistiques réelles d'occupation des tuiles cartographiques.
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
