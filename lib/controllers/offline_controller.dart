// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/offline_outing.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/services/download_notification_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/outing_store.dart';
import 'package:cime/services/storage_manager_service.dart';
import 'package:cime/services/tile_cache_service.dart';

/// Contrôleur des sorties hors-ligne préparées (téléchargement, pause/reprise,
/// expiration automatique et purge propre via [StorageManagerService]).
final class OfflineController extends ChangeNotifier {
  OfflineController({
    required TileCacheService cacheService,
    required StorageManagerService storageManager,
    required OpenMeteoService weatherService,
    required MeteoFranceService meteoFranceService,
    OutingStore? outingStore,
  })  : _cacheService = cacheService,
        _storageManager = storageManager,
        _weatherService = weatherService,
        _meteoFranceService = meteoFranceService,
        _outingStore = outingStore ?? OutingStore();

  final TileCacheService _cacheService;
  final StorageManagerService _storageManager;
  final OpenMeteoService _weatherService;
  final MeteoFranceService _meteoFranceService;
  final OutingStore _outingStore;

  final Set<String> _cancelledOutingIds = <String>{};
  final Set<String> _pausedOutingIds = <String>{};

  List<OfflineOuting> _outings = const <OfflineOuting>[];
  bool _loaded = false;

  List<OfflineOuting> get outings => List<OfflineOuting>.unmodifiable(_outings);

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

  /// Retourne la sortie hors-ligne prête et non expirée couvrant `(lat, lng)`.
  OfflineOuting? findReadyOutingCovering(double lat, double lng) {
    for (final o in _outings) {
      if (o.isReady && !o.isExpired && o.containsPoint(lat, lng)) {
        return o;
      }
    }
    return null;
  }

  Future<void> refresh() async {
    if (!_loaded) {
      _loaded = true;
      _outings = await _outingStore.loadAll();
    }
    await _pruneExpiredOutings();
    if (_outings.isEmpty) {
      await _storageManager.clearAllOfflineCache();
    }
    notifyListeners();
  }

  Future<void> _pruneExpiredOutings() async {
    final expired = _outings.where((o) => o.isExpired).toList(growable: false);
    if (expired.isEmpty) return;
    _outings = _outings.where((o) => !o.isExpired).toList(growable: false);
    for (final o in expired) {
      await _outingStore.delete(o.id);
      await _storageManager.purgeOutingCache(o.id);
    }
  }

  OfflineOuting _registerOutingDownload({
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

  void _updateOutingProgress(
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

  Future<void> pauseOutingDownload(String outingId) async {
    _pausedOutingIds.add(outingId);
    final idx = _outings.indexWhere((o) => o.id == outingId);
    if (idx < 0) return;
    final updated = _outings[idx].copyWith(
      isDownloading: true,
      isPaused: true,
      statusText: 'En pause',
    );
    final next = List<OfflineOuting>.of(_outings);
    next[idx] = updated;
    _outings = next;
    await _outingStore.upsert(updated);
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
    _outings = _outings.where((o) => o.id != outingId).toList(growable: false);
    notifyListeners();
    await DownloadNotificationService.cancel();
    await _outingStore.delete(outingId);
    await _storageManager.purgeOutingCache(outingId);
    notifyListeners();
  }

  Future<void> startOutingDownload({
    required String trackId,
    required String trackName,
    required DateTime outingDate,
    required List<GridSector> sectors,
    required bool includeTomorrow,
    required SnowAlgorithmConfig snowConfig,
  }) async {
    if (sectors.isEmpty) return;
    final outing = _registerOutingDownload(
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

    var lastNotifPct = -1;
    var currentProgress = math.max(0.02, outing.progress);

    try {
      final tileRes = await _cacheService.downloadOutingTiles(
        outingId: outing.id,
        minLat: minLat,
        maxLat: maxLat,
        minLng: minLng,
        maxLng: maxLng,
        minZoom: 12,
        maxZoom: 16,
        layers: layers,
        includeDem: true,
        isCancelled: shouldStop,
        onByteProgress: (completed, total, _) {
          if (shouldStop()) return;
          final ratio = total <= 0 ? 1.0 : (completed / total).clamp(0.0, 1.0);
          currentProgress = math.max(currentProgress, ratio * 0.82);
          _updateOutingProgress(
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
      if (isCancelled() ||
          (tileRes.networkRequests > 0 && tileRes.totalBytes == 0)) {
        await _abortAndPurge(outing.id);
        return;
      }

      // Collecte tous les secteurs Open-Meteo (0.25°) et massifs BERA couverts
      // par l'ensemble des carrés de la sortie (zéro coupure aux frontières).
      final uniqueWeatherSectors =
          <String, ({String key, double lat, double lng})>{};
      final uniqueMassifs = <int, ({double lat, double lng})>{};
      for (final s in sectors) {
        final b = s.bounds;
        final pts = <(double, double)>[
          ((b.minLat + b.maxLat) * 0.5, (b.minLng + b.maxLng) * 0.5),
          (b.minLat, b.minLng),
          (b.minLat, b.maxLng),
          (b.maxLat, b.minLng),
          (b.maxLat, b.maxLng),
        ];
        for (final pt in pts) {
          final sec = OpenMeteoConfig.sectorFor(pt.$1, pt.$2);
          uniqueWeatherSectors.putIfAbsent(sec.key, () => sec);
          final massif = MeteoFranceConfig.nearestMassif(pt.$1, pt.$2);
          if (massif != null) {
            uniqueMassifs.putIfAbsent(massif.id, () => (lat: pt.$1, lng: pt.$2));
          }
        }
      }

      if (MeteoFranceConfig.hasDpbraKey && uniqueMassifs.isNotEmpty) {
        _updateOutingProgress(
          outing.id,
          progress: math.max(currentProgress, 0.85),
          statusText: 'Bulletin BERA…',
        );
        await DownloadNotificationService.showProgress(
          title: 'Téléchargement · $trackName',
          subtitle: 'BERA',
          progress: 85,
        );
        for (final m in uniqueMassifs.values) {
          if (isPaused()) return;
          if (isCancelled()) {
            await _abortAndPurge(outing.id);
            return;
          }
          await _meteoFranceService.fetchBera(lat: m.lat, lng: m.lng);
        }
      }
      if (isPaused()) return;
      if (isCancelled()) {
        await _abortAndPurge(outing.id);
        return;
      }

      _updateOutingProgress(
        outing.id,
        progress: math.max(currentProgress, 0.90),
        statusText: 'Prévisions météo & neige…',
      );
      await DownloadNotificationService.showProgress(
        title: 'Téléchargement · $trackName',
        subtitle: 'Météo & neige',
        progress: 90,
      );

      var totalWeatherBytes = 0;
      for (final sec in uniqueWeatherSectors.values) {
        if (isPaused()) return;
        if (isCancelled()) {
          await _abortAndPurge(outing.id);
          return;
        }
        // Télécharge et persiste en SQLite toutes les données brutes du secteur
        // (historique météo saisonnier + ancres Open-Meteo & Nivôse) afin que
        // la hauteur carte ET l'analyse complète V4 fonctionnent à l'identique
        // hors-ligne sur n'importe quel point de la zone.
        final hours = await _weatherService.fetchSeasonHours(
          lat: sec.lat,
          lng: sec.lng,
        );
        final nwpAnchors = await _weatherService.fetchSnowAnchors(
          lat: sec.lat,
          lng: sec.lng,
        );
        if (MeteoFranceConfig.hasDpobsKey) {
          await _meteoFranceService.fetchNivoseAnchors(
            lat: sec.lat,
            lng: sec.lng,
          );
        }
        if (isPaused()) return;
        if (isCancelled()) {
          await _abortAndPurge(outing.id);
          return;
        }
        totalWeatherBytes += hours.length * 128 + nwpAnchors.length * 48;
      }

      if (isPaused()) return;
      if (isCancelled()) {
        await _abortAndPurge(outing.id);
        return;
      }

      // Pré-télécharge en lot le vent et les rafales locaux haute résolution
      // (~2 km) sur tous les secteurs de la sortie pour l'analyse hors-ligne.
      final localWindPoints = <({double lat, double lng})>[
        for (final s in sectors)
          (
            lat: (s.bounds.minLat + s.bounds.maxLat) * 0.5,
            lng: (s.bounds.minLng + s.bounds.maxLng) * 0.5,
          ),
      ];
      totalWeatherBytes += await _weatherService.prefetchLocalWindBatch(
        points: localWindPoints,
      );

      if (isPaused()) return;
      if (isCancelled()) {
        await _abortAndPurge(outing.id);
        return;
      }

      final completeIdx = _outings.indexWhere((o) => o.id == outing.id);
      if (completeIdx >= 0) {
        final completed = _outings[completeIdx].copyWith(
          isDownloading: false,
          isPaused: false,
          progress: 1.0,
          statusText: 'Prêt',
          sizeBytes: tileRes.totalBytes + totalWeatherBytes,
        );
        final next = List<OfflineOuting>.of(_outings);
        next[completeIdx] = completed;
        _outings = next;
        await _outingStore.upsert(completed);
        notifyListeners();
      }
      await DownloadNotificationService.cancel();
    } catch (e) {
      debugPrint('OfflineController._runOutingDownload error: $e');
      if (isPaused()) return;
      await _abortAndPurge(outing.id);
    } finally {
      _cancelledOutingIds.remove(outing.id);
    }
  }

  Future<void> _abortAndPurge(String outingId) async {
    _outings = _outings.where((o) => o.id != outingId).toList(growable: false);
    notifyListeners();
    await DownloadNotificationService.cancel();
    await _outingStore.delete(outingId);
    await _storageManager.purgeOutingCache(outingId);
  }

  Future<void> deleteOuting(String outingId) async {
    final outing = outingById(outingId);
    if (outing == null) return;
    if (outing.isDownloading && !outing.isPaused) {
      await cancelOutingDownload(outingId);
      return;
    }
    _pausedOutingIds.remove(outingId);
    _outings = _outings.where((o) => o.id != outingId).toList(growable: false);
    notifyListeners();
    await _outingStore.delete(outingId);
    await _storageManager.purgeOutingCache(outingId);
    notifyListeners();
  }

  /// Supprime en cascade toutes les sorties associées à un ensemble de traces.
  Future<void> deleteOutingsForTracks(Iterable<String> trackIds) async {
    final idSet = trackIds.toSet();
    if (idSet.isEmpty) return;
    final matching = _outings
        .where((o) => idSet.contains(o.trackId))
        .toList(growable: false);
    for (final outing in matching) {
      await deleteOuting(outing.id);
    }
  }

  /// Annule tout téléchargement actif et supprime toutes les sorties hors-ligne
  /// ainsi que leurs tuiles et tables 4D.
  Future<void> clearAllOffline() async {
    for (final o in _outings) {
      _cancelledOutingIds.add(o.id);
    }
    _pausedOutingIds.clear();
    _outings = const <OfflineOuting>[];
    notifyListeners();
    await DownloadNotificationService.cancel();
    await _outingStore.deleteAll();
    await _storageManager.clearAllOfflineCache();
    notifyListeners();
  }
}
