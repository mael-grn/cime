// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/offline_outing.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_depth_curve.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/services/snow_render_worker.dart';
import 'package:cime/utils/dem_horizon_utils.dart';

/// Contrôleur d'état de la couche d'enneigement :
/// - Carte & bulle rapide : hauteur de neige brute en temps réel (ancres Nivôse
///   Météo-France + profil vertical Open-Meteo `snow_depth`), identique en ligne
///   et hors-ligne.
/// - Analyse détaillée d'un point : moteur physique V4 complet (`analyzePoint`)
///   avec masque d'horizon DEM 360°, stratigraphie et prévisions, exécuté sur le
///   même pipeline en ligne et hors-ligne (Option A).
final class SnowController extends ChangeNotifier {
  SnowController({
    required OpenMeteoService weatherService,
    required DemTileService demService,
    MeteoFranceService? meteoFranceService,
    OfflineOuting? Function(double lat, double lng)? offlineOutingFinder,
  })  : _weatherService = weatherService,
        _demService = demService,
        _meteoFranceService = meteoFranceService ?? MeteoFranceService(),
        _offlineOutingFinder = offlineOutingFinder;

  final OpenMeteoService _weatherService;
  final DemTileService _demService;
  final MeteoFranceService _meteoFranceService;
  final OfflineOuting? Function(double lat, double lng)? _offlineOutingFinder;
  final Map<String, SnowDepthCurve> _sectorDepthCurves =
      <String, SnowDepthCurve>{};

  bool _isVisible = false;
  double _opacity = 0.58;
  bool _isLoading = false;
  bool _isRiskVisible = false;
  double _riskOpacity = 0.58;
  bool _isRiskLoading = false;
  BeraBulletin? _currentBera;
  int? _activeBeraMassifId;
  String? _errorMessage;
  SnowDepthCurve? _currentDepthCurve;
  ({double lat, double lng})? _lastSectorCenter;
  SnowPointEstimate? _inspectedPoint;
  SnowAnalysisReport? _inspectedReport;
  bool _isInspectedDepthLoading = false;
  int _offlineErrorSeq = 0;
  ({double lat, double lng})? _pendingInspectLocation;
  int _inspectRequestSeq = 0;
  String? _activeLoadSectorKey;
  Future<void>? _activeLoadFuture;
  SnowAlgorithmConfig _algorithmConfig = SnowAlgorithmConfig.defaults;

  static const Duration _pointCacheTtl = Duration(minutes: 15);
  static const int _maxCachedPoints = 40;
  final Map<String, ({SnowAnalysisReport report, DateTime cachedAt})>
      _pointReportCache =
      <String, ({SnowAnalysisReport report, DateTime cachedAt})>{};
  final Map<String, ({SnowPointEstimate estimate, DateTime cachedAt})>
      _pointEstimateCache =
      <String, ({SnowPointEstimate estimate, DateTime cachedAt})>{};
  final Map<String, ({SnowLookupTable table, DateTime cachedAt, bool isOfflinePack})>
      _sectorLookupCache =
      <String, ({SnowLookupTable table, DateTime cachedAt, bool isOfflinePack})>{};

  String _pointCacheKey(double lat, double lng) =>
      '${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}';

  bool get isVisible => _isVisible;
  double get opacity => _opacity;
  bool get isLoading => _isLoading;
  bool get isRiskVisible => _isRiskVisible;
  double get riskOpacity => _riskOpacity;
  bool get isRiskLoading => _isRiskLoading;
  BeraBulletin? get currentBera => _currentBera;
  bool get isBeraRateLimited => _meteoFranceService.isRateLimited;
  String? get errorMessage => _errorMessage;
  SnowDepthCurve? get currentDepthCurve => _currentDepthCurve;
  SnowPointEstimate? get inspectedPoint => _inspectedPoint;
  bool get isInspectedDepthLoading => _isInspectedDepthLoading;
  int get offlineErrorSeq => _offlineErrorSeq;
  ({double lat, double lng})? get pendingInspectLocation =>
      _pendingInspectLocation;
  bool get isInspectingPoint => _pendingInspectLocation != null;
  SnowAlgorithmConfig get algorithmConfig => _algorithmConfig;

  /// Met à jour les paramètres de l'algorithme et invalide les caches mémoire.
  void updateAlgorithmConfig(SnowAlgorithmConfig next) {
    if (_algorithmConfig == next) return;
    _algorithmConfig = next;
    final reloadCenter = _lastSectorCenter;
    _sectorDepthCurves.clear();
    _sectorLookupCache.clear();
    _pointReportCache.clear();
    _pointEstimateCache.clear();
    SnowRenderWorker.instance.clearCache();
    _currentDepthCurve = null;
    _inspectedPoint = null;
    _inspectedReport = null;
    _pendingInspectLocation = null;
    _inspectRequestSeq++;
    notifyListeners();

    if (_isVisible && reloadCenter != null) {
      ensureSectorLoaded(lat: reloadCenter.lat, lng: reloadCenter.lng);
    }
  }

  void toggleVisibility({
    required double lat,
    required double lng,
  }) {
    _isVisible = !_isVisible;
    if (!_isVisible) {
      _inspectedPoint = null;
      _errorMessage = null;
    }
    notifyListeners();

    if (_isVisible) {
      ensureSectorLoaded(lat: lat, lng: lng);
    }
  }

  void setOpacity(double value) {
    final clamped = value.clamp(0.15, 0.95);
    if ((_opacity - clamped).abs() < 0.005) return;
    _opacity = clamped;
    notifyListeners();
  }

  void toggleRiskVisibility({
    required double lat,
    required double lng,
  }) {
    _isRiskVisible = !_isRiskVisible;
    notifyListeners();
    if (_isRiskVisible) {
      ensureBeraLoaded(lat: lat, lng: lng);
    }
  }

  void setRiskOpacity(double value) {
    final clamped = value.clamp(0.15, 0.95);
    if ((_riskOpacity - clamped).abs() < 0.005) return;
    _riskOpacity = clamped;
    notifyListeners();
  }

  /// Charge le BERA du massif correspondant au centre de la carte (offline-first).
  Future<void> ensureBeraLoaded({
    required double lat,
    required double lng,
  }) async {
    _isRiskLoading = true;
    notifyListeners();
    try {
      final hasOffline = _offlineOutingFinder?.call(lat, lng) != null;
      final bera = await _meteoFranceService.fetchBera(
        lat: lat,
        lng: lng,
        offlineOnly: hasOffline,
      );
      if (bera != null && bera.massifId != _activeBeraMassifId) {
        _activeBeraMassifId = bera.massifId;
        _currentBera = bera;
      } else if (bera != null) {
        _currentBera = bera;
      }
    } finally {
      _isRiskLoading = false;
      notifyListeners();
    }
  }

  /// Récupère le BERA officiel du massif le plus proche d'un point (cache SQLite / offline-first)
  /// sans modifier l'état d'affichage de la couche risque sur la carte.
  Future<BeraBulletin?> fetchBeraForLocation({
    required double lat,
    required double lng,
  }) {
    final hasOffline = _offlineOutingFinder?.call(lat, lng) != null;
    return _meteoFranceService.fetchBera(
      lat: lat,
      lng: lng,
      offlineOnly: hasOffline,
    );
  }

  void clearInspectedPoint() {
    if (_inspectedPoint == null &&
        _pendingInspectLocation == null &&
        !_isInspectedDepthLoading) {
      return;
    }
    _inspectRequestSeq++;
    _inspectedPoint = null;
    _inspectedReport = null;
    _isInspectedDepthLoading = false;
    _pendingInspectLocation = null;
    notifyListeners();
  }

  /// Charge les données brutes de hauteur de neige du secteur (ancres Nivôse +
  /// Open-Meteo `snow_depth`) pour la heatmap carte et la bulle rapide.
  Future<void> ensureSectorLoaded({
    required double lat,
    required double lng,
  }) async {
    final sector = OpenMeteoConfig.sectorFor(lat, lng);
    final hasOfflineOuting = _offlineOutingFinder?.call(lat, lng) != null;
    _lastSectorCenter = (lat: sector.lat, lng: sector.lng);

    final existing = _sectorDepthCurves[sector.key];
    if (existing != null && existing.isOfflinePack == hasOfflineOuting) {
      if (_currentDepthCurve?.sectorKey != existing.sectorKey) {
        _currentDepthCurve = existing;
        _errorMessage = null;
        notifyListeners();
      }
      return;
    }

    if (_activeLoadSectorKey == sector.key && _activeLoadFuture != null) {
      return _activeLoadFuture!;
    }
    _activeLoadSectorKey = sector.key;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final future = _loadSectorInternal(
      sector: sector,
      hasOfflineOuting: hasOfflineOuting,
    );
    _activeLoadFuture = future;
    try {
      await future;
    } finally {
      if (_activeLoadSectorKey == sector.key) {
        _activeLoadSectorKey = null;
        _activeLoadFuture = null;
      }
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadSectorInternal({
    required ({String key, double lat, double lng}) sector,
    required bool hasOfflineOuting,
  }) async {
    try {
      final results = await Future.wait<List<SnowAnchorPoint>>(
        <Future<List<SnowAnchorPoint>>>[
          _weatherService.fetchSnowAnchors(
            lat: sector.lat,
            lng: sector.lng,
            offlineOnly: hasOfflineOuting,
          ),
          _meteoFranceService.fetchNivoseAnchors(
            lat: sector.lat,
            lng: sector.lng,
            offlineOnly: hasOfflineOuting,
          ),
        ],
      );
      final nwpAnchors = results[0];
      final nivoseAnchors = results[1];
      final mergedAnchors = _mergeAnchorsPrioritizingNivose(
        nivoseAnchors,
        nwpAnchors,
      );

      final curve = SnowDepthCurve.fromAnchors(
        sectorKey: sector.key,
        computedAtUtc: DateTime.now().toUtc(),
        rawAnchors: mergedAnchors,
        bareSnowThresholdCm: _algorithmConfig.bareSnowThresholdCm,
        enableSlopeHolding: _algorithmConfig.enableSlopeHolding,
        slopeHoldingStartDeg: _algorithmConfig.slopeHoldingStartDeg,
        slopeHoldingZeroDeg: _algorithmConfig.slopeHoldingZeroDeg,
        isOfflinePack: hasOfflineOuting,
      );

      _sectorDepthCurves[sector.key] = curve;
      _currentDepthCurve = curve;
    } catch (e, st) {
      debugPrint('SnowController.ensureSectorLoaded error: $e\n$st');
      _errorMessage = 'Données neige indisponibles';
    }
  }

  /// Estime rapidement la hauteur de neige brute sur un point précis (appui long
  /// sur la carte) à partir des ancres externes du secteur (identique en ligne
  /// et hors-ligne). L'analyse V4 complète se lance à l'ouverture de
  /// `SnowAnalysisPage`.
  Future<void> inspectPoint({
    required double lat,
    required double lng,
    int zoom = 13,
  }) async {
    final reqId = ++_inspectRequestSeq;
    _inspectedPoint = null;
    _inspectedReport = null;
    _isInspectedDepthLoading = false;
    _pendingInspectLocation = (lat: lat, lng: lng);
    notifyListeners();

    final hasOfflineOuting = _offlineOutingFinder?.call(lat, lng) != null;

    final ({double elevationM, double slopeDeg, double aspectDeg})? terrain;
    try {
      terrain = await _demService.samplePoint(
        lat: lat,
        lng: lng,
        zoom: zoom,
        offlineOnly: hasOfflineOuting,
      );
    } catch (e, st) {
      debugPrint('SnowController.inspectPoint DEM error: $e\n$st');
      if (reqId == _inspectRequestSeq) {
        _pendingInspectLocation = null;
        _offlineErrorSeq++;
        notifyListeners();
      }
      return;
    }
    if (reqId != _inspectRequestSeq) return;

    if (terrain == null) {
      _pendingInspectLocation = null;
      notifyListeners();
      return;
    }

    final sector = OpenMeteoConfig.sectorFor(lat, lng);
    final cachedCurve = _sectorDepthCurves[sector.key] ??
        (_currentDepthCurve?.sectorKey == sector.key
            ? _currentDepthCurve
            : null);
    final pointBeraFuture = _meteoFranceService.fetchBera(
      lat: lat,
      lng: lng,
      offlineOnly: hasOfflineOuting,
    );

    _pendingInspectLocation = null;
    _isInspectedDepthLoading = cachedCurve == null;
    _inspectedPoint = SnowPointEstimate(
      lat: lat,
      lng: lng,
      elevationM: terrain.elevationM,
      slopeDeg: terrain.slopeDeg,
      aspectDeg: terrain.aspectDeg,
      profile: cachedCurve != null
          ? cachedCurve.lookupProfile(
              elevationM: terrain.elevationM,
              slopeDeg: terrain.slopeDeg,
            )
          : SnowProfile.bare,
      isOfflinePack: hasOfflineOuting,
    );
    notifyListeners();

    if (cachedCurve != null) {
      final pointBera = await pointBeraFuture;
      if (reqId != _inspectRequestSeq) return;
      if (pointBera != null) {
        _inspectedPoint = SnowPointEstimate(
          lat: lat,
          lng: lng,
          elevationM: terrain.elevationM,
          slopeDeg: terrain.slopeDeg,
          aspectDeg: terrain.aspectDeg,
          profile: cachedCurve.lookupProfile(
            elevationM: terrain.elevationM,
            slopeDeg: terrain.slopeDeg,
          ),
          bera: pointBera,
          isOfflinePack: hasOfflineOuting,
        );
        notifyListeners();
      }
      return;
    }

    // Affiche la hauteur dès que les ancres du secteur sont prêtes, sans jamais
    // bloquer la bulle sur l'appel réseau BERA Météo-France.
    await ensureSectorLoaded(lat: lat, lng: lng);
    if (reqId != _inspectRequestSeq) return;

    final loadedCurve = _sectorDepthCurves[sector.key] ??
        (_currentDepthCurve?.sectorKey == sector.key
            ? _currentDepthCurve
            : null);
    _isInspectedDepthLoading = false;
    _inspectedPoint = SnowPointEstimate(
      lat: lat,
      lng: lng,
      elevationM: terrain.elevationM,
      slopeDeg: terrain.slopeDeg,
      aspectDeg: terrain.aspectDeg,
      profile: loadedCurve != null
          ? loadedCurve.lookupProfile(
              elevationM: terrain.elevationM,
              slopeDeg: terrain.slopeDeg,
            )
          : SnowProfile.bare,
      isOfflinePack: hasOfflineOuting,
    );
    notifyListeners();

    // Enrichit la bulle avec le BERA de façon asynchrone une fois disponible.
    final pointBera = await pointBeraFuture;
    if (reqId != _inspectRequestSeq || pointBera == null) return;
    final current = _inspectedPoint;
    if (current == null) return;
    _inspectedPoint = SnowPointEstimate(
      lat: current.lat,
      lng: current.lng,
      elevationM: current.elevationM,
      slopeDeg: current.slopeDeg,
      aspectDeg: current.aspectDeg,
      profile: current.profile,
      bera: pointBera,
      isOfflinePack: current.isOfflinePack,
    );
    notifyListeners();
  }

  /// Retourne le rapport V4 exact (réutilise le cache mémoire par point pour
  /// éviter tout recalcul à la réouverture d'une page ou d'un tracé).
  Future<SnowAnalysisReport> analyzePointDetailed(
    SnowPointEstimate estimate, {
    ValueChanged<String>? onStatus,
  }) async {
    final key = _pointCacheKey(estimate.lat, estimate.lng);
    final entry = _pointReportCache[key];
    if (entry != null &&
        DateTime.now().difference(entry.cachedAt) < _pointCacheTtl &&
        entry.report.config == _algorithmConfig) {
      return entry.report;
    }
    final cached = _inspectedReport;
    if (cached != null &&
        (cached.lat - estimate.lat).abs() < 1e-6 &&
        (cached.lng - estimate.lng).abs() < 1e-6 &&
        cached.config == _algorithmConfig) {
      _putReportCache(key, cached);
      return cached;
    }
    final report = await _computePointReport(
      lat: estimate.lat,
      lng: estimate.lng,
      elevationM: estimate.elevationM,
      slopeDeg: estimate.slopeDeg,
      aspectDeg: estimate.aspectDeg,
      onStatus: onStatus,
    );
    _putReportCache(key, report);
    return report;
  }

  /// Estime la qualité de neige et le risque BERA d'un point (ex. fiche Carnet)
  /// sans modifier la bulle d'inspection active sur la carte (avec cache 15 min).
  Future<SnowPointEstimate?> estimatePoint({
    required double lat,
    required double lng,
    int zoom = 13,
    ValueChanged<String>? onStatus,
  }) async {
    final key = _pointCacheKey(lat, lng);
    final entry = _pointEstimateCache[key];
    if (entry != null &&
        DateTime.now().difference(entry.cachedAt) < _pointCacheTtl) {
      return entry.estimate;
    }
    final existing = _inspectedPoint;
    if (existing != null &&
        (existing.lat - lat).abs() < 1e-6 &&
        (existing.lng - lng).abs() < 1e-6 &&
        existing.bera != null) {
      _putEstimateCache(key, existing);
      return existing;
    }

    try {
      final hasOfflineOuting = _offlineOutingFinder?.call(lat, lng) != null;
      onStatus?.call('Lecture du relief local (MNT)…');
      final terrain = await _demService.samplePoint(
        lat: lat,
        lng: lng,
        zoom: zoom,
        offlineOnly: hasOfflineOuting,
      );
      if (terrain == null) return null;

      final report = await _computePointReport(
        lat: lat,
        lng: lng,
        elevationM: terrain.elevationM,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
        onStatus: onStatus,
      );
      _inspectedReport = report;
      _putReportCache(key, report);
      final estimate = SnowPointEstimate(
        lat: lat,
        lng: lng,
        elevationM: terrain.elevationM,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
        profile: report.finalProfile,
        bera: report.bera,
        isOfflinePack: report.isOfflinePack,
      );
      _putEstimateCache(key, estimate);
      return estimate;
    } catch (e, st) {
      debugPrint('SnowController.estimatePoint error: $e\n$st');
      return null;
    }
  }

  void _putReportCache(String key, SnowAnalysisReport report) {
    if (_pointReportCache.length >= _maxCachedPoints) {
      _pointReportCache.remove(_pointReportCache.keys.first);
    }
    _pointReportCache[key] = (report: report, cachedAt: DateTime.now());
  }

  void _putEstimateCache(String key, SnowPointEstimate estimate) {
    if (_pointEstimateCache.length >= _maxCachedPoints) {
      _pointEstimateCache.remove(_pointEstimateCache.keys.first);
    }
    _pointEstimateCache[key] = (estimate: estimate, cachedAt: DateTime.now());
  }

  /// Vide intégralement tous les caches mémoire (points, rapports, courbes de
  /// secteur, BERA actif et inspection en cours).
  void clearPointCaches() {
    _inspectRequestSeq++;
    _pointReportCache.clear();
    _pointEstimateCache.clear();
    _sectorDepthCurves.clear();
    _sectorLookupCache.clear();
    _currentDepthCurve = null;
    _currentBera = null;
    _activeBeraMassifId = null;
    _inspectedPoint = null;
    _inspectedReport = null;
    _pendingInspectLocation = null;
    _isInspectedDepthLoading = false;
    notifyListeners();
  }

  /// Exécute exactement le même moteur physique V4 (`analyzePoint`) en ligne et
  /// hors-ligne (sur les données locales SQLite de la sortie téléchargée).
  Future<SnowAnalysisReport> _computePointReport({
    required double lat,
    required double lng,
    required double elevationM,
    required double slopeDeg,
    required double aspectDeg,
    ValueChanged<String>? onStatus,
  }) async {
    final sector = OpenMeteoConfig.sectorFor(lat, lng);
    final hasOfflineOuting = _offlineOutingFinder?.call(lat, lng) != null;

    final pending = hasOfflineOuting
        ? <String>['Lecture des données hors-ligne…']
        : <String>[
            'Météo saisonnière (Open-Meteo)…',
            'Profil d\'ancrage (Open-Meteo)…',
            if (MeteoFranceConfig.hasDpobsKey) 'Balises Nivôse (Météo-France)…',
            if (MeteoFranceConfig.hasDpbraKey) 'Bulletin BERA (Météo-France)…',
            'Calcul du masque d\'horizon…',
          ];

    void emitPending() {
      if (onStatus == null || pending.isEmpty) return;
      onStatus(pending.first);
    }

    Future<T> tracked<T>(String label, Future<T> future) {
      return future.whenComplete(() {
        pending.remove(label);
        emitPending();
      });
    }

    emitPending();
    final results = await Future.wait<Object?>(<Future<Object?>>[
      tracked(
        'Météo saisonnière (Open-Meteo)…',
        _weatherService.fetchSeasonHours(
          lat: sector.lat,
          lng: sector.lng,
          offlineOnly: hasOfflineOuting,
        ),
      ),
      tracked(
        'Profil d\'ancrage (Open-Meteo)…',
        _weatherService.fetchSnowAnchors(
          lat: sector.lat,
          lng: sector.lng,
          offlineOnly: hasOfflineOuting,
        ),
      ),
      if (MeteoFranceConfig.hasDpobsKey && !hasOfflineOuting)
        tracked(
          'Balises Nivôse (Météo-France)…',
          _meteoFranceService.fetchNivoseAnchors(
            lat: lat,
            lng: lng,
            offlineOnly: hasOfflineOuting,
          ),
        )
      else
        _meteoFranceService.fetchNivoseAnchors(
          lat: lat,
          lng: lng,
          offlineOnly: hasOfflineOuting,
        ),
      if (MeteoFranceConfig.hasDpbraKey && !hasOfflineOuting)
        tracked(
          'Bulletin BERA (Météo-France)…',
          _meteoFranceService.fetchBera(
            lat: lat,
            lng: lng,
            offlineOnly: hasOfflineOuting,
          ),
        )
      else
        _meteoFranceService.fetchBera(
          lat: lat,
          lng: lng,
          offlineOnly: hasOfflineOuting,
        ),
      tracked(
        'Calcul du masque d\'horizon…',
        _demService.sampleHorizonProfile(
          lat: lat,
          lng: lng,
          offlineOnly: hasOfflineOuting,
        ),
      ),
      _weatherService.fetchLocalWindHours(
        lat: lat,
        lng: lng,
        offlineOnly: hasOfflineOuting,
      ),
    ]);
    final hours = results[0] as List<WeatherHour>;
    final nwpAnchors = results[1] as List<SnowAnchorPoint>;
    final nivoseAnchors = results[2] as List<SnowAnchorPoint>;
    final bera = results[3] as BeraBulletin?;
    final horizon = results[4] as HorizonProfile;
    final localWindByEpoch =
        results[5] as Map<int, ({double windKmh, double gustsKmh})>;

    final mergedAnchors = _mergeAnchorsPrioritizingNivose(
      nivoseAnchors,
      nwpAnchors,
    );

    onStatus?.call('Simulation du manteau neigeux…');
    return compute(
      SnowAlgorithm.analyzePoint,
      SnowPointAnalysisInput(
        sectorKey: sector.key,
        lat: lat,
        lng: lng,
        elevationM: elevationM,
        slopeDeg: slopeDeg,
        aspectDeg: aspectDeg,
        hours: hours,
        anchors: mergedAnchors,
        nivoseAnchorsCount: nivoseAnchors.length,
        horizon: horizon,
        bera: bera,
        isOfflinePack: hasOfflineOuting,
        config: _algorithmConfig,
        localWindByEpoch: localWindByEpoch,
      ),
    );
  }

  /// Privilégie les vraies balises Nivôse en filtrant les points Open-Meteo
  /// situés à moins de ±300 m d'altitude d'une balise réelle (évite la dilution PAVA).
  static List<SnowAnchorPoint> _mergeAnchorsPrioritizingNivose(
    List<SnowAnchorPoint> nivoseAnchors,
    List<SnowAnchorPoint> nwpAnchors,
  ) {
    if (nivoseAnchors.isEmpty) return nwpAnchors;
    final filteredNwp = nwpAnchors.where((nwp) {
      for (final niv in nivoseAnchors) {
        if ((nwp.elevationM - niv.elevationM).abs() < 300.0) return false;
      }
      return true;
    });
    return <SnowAnchorPoint>[...nivoseAnchors, ...filteredNwp];
  }

  /// Indique si une sortie hors-ligne téléchargée et prête couvre `(lat, lng)`.
  bool hasOfflineOutingAt(double lat, double lng) =>
      _offlineOutingFinder?.call(lat, lng) != null;

  /// Charge et met en cache la table de pentes virtuelles (`SnowLookupTable`)
  /// du secteur pour l'évaluation temps réel (ex. Boussole à puff).
  /// Utilise strictement les données locales téléchargées si une sortie
  /// hors-ligne couvre `(lat, lng)`.
  Future<SnowLookupTable?> loadSectorLookupTable({
    required double lat,
    required double lng,
  }) async {
    final sector = OpenMeteoConfig.sectorFor(lat, lng);
    final hasOfflineOuting = _offlineOutingFinder?.call(lat, lng) != null;
    final cached = _sectorLookupCache[sector.key];
    if (cached != null &&
        cached.isOfflinePack == hasOfflineOuting &&
        DateTime.now().difference(cached.cachedAt) <
            const Duration(minutes: 30)) {
      return cached.table;
    }

    try {
      final results = await Future.wait<Object?>(<Future<Object?>>[
        _weatherService.fetchSeasonHours(
          lat: sector.lat,
          lng: sector.lng,
          offlineOnly: hasOfflineOuting,
        ),
        _weatherService.fetchSnowAnchors(
          lat: sector.lat,
          lng: sector.lng,
          offlineOnly: hasOfflineOuting,
        ),
        _meteoFranceService.fetchNivoseAnchors(
          lat: lat,
          lng: lng,
          offlineOnly: hasOfflineOuting,
        ),
      ]);
      final hours = results[0] as List<WeatherHour>;
      final nwpAnchors = results[1] as List<SnowAnchorPoint>;
      final nivoseAnchors = results[2] as List<SnowAnchorPoint>;
      final mergedAnchors = _mergeAnchorsPrioritizingNivose(
        nivoseAnchors,
        nwpAnchors,
      );

      final table = await compute(
        SnowAlgorithm.simulate,
        SnowSimulationInput(
          sectorKey: sector.key,
          centerLat: sector.lat,
          centerLng: sector.lng,
          hours: hours,
          anchors: mergedAnchors,
          config: _algorithmConfig,
        ),
      );
      _sectorLookupCache[sector.key] = (
        table: table,
        cachedAt: DateTime.now(),
        isOfflinePack: hasOfflineOuting,
      );
      return table;
    } catch (e, st) {
      debugPrint('SnowController.loadSectorLookupTable error: $e\n$st');
      return null;
    }
  }

  /// Échantillonne le relief local (altitude, pente, exposition) pour un point
  /// cible (offline-first via le cache MNT local).
  Future<({double elevationM, double slopeDeg, double aspectDeg})?>
      sampleTerrainPoint({
    required double lat,
    required double lng,
    int zoom = 13,
    bool? forceOfflineOnly,
  }) async {
    final offlineOnly =
        forceOfflineOnly ?? (_offlineOutingFinder?.call(lat, lng) != null);
    final sample = await _demService.samplePoint(
      lat: lat,
      lng: lng,
      zoom: zoom,
      offlineOnly: offlineOnly,
    );
    if (sample == null) return null;
    return (
      elevationM: sample.elevationM,
      slopeDeg: sample.slopeDeg,
      aspectDeg: sample.aspectDeg,
    );
  }
}
