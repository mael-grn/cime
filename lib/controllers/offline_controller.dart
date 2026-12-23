import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/offline_outing.dart';
import 'package:cime/models/offline_region.dart';
import 'package:cime/services/tile_cache_service.dart';

/// Contrôleur des zones cartographiques hors-ligne, des sorties préparées
/// et du cache SQLite.
final class OfflineController extends ChangeNotifier {
  OfflineController({required TileCacheService cacheService})
      : _cacheService = cacheService;

  static const String _outingsSettingsKey = 'offline_outings_v1';

  final TileCacheService _cacheService;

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
    for (final o in expired) {
      final regId = o.regionId;
      if (regId != null) {
        await _cacheService.deleteRegion(regId);
      }
    }
    _outings = _outings.where((o) => !o.isExpired).toList(growable: false);
    await _persistOutings();
  }

  Future<void> _persistOutings() async {
    try {
      final db = await LocalDatabase.instance.database;
      final persistable = _outings
          .where((o) => !o.isDownloading)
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

  void cancelOutingDownload(String outingId) {
    _outings = _outings.where((o) => o.id != outingId).toList(growable: false);
    notifyListeners();
  }

  Future<void> deleteOuting(String outingId) async {
    final outing = outingById(outingId);
    if (outing == null || outing.isDownloading) return;
    final regId = outing.regionId;
    _outings = _outings.where((o) => o.id != outingId).toList(growable: false);
    await _persistOutings();
    if (regId != null) {
      await _cacheService.deleteRegion(regId);
    }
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
    await _cacheService.clearAllTiles();
    await refresh();
  }
}
