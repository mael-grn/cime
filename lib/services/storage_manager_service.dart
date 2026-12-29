// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:cime/core/provider/cache_database.dart';
import 'package:cime/core/provider/user_database.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_render_worker.dart';
import 'package:cime/services/tile_cache_service.dart';
import 'package:cime/services/track_thumbnail_service.dart';

/// Statistiques réelles d'occupation disque de l'application.
final class AppStorageStats {
  const AppStorageStats({
    required this.tempCacheBytes,
    required this.offlineDataBytes,
  });

  final int tempCacheBytes;
  final int offlineDataBytes;

  int get totalBytes => tempCacheBytes + offlineDataBytes;
}

/// Point central unique pour mesurer et purger proprement le stockage local
/// (SQLite `cime_cache.db` / `cime_user.db`, miniatures PNG et caches RAM).
final class StorageManagerService {
  StorageManagerService({
    required CacheDatabase cacheDatabase,
    required UserDatabase userDatabase,
    required TileCacheService tileCacheService,
    required OpenMeteoService openMeteoService,
    required MeteoFranceService meteoFranceService,
  })  : _cacheDb = cacheDatabase,
        _userDb = userDatabase,
        _tileCache = tileCacheService,
        _openMeteo = openMeteoService,
        _meteoFrance = meteoFranceService;

  final CacheDatabase _cacheDb;
  final UserDatabase _userDb;
  final TileCacheService _tileCache;
  final OpenMeteoService _openMeteo;
  final MeteoFranceService _meteoFrance;

  /// Calcule la taille réelle de toutes les données stockées (tuiles,
  /// météo/BERA, miniatures).
  Future<AppStorageStats> getStats() async {
    final tileStats = await _tileCache.getStorageStats();
    final weatherBytes = await _estimateWeatherAndBeraBytes();
    final thumbBytes = await TrackThumbnailService.instance.totalSizeBytes();
    return AppStorageStats(
      tempCacheBytes: tileStats.tempBytes + weatherBytes + thumbBytes,
      offlineDataBytes: tileStats.downloadedBytes,
    );
  }

  /// Vide uniquement le cache temporaire (tuiles de navigation, météo, BERA,
  /// miniatures et caches RAM) sans toucher aux sorties hors-ligne téléchargées.
  Future<void> clearTemporaryCache() async {
    await _tileCache.clearTemporaryCache();
    await _openMeteo.clearAllCache();
    await _meteoFrance.clearAllCache();
    await TrackThumbnailService.instance.clearAll();
    _clearRenderCaches();
    await _compactSafe(_cacheDb.compact);
  }

  /// Purge exactement les données disque et RAM d'une sortie hors-ligne
  /// (tuiles non partagées) puis compacte la base cache.
  Future<void> purgeOutingCache(String outingId) async {
    await _tileCache.deleteOutingTiles(outingId);
    _clearRenderCaches();
    await _compactSafe(_cacheDb.compact);
  }

  /// Supprime l'intégralité des données hors-ligne téléchargées (tuiles référencées)
  /// sans toucher au cache temporaire.
  Future<void> clearAllOfflineCache() async {
    await _tileCache.clearAllDownloadedTiles();
    _clearRenderCaches();
    await _compactSafe(_cacheDb.compact);
  }

  /// Vide intégralement tout le stockage cache et les miniatures, et compacte
  /// les deux bases SQLite.
  Future<void> wipeAllCacheAndCompact() async {
    await _tileCache.clearAllTiles();
    await _openMeteo.clearAllCache();
    await _meteoFrance.clearAllCache();
    await TrackThumbnailService.instance.clearAll();
    _clearRenderCaches();
    await _compactSafe(_cacheDb.compact);
    await _compactSafe(_userDb.compact);
  }

  void _clearRenderCaches() {
    _tileCache.clearMemoryCache();
    SnowRenderWorker.instance.clearCache();
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (_) {}
  }

  Future<int> _estimateWeatherAndBeraBytes() async {
    try {
      final db = await _cacheDb.database;
      final beraRows = await db.rawQuery(
        'SELECT COALESCE(SUM(LENGTH(xml_body)), 0) AS b FROM bera_cache',
      );
      final weatherCountRows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM weather_hours',
      );
      final anchorCountRows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM snow_anchors',
      );
      final localWindCountRows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM local_wind_hours',
      );
      final beraBytes = (beraRows.first['b'] as num?)?.toInt() ?? 0;
      final weatherCount = (weatherCountRows.first['c'] as num?)?.toInt() ?? 0;
      final anchorCount = (anchorCountRows.first['c'] as num?)?.toInt() ?? 0;
      final localWindCount =
          (localWindCountRows.first['c'] as num?)?.toInt() ?? 0;
      return beraBytes +
          weatherCount * 128 +
          anchorCount * 48 +
          localWindCount * 48;
    } catch (e) {
      debugPrint('StorageManagerService._estimateWeatherAndBeraBytes error: $e');
      return 0;
    }
  }

  Future<void> _compactSafe(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('StorageManagerService.compact error: $e');
    }
  }
}
