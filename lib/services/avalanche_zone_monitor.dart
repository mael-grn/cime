// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/models/avalanche_alert_event.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/services/avalanche_alert_service.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/ski_resort_service.dart';
import 'package:cime/utils/avalanche_risk_utils.dart';
import 'package:cime/utils/dem_terrain_utils.dart';
import 'package:cime/utils/ski_piste_proximity.dart';
import 'package:cime/utils/terrarium_png_decoder.dart';

typedef TerrainPointSample = ({
  double elevationM,
  double slopeDeg,
  double aspectDeg,
});

typedef TerrainPointSampler = Future<TerrainPointSample?> Function(
  double lat,
  double lng,
);

typedef BeraBulletinFetcher = Future<BeraBulletin?> Function(
  double lat,
  double lng,
);

typedef MarkedPisteProximityChecker = Future<bool> Function(
  double lat,
  double lng,
);

Float32List? _decodeTerrariumTile256(Uint8List pngBytes) {
  return TerrariumPngDecoder.decodeToElevationGrid(
    pngBytes,
    targetSize: DemTerrainUtils.tileSize,
  );
}

/// Surveille la position GPS pendant une activité en cours et déclenche une
/// alerte (son dédié + longue vibration) dès que le risque avalanche estimé
/// (heatmap BERA + pente + exposition) atteint le niveau 4/5 (Fort, `riskLevel >= 3`)
/// ou 5/5 (Extrême, `riskLevel == 4`).
final class AvalancheZoneMonitor {
  AvalancheZoneMonitor({
    required TerrainPointSampler terrainSampler,
    required BeraBulletinFetcher beraFetcher,
    MarkedPisteProximityChecker? isNearMarkedPiste,
    AvalancheAlertService alertService = const AvalancheAlertService(),
    DateTime Function()? clock,
    this.cooldown = const Duration(seconds: 120),
    this.rearmMinInterval = const Duration(seconds: 30),
    this.escalationDebounce = const Duration(seconds: 15),
    this.rearmSafeSamples = 2,
  })  : _terrainSampler = terrainSampler,
        _beraFetcher = beraFetcher,
        _isNearMarkedPiste = isNearMarkedPiste,
        _alertService = alertService,
        _clock = clock ?? DateTime.now;

  /// Construit un moniteur connecté aux services offline-first [DemTileService],
  /// [MeteoFranceService] et [SkiResortService] (exclusion à ≤ 50 m des pistes
  /// balisées de ski alpin), avec cache mémoire de la tuile MNT courante
  /// (décodage PNG en Isolate) et du bulletin BERA courant.
  factory AvalancheZoneMonitor.fromServices({
    required DemTileService demService,
    required MeteoFranceService meteoFranceService,
    SkiResortService? skiResortService,
    AvalancheAlertService alertService = const AvalancheAlertService(),
  }) {
    final tileCache = _SingleDemTileCache(demService);
    final beraCache = <int, BeraBulletin?>{};
    final resortService = skiResortService ?? SkiResortService();
    return AvalancheZoneMonitor(
      terrainSampler: tileCache.sample,
      beraFetcher: (lat, lng) async {
        final massif = MeteoFranceConfig.nearestMassif(lat, lng);
        if (massif == null) return null;
        if (beraCache.containsKey(massif.id)) {
          final cached = beraCache[massif.id];
          if (cached != null) return cached;
        }
        final fetched = await meteoFranceService.fetchBera(lat: lat, lng: lng);
        if (fetched != null) {
          beraCache[massif.id] = fetched;
        }
        return fetched;
      },
      isNearMarkedPiste: (lat, lng) async {
        final index = SkiResortService.cachedIndex ??
            await resortService.loadIndex();
        return SkiPisteProximity.isNearMarkedPiste(
          index: index,
          lat: lat,
          lng: lng,
        );
      },
      alertService: alertService,
    );
  }

  /// Seuil sur `AvalancheRiskUtils.riskLevel` :
  /// 3 = Fort (4/5, rouge), 4 = Extrême (5/5, violet).
  static const int alertMinRiskLevel = 3;

  final TerrainPointSampler _terrainSampler;
  final BeraBulletinFetcher _beraFetcher;
  final MarkedPisteProximityChecker? _isNearMarkedPiste;
  final AvalancheAlertService _alertService;
  final DateTime Function() _clock;
  final Duration cooldown;
  final Duration rearmMinInterval;
  final Duration escalationDebounce;
  final int rearmSafeSamples;

  DateTime? _lastAlertAt;
  int _lastAlertedLevel = 0;
  int _consecutiveSafeSamples = 0;
  bool _inDangerZone = false;
  bool pisteExclusionEnabled = true;

  /// Évalue le point GPS courant. Retourne un [AvalancheAlertEvent] si une
  /// alerte vient d'être déclenchée, `null` sinon.
  Future<AvalancheAlertEvent?> evaluate(ElevationPoint point) async {
    try {
      final nearPisteCheck = _isNearMarkedPiste;
      if (pisteExclusionEnabled &&
          nearPisteCheck != null &&
          await nearPisteCheck(point.lat, point.lng)) {
        _recordSafeSample();
        return null;
      }

      final bera = await _beraFetcher(point.lat, point.lng);
      if (bera == null || bera.riskMax <= 0) return null;

      final terrain = await _terrainSampler(point.lat, point.lng);
      if (terrain == null) return null;

      final beraRisk = bera.riskForElevation(terrain.elevationM);
      final mask = AvalancheRiskUtils.dangerousAspectMask(bera.dangerousAspects);
      final level = AvalancheRiskUtils.riskLevel(
        beraRisk: beraRisk,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
        dangerousMask: mask,
      );

      final now = _clock();
      if (level < alertMinRiskLevel) {
        _recordSafeSample();
        return null;
      }

      _consecutiveSafeSamples = 0;
      if (!_shouldTrigger(level: level, now: now)) {
        _inDangerZone = true;
        return null;
      }

      _inDangerZone = true;
      _lastAlertAt = now;
      _lastAlertedLevel = level;

      final event = AvalancheAlertEvent(
        riskLevel: level,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
        elevationM: terrain.elevationM,
        massifName: bera.massifName,
        beraRisk: beraRisk,
        triggeredAt: now,
      );
      unawaited(_alertService.triggerAlert(event));
      return event;
    } catch (_) {
      return null;
    }
  }

  void _recordSafeSample() {
    _consecutiveSafeSamples++;
    if (_consecutiveSafeSamples >= rearmSafeSamples) {
      _inDangerZone = false;
      _lastAlertedLevel = 0;
    }
  }

  bool _shouldTrigger({required int level, required DateTime now}) {
    final lastAt = _lastAlertAt;
    if (lastAt == null) return true;

    final elapsed = now.difference(lastAt);
    if (!_inDangerZone) {
      return elapsed >= rearmMinInterval;
    }
    if (level > _lastAlertedLevel && elapsed >= escalationDebounce) {
      return true;
    }
    return elapsed >= cooldown;
  }

  /// Réinitialise l'état d'hystérésis (au démarrage, à la pause ou à l'arrêt).
  void reset({bool stopAudio = false}) {
    _lastAlertAt = null;
    _lastAlertedLevel = 0;
    _consecutiveSafeSamples = 0;
    _inDangerZone = false;
    if (stopAudio) {
      unawaited(_alertService.stopAlert());
    }
  }

  void setOnAlertStoppedHandler(VoidCallback? onStopped) =>
      _alertService.setOnAlertStoppedHandler(onStopped);

  Future<void> triggerManualAlert(
    AvalancheAlertEvent event, {
    double volume = 1.0,
  }) =>
      _alertService.triggerAlert(event, volume: volume);

  Future<void> stopAlert() => _alertService.stopAlert();
}

/// Cache RAM d'une tuile MNT décodée (z=13, ~3,5 km × 3,5 km) pour des lectures
/// O(1) à chaque tick GPS, avec décodage PNG déporté sur Isolate (`compute`).
final class _SingleDemTileCache {
  _SingleDemTileCache(this._demService);

  static const int _zoom = DemTileService.maxDemZoom;

  final DemTileService _demService;
  int? _cachedX;
  int? _cachedY;
  Float32List? _cachedGrid;
  double _cachedCellSizeM = 0.0;

  Future<TerrainPointSample?> sample(double lat, double lng) async {
    const size = DemTerrainUtils.tileSize;
    final loc = DemTerrainUtils.latLngToTilePixel(
      lat: lat,
      lng: lng,
      zoom: _zoom,
      gridSize: size,
    );

    final Float32List grid;
    final double cellSizeM;
    final cachedGrid = _cachedGrid;
    if (_cachedX == loc.x && _cachedY == loc.y && cachedGrid != null) {
      grid = cachedGrid;
      cellSizeM = _cachedCellSizeM;
    } else {
      final pngBytes = await _demService.fetchDemPngTile(
        z: _zoom,
        x: loc.x,
        y: loc.y,
      );
      if (pngBytes == null) return null;
      final decoded = await compute(_decodeTerrariumTile256, pngBytes);
      if (decoded == null) return null;
      grid = decoded;
      cellSizeM = DemTerrainUtils.metersPerPixelAtTile(
        _zoom,
        loc.y,
        gridSize: size,
      );
      _cachedX = loc.x;
      _cachedY = loc.y;
      _cachedGrid = decoded;
      _cachedCellSizeM = cellSizeM;
    }

    return DemTerrainUtils.sampleTerrain(
      grid: grid,
      px: loc.px,
      py: loc.py,
      cellSizeM: cellSizeM,
      gridSize: size,
    );
  }
}
