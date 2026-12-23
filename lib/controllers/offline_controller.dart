import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/offline_outing.dart';
import 'package:cime/models/offline_region.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/services/download_notification_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/services/snow_table_4d_store.dart';
import 'package:cime/services/tile_cache_service.dart';

/// Contrôleur des zones cartographiques hors-ligne, des sorties préparées
/// et du cache SQLite.
final class OfflineController extends ChangeNotifier {
  OfflineController({required TileCacheService cacheService})
      : _cacheService = cacheService;

  static const String _outingsSettingsKey = 'offline_outings_v1';

  final TileCacheService _cacheService;
  final Set<String> _cancelledOutingIds = <String>{};
  final Set<String> _pausedOutingIds = <String>{};
  final Map<String, String> _activeOutingRegionIds = <String, String>{};

  List<OfflineRegion> _regions = const <OfflineRegion>[];
  List<OfflineOuting> _outings = const <OfflineOuting>[];
  bool _outingsLoaded = false;
  int _totalCacheBytes = 0;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;

  List<OfflineRegion> get regions => _regions;
  List<OfflineOuting> get outings => List<OfflineOuting>.unmodifiable(_outings);
  int get totalCacheBytes => _totalCacheBytes;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;

  List<OfflineOuting> outingsForTrack(String trackId) {
    return _outings
        .where((o) => o.trackId == trackId)
        .toList(growable: false);
  }

  OfflineOuting? outingById(String id) {
    for (final o in _outings) {
      if (o.id == id) return o;
    }
    return null;
  }

  Future<void> refresh() async {
    _regions = await _cacheService.getRegions();
    _totalCacheBytes = await _cacheService.getTotalCacheSizeBytes();
    if (!_outingsLoaded) {
      await _loadAndPruneOutings();
    } else {
      await _pruneExpiredOutings();
    }
    if (_outings.isEmpty) {
      await SnowTable4DStore().deleteAll();
    }
    notifyListeners();
  }

  Future<void> _loadAndPruneOutings() async {
    _outingsLoaded = true;
    try {
      final db = await LocalDatabase.instance.database;
      final rows = await db.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: <Object>[_outingsSettingsKey],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final raw = rows.first['value'] as String?;
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is List<Object?>) {
            final loaded = <OfflineOuting>[
              for (final item in decoded) ?OfflineOuting.tryFromJson(item),
            ];
            _outings = loaded;
          }
        }
      }
    } catch (_) {
      _outings = const <OfflineOuting>[];
    }
    await _pruneExpiredOutings();
  }

  Future<void> _pruneExpiredOutings() async {
    final expired = _outings.where((o) => o.isExpired).toList(growable: false);
    if (expired.isEmpty) return;
    _outings = _outings.where((o) => !o.isExpired).toList(growable: false);
    for (final o in expired) {
      await _purgeOutingStorage(o);
    }
    await _persistOutings();
  }

  static String? _sectorKeyForOuting(OfflineOuting outing) {
    if (outing.sectors.isEmpty) return null;
    var minLat = 90.0;
    var maxLat = -90.0;
    var minLng = 180.0;
    var maxLng = -180.0;
    for (final s in outing.sectors) {
      final b = s.bounds;
      minLat = math.min(minLat, b.minLat);
      maxLat = math.max(maxLat, b.maxLat);
      minLng = math.min(minLng, b.minLng);
      maxLng = math.max(maxLng, b.maxLng);
    }
    return OpenMeteoConfig.sectorFor(
      (minLat + maxLat) * 0.5,
      (minLng + maxLng) * 0.5,
    ).key;
  }

  Future<void> _purgeOutingStorage(
    OfflineOuting outing, {
    String? overrideRegionId,
  }) async {
    final store4D = SnowTable4DStore();
    if (_outings.isEmpty) {
      await store4D.deleteAll();
    } else {
      final keysToCheck = <String>{
        ?_sectorKeyForOuting(outing),
        for (final s in outing.sectors)
          OpenMeteoConfig.sectorFor(
            (s.bounds.minLat + s.bounds.maxLat) * 0.5,
            (s.bounds.minLng + s.bounds.maxLng) * 0.5,
          ).key,
      };
      final remainingKeys = <String>{
        for (final other in _outings)
          if (other.id != outing.id) ...<String>{
            ?_sectorKeyForOuting(other),
            for (final s in other.sectors)
              OpenMeteoConfig.sectorFor(
                (s.bounds.minLat + s.bounds.maxLat) * 0.5,
                (s.bounds.minLng + s.bounds.maxLng) * 0.5,
              ).key,
          },
      };
      for (final key in keysToCheck) {
        if (!remainingKeys.contains(key)) {
          await store4D.delete(key);
        }
      }
    }

    final regId = overrideRegionId ?? outing.regionId;
    if (regId != null) {
      await _cacheService.deleteRegion(regId);
    }
  }

  Future<void> _persistOutings() async {
    try {
      final db = await LocalDatabase.instance.database;
      final persistable = _outings
          .where((o) => !o.isDownloading || o.isPaused)
          .map((o) => o.toJson())
          .toList(growable: false);
      await db.insert(
        'app_settings',
        <String, Object?>{
          'key': _outingsSettingsKey,
          'value': jsonEncode(persistable),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  OfflineOuting registerOutingDownload({
    required String trackId,
    required String trackName,
    required DateTime outingDate,
    required List<GridSector> sectors,
  }) {
    final dayOnly = DateTime(outingDate.year, outingDate.month, outingDate.day);
    final expiresAt = dayOnly.add(const Duration(days: 2));
    final outing = OfflineOuting(
      id: 'out_${DateTime.now().millisecondsSinceEpoch}',
      trackId: trackId,
      trackName: trackName,
      outingDate: dayOnly,
      expiresAt: expiresAt,
      sectors: List<GridSector>.unmodifiable(sectors),
      isDownloading: true,
      progress: 0.02,
      statusText: 'Cartes & calques…',
    );
    _outings = <OfflineOuting>[outing, ..._outings];
    notifyListeners();
    return outing;
  }

  void updateOutingProgress(
    String outingId, {
    required double progress,
    required String statusText,
  }) {
    final idx = _outings.indexWhere((o) => o.id == outingId);
    if (idx < 0) return;
    final next = List<OfflineOuting>.of(_outings);
    next[idx] = next[idx].copyWith(
      progress: progress.clamp(0.0, 1.0),
      statusText: statusText,
    );
    _outings = next;
    notifyListeners();
  }

  Future<void> completeOutingDownload(
    String outingId, {
    String? regionId,
  }) async {
    final idx = _outings.indexWhere((o) => o.id == outingId);
    if (idx < 0) return;
    final next = List<OfflineOuting>.of(_outings);
    next[idx] = next[idx].copyWith(
      regionId: regionId,
      isDownloading: false,
      progress: 1.0,
      statusText: 'Prêt',
    );
    _outings = next;
    await _persistOutings();
    notifyListeners();
  }

  Future<void> pauseOutingDownload(String outingId) async {
    _pausedOutingIds.add(outingId);
    final idx = _outings.indexWhere((o) => o.id == outingId);
    if (idx < 0) return;
    final regId = _activeOutingRegionIds[outingId] ?? _outings[idx].regionId;
    final next = List<OfflineOuting>.of(_outings);
    next[idx] = next[idx].copyWith(
      regionId: regId,
      isDownloading: true,
      isPaused: true,
      statusText: 'En pause',
    );
    _outings = next;
    await _persistOutings();
    notifyListeners();
    await DownloadNotificationService.cancel();
  }

  Future<void> resumeOutingDownload(
    String outingId, {
    required SnowAlgorithmConfig snowConfig,
  }) async {
    final existing = outingById(outingId);
    if (existing == null || !existing.isPaused) return;
    _pausedOutingIds.remove(outingId);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final includeTomorrow = existing.outingDate.isAfter(today);
    await _runOutingDownload(
      outing: existing.copyWith(
        isDownloading: true,
        isPaused: false,
        statusText: 'Reprise…',
      ),
      includeTomorrow: includeTomorrow,
      snowConfig: snowConfig,
    );
  }

  Future<void> cancelOutingDownload(String outingId) async {
    _cancelledOutingIds.add(outingId);
    _pausedOutingIds.remove(outingId);
    final outing = outingById(outingId);
    final regId =
        _activeOutingRegionIds.remove(outingId) ?? outing?.regionId;
    _outings = _outings.where((o) => o.id != outingId).toList(growable: false);
    await _persistOutings();
    notifyListeners();
    await DownloadNotificationService.cancel();
    if (outing != null) {
      await _purgeOutingStorage(outing, overrideRegionId: regId);
    } else if (regId != null) {
      await _cacheService.deleteRegion(regId);
    }
    await refresh();
  }

  /// Lance le téléchargement complet d'une sortie hors-ligne en arrière-plan
  /// (indépendant du cycle de vie de la page qui l'a déclenché).
  Future<void> startOutingDownload({
    required String trackId,
    required String trackName,
    required DateTime outingDate,
    required List<GridSector> sectors,
    required bool includeTomorrow,
    required SnowAlgorithmConfig snowConfig,
  }) async {
    if (sectors.isEmpty) return;

    final outing = registerOutingDownload(
      trackId: trackId,
      trackName: trackName,
      outingDate: outingDate,
      sectors: sectors,
    );
    await _runOutingDownload(
      outing: outing,
      includeTomorrow: includeTomorrow,
      snowConfig: snowConfig,
    );
  }

  Future<void> _runOutingDownload({
    required OfflineOuting outing,
    required bool includeTomorrow,
    required SnowAlgorithmConfig snowConfig,
  }) async {
    final sectors = outing.sectors;
    final trackName = outing.trackName;
    if (sectors.isEmpty) return;

    final idx = _outings.indexWhere((o) => o.id == outing.id);
    if (idx >= 0) {
      final next = List<OfflineOuting>.of(_outings);
      next[idx] = outing;
      _outings = next;
      notifyListeners();
    }

    var minLat = 90.0;
    var maxLat = -90.0;
    var minLng = 180.0;
    var maxLng = -180.0;
    for (final s in sectors) {
      final b = s.bounds;
      minLat = math.min(minLat, b.minLat);
      maxLat = math.max(maxLat, b.maxLat);
      minLng = math.min(minLng, b.minLng);
      maxLng = math.max(maxLng, b.maxLng);
    }
    final centerLat = (minLat + maxLat) * 0.5;
    final centerLng = (minLng + maxLng) * 0.5;

    final regionId =
        outing.regionId ?? 'reg_${DateTime.now().millisecondsSinceEpoch}';
    _activeOutingRegionIds[outing.id] = regionId;

    bool isCancelled() => _cancelledOutingIds.contains(outing.id);
    bool isPaused() => _pausedOutingIds.contains(outing.id);
    bool shouldStop() => isCancelled() || isPaused();

    await DownloadNotificationService.showProgress(
      title: 'Téléchargement · $trackName',
      subtitle: 'Cartes & calques',
      progress: (outing.progress * 100).round(),
    );

    const layers = <LayerType>[
      LayerType.planIgn,
      LayerType.ortho,
      LayerType.slopes,
      LayerType.winterRoutes,
      LayerType.skiResorts,
    ];

    var tileNet = 0;
    var totalDownloadedBytes = 0;
    var lastNotifPct = -1;
    var currentProgress = math.max(0.02, outing.progress);

    try {
      await _cacheService.downloadRegion(
        id: regionId,
        name: trackName,
        minLat: minLat,
        maxLat: maxLat,
        minLng: minLng,
        maxLng: maxLng,
        minZoom: 12,
        maxZoom: 16,
        layers: layers,
        includeDem: true,
        isCancelled: shouldStop,
        onRequestStats: (netReqs, _) => tileNet += netReqs,
        onByteProgress: (completed, total, downloadedBytes) {
          if (shouldStop()) return;
          totalDownloadedBytes = downloadedBytes;
          final ratio = total <= 0 ? 1.0 : (completed / total).clamp(0.0, 1.0);
          currentProgress = math.max(currentProgress, ratio * 0.82);
          updateOutingProgress(
            outing.id,
            progress: currentProgress,
            statusText: 'Cartes & calques ($completed/$total)',
          );
          final pct = (currentProgress * 100).round();
          if (pct >= lastNotifPct + 5) {
            lastNotifPct = pct;
            DownloadNotificationService.showProgress(
              title: 'Téléchargement · $trackName',
              subtitle: '$pct %',
              progress: pct,
            );
          }
        },
      );

      if (isPaused()) return;
      if (isCancelled() || (tileNet > 0 && totalDownloadedBytes == 0)) {
        _activeOutingRegionIds.remove(outing.id);
        _outings =
            _outings.where((o) => o.id != outing.id).toList(growable: false);
        notifyListeners();
        await DownloadNotificationService.cancel();
        await _cacheService.deleteRegion(regionId);
        await refresh();
        return;
      }

      final weather = OpenMeteoService();
      final mf = MeteoFranceService();
      final store4D = SnowTable4DStore();
      final sec = OpenMeteoConfig.sectorFor(centerLat, centerLng);

      if (MeteoFranceConfig.hasDpbraKey) {
        updateOutingProgress(
          outing.id,
          progress: math.max(currentProgress, 0.85),
          statusText: 'Bulletin BERA…',
        );
        await DownloadNotificationService.showProgress(
          title: 'Téléchargement · $trackName',
          subtitle: 'BERA',
          progress: 85,
        );
        await mf.fetchBera(lat: centerLat, lng: centerLng);
      }
      if (isPaused()) return;
      if (isCancelled()) {
        await _cacheService.deleteRegion(regionId);
        await refresh();
        return;
      }

      updateOutingProgress(
        outing.id,
        progress: math.max(currentProgress, 0.90),
        statusText: 'Prévisions météo & neige…',
      );
      await DownloadNotificationService.showProgress(
        title: 'Téléchargement · $trackName',
        subtitle: 'Météo & neige',
        progress: 90,
      );

      final hours = await weather.fetchSeasonHours(lat: sec.lat, lng: sec.lng);
      await weather.fetchSnowAnchors(lat: sec.lat, lng: sec.lng);
      if (MeteoFranceConfig.hasDpobsKey) {
        await mf.fetchNivoseAnchors(lat: centerLat, lng: centerLng);
      }
      if (isPaused()) return;
      if (isCancelled()) {
        await _cacheService.deleteRegion(regionId);
        await refresh();
        return;
      }

      final table4D = await compute(
        SnowAlgorithm.simulate4D,
        SnowTable4DInput(
          sectorKey: sec.key,
          centerLat: sec.lat,
          centerLng: sec.lng,
          hours: hours,
          includeTomorrow: includeTomorrow,
          config: snowConfig,
        ),
      );
      await store4D.save(table4D);

      if (isPaused()) return;
      if (isCancelled()) {
        await _cacheService.deleteRegion(regionId);
        await refresh();
        return;
      }

      _activeOutingRegionIds.remove(outing.id);
      await completeOutingDownload(outing.id, regionId: regionId);
      await refresh();
      await DownloadNotificationService.cancel();
    } catch (_) {
      if (isPaused()) return;
      _activeOutingRegionIds.remove(outing.id);
      _outings =
          _outings.where((o) => o.id != outing.id).toList(growable: false);
      notifyListeners();
      await DownloadNotificationService.cancel();
      await _cacheService.deleteRegion(regionId);
      await refresh();
    } finally {
      _cancelledOutingIds.remove(outing.id);
    }
  }

  Future<void> deleteOuting(String outingId) async {
    final outing = outingById(outingId);
    if (outing == null || outing.isDownloading) return;
    _outings = _outings.where((o) => o.id != outingId).toList(growable: false);
    await _persistOutings();
    await _purgeOutingStorage(outing);
    await refresh();
  }

  Future<OfflineRegion> downloadRegion({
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
    void Function(int completed, int total, int downloadedBytes)? onByteProgress,
    void Function(int networkRequests, int cacheHits)? onRequestStats,
  }) async {
    _isDownloading = true;
    _downloadProgress = 0.0;
    notifyListeners();

    try {
      final region = await _cacheService.downloadRegion(
        id: 'reg_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        minLat: minLat,
        maxLat: maxLat,
        minLng: minLng,
        maxLng: maxLng,
        minZoom: minZoom,
        maxZoom: maxZoom,
        layers: layers,
        includeDem: includeDem,
        isCancelled: isCancelled,
        onProgress: (completed, total) {
          _downloadProgress = total == 0 ? 1.0 : completed / total;
          notifyListeners();
        },
        onByteProgress: onByteProgress,
        onRequestStats: onRequestStats,
      );
      await refresh();
      return region;
    } finally {
      _isDownloading = false;
      notifyListeners();
    }
  }

  Future<void> deleteRegion(String id) async {
    await _cacheService.deleteRegion(id);
    await refresh();
  }

  Future<void> clearAll() async {
    _outings = const <OfflineOuting>[];
    await _persistOutings();
    await SnowTable4DStore().deleteAll();
    await _cacheService.clearAllTiles();
    await refresh();
  }
}
