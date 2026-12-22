import 'package:flutter/foundation.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/offline_region.dart';
import 'package:cime/services/tile_cache_service.dart';

/// Contrôleur des zones cartographiques hors-ligne et du cache SQLite.
final class OfflineController extends ChangeNotifier {
  OfflineController({required TileCacheService cacheService})
      : _cacheService = cacheService;

  final TileCacheService _cacheService;

  List<OfflineRegion> _regions = const <OfflineRegion>[];
  int _totalCacheBytes = 0;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;

  List<OfflineRegion> get regions => _regions;
  int get totalCacheBytes => _totalCacheBytes;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;

  Future<void> refresh() async {
    _regions = await _cacheService.getRegions();
    _totalCacheBytes = await _cacheService.getTotalCacheSizeBytes();
    notifyListeners();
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
