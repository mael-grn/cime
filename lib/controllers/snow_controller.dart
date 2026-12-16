import 'package:flutter/foundation.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/enums/snow_overlay_mode.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/utils/dem_horizon_utils.dart';

/// Contrôleur d'état de la couche d'estimation d'enneigement (quantité & qualité).
final class SnowController extends ChangeNotifier {
  SnowController({
    required OpenMeteoService weatherService,
    required DemTileService demService,
    MeteoFranceService? meteoFranceService,
  })  : _weatherService = weatherService,
        _demService = demService,
        _meteoFranceService = meteoFranceService ?? MeteoFranceService();

  final OpenMeteoService _weatherService;
  final DemTileService _demService;
  final MeteoFranceService _meteoFranceService;
  final Map<String, SnowLookupTable> _sectorTables = <String, SnowLookupTable>{};

  bool _isVisible = false;
  SnowOverlayMode _mode = SnowOverlayMode.depth;
  double _opacity = 0.58;
  bool _isLoading = false;
  bool _isRiskVisible = false;
  double _riskOpacity = 0.58;
  bool _isRiskLoading = false;
  BeraBulletin? _currentBera;
  int? _activeBeraMassifId;
  String? _errorMessage;
  SnowLookupTable? _currentTable;
  SnowPointEstimate? _inspectedPoint;
  SnowAnalysisReport? _inspectedReport;
  ({double lat, double lng})? _pendingInspectLocation;
  int _inspectRequestSeq = 0;
  String? _activeLoadSectorKey;
  SnowAlgorithmConfig _algorithmConfig = SnowAlgorithmConfig.defaults;

  bool get isVisible => _isVisible;
  SnowOverlayMode get mode => _mode;
  double get opacity => _opacity;
  bool get isLoading => _isLoading;
  bool get isRiskVisible => _isRiskVisible;
  double get riskOpacity => _riskOpacity;
  bool get isRiskLoading => _isRiskLoading;
  BeraBulletin? get currentBera => _currentBera;
  String? get errorMessage => _errorMessage;
  SnowLookupTable? get currentTable => _currentTable;
  SnowPointEstimate? get inspectedPoint => _inspectedPoint;
  ({double lat, double lng})? get pendingInspectLocation =>
      _pendingInspectLocation;
  bool get isInspectingPoint => _pendingInspectLocation != null;
  SnowAlgorithmConfig get algorithmConfig => _algorithmConfig;

  /// Met à jour les paramètres de l'algorithme et invalide les tables simulées.
  void updateAlgorithmConfig(SnowAlgorithmConfig next) {
    if (_algorithmConfig == next) return;
    _algorithmConfig = next;
    final existingTable = _currentTable;
    final reloadCenter = existingTable != null
        ? (lat: existingTable.centerLat, lng: existingTable.centerLng)
        : null;
    _sectorTables.clear();
    _currentTable = null;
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

  void toggleMode() {
    _mode = _mode.toggled;
    notifyListeners();
  }

  void setMode(SnowOverlayMode next) {
    if (_mode == next) return;
    _mode = next;
    notifyListeners();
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
      final bera = await _meteoFranceService.fetchBera(lat: lat, lng: lng);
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

  void clearInspectedPoint() {
    if (_inspectedPoint == null && _pendingInspectLocation == null) return;
    _inspectRequestSeq++;
    _inspectedPoint = null;
    _inspectedReport = null;
    _pendingInspectLocation = null;
    notifyListeners();
  }

  /// Charge la météo saisonnière du secteur et simule la table en Isolate si nécessaire.
  Future<void> ensureSectorLoaded({
    required double lat,
    required double lng,
  }) async {
    final sector = OpenMeteoConfig.sectorFor(lat, lng);

    final existing = _sectorTables[sector.key];
    if (existing != null) {
      if (_currentTable?.sectorKey != existing.sectorKey) {
        _currentTable = existing;
        _errorMessage = null;
        notifyListeners();
      }
      return;
    }

    if (_activeLoadSectorKey == sector.key) return;
    _activeLoadSectorKey = sector.key;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait<Object>(<Future<Object>>[
        _weatherService.fetchSeasonHours(
          lat: sector.lat,
          lng: sector.lng,
        ),
        _weatherService.fetchSnowAnchors(
          lat: sector.lat,
          lng: sector.lng,
        ),
      ]);
      final hours = results[0] as List<WeatherHour>;
      final anchors = results[1] as List<SnowAnchorPoint>;

      final table = await compute(
        SnowAlgorithm.simulate,
        SnowSimulationInput(
          sectorKey: sector.key,
          centerLat: sector.lat,
          centerLng: sector.lng,
          hours: hours,
          anchors: anchors,
          config: _algorithmConfig,
        ),
      );

      _sectorTables[sector.key] = table;
      _currentTable = table;
    } catch (e, st) {
      debugPrint('SnowController.ensureSectorLoaded error: $e\n$st');
      _errorMessage = 'Météo indisponible';
    } finally {
      if (_activeLoadSectorKey == sector.key) {
        _activeLoadSectorKey = null;
      }
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Estime l'enneigement et la qualité sur un point précis (appui long sur la carte).
  /// Affiche immédiatement la bulle en état de chargement pendant la récupération.
  Future<void> inspectPoint({
    required double lat,
    required double lng,
    int zoom = 13,
  }) async {
    final reqId = ++_inspectRequestSeq;
    _inspectedPoint = null;
    _inspectedReport = null;
    _pendingInspectLocation = (lat: lat, lng: lng);
    notifyListeners();

    final ({double elevationM, double slopeDeg, double aspectDeg})? terrain;
    try {
      terrain = await _demService.samplePoint(
        lat: lat,
        lng: lng,
        zoom: zoom,
      );
    } catch (e, st) {
      debugPrint('SnowController.inspectPoint DEM error: $e\n$st');
      if (reqId == _inspectRequestSeq) {
        _pendingInspectLocation = null;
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

    try {
      final report = await _computePointReport(
        lat: lat,
        lng: lng,
        elevationM: terrain.elevationM,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
      );
      if (reqId != _inspectRequestSeq) return;

      _pendingInspectLocation = null;
      _inspectedReport = report;
      _inspectedPoint = SnowPointEstimate(
        lat: lat,
        lng: lng,
        elevationM: terrain.elevationM,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
        profile: report.finalProfile,
        bera: report.bera,
      );
      notifyListeners();
    } catch (e, st) {
      debugPrint('SnowController.inspectPoint V4 error: $e\n$st');
      if (reqId == _inspectRequestSeq) {
        _pendingInspectLocation = null;
        notifyListeners();
      }
    }
  }

  /// Retourne le rapport V4 exact (réutilise le cache de l'appui long pour une
  /// cohérence à 100 % entre la bulle et la page d'analyse, sans double calcul).
  Future<SnowAnalysisReport> analyzePointDetailed(
    SnowPointEstimate estimate,
  ) async {
    final cached = _inspectedReport;
    if (cached != null &&
        (cached.lat - estimate.lat).abs() < 1e-6 &&
        (cached.lng - estimate.lng).abs() < 1e-6 &&
        cached.config == _algorithmConfig) {
      return cached;
    }
    return _computePointReport(
      lat: estimate.lat,
      lng: estimate.lng,
      elevationM: estimate.elevationM,
      slopeDeg: estimate.slopeDeg,
      aspectDeg: estimate.aspectDeg,
    );
  }

  Future<SnowAnalysisReport> _computePointReport({
    required double lat,
    required double lng,
    required double elevationM,
    required double slopeDeg,
    required double aspectDeg,
  }) async {
    final sector = OpenMeteoConfig.sectorFor(lat, lng);
    final results = await Future.wait<Object?>(<Future<Object?>>[
      _weatherService.fetchSeasonHours(lat: sector.lat, lng: sector.lng),
      _weatherService.fetchSnowAnchors(lat: sector.lat, lng: sector.lng),
      _meteoFranceService.fetchNivoseAnchors(lat: lat, lng: lng),
      _meteoFranceService.fetchBera(lat: lat, lng: lng),
      _demService.sampleHorizonProfile(lat: lat, lng: lng),
    ]);
    final hours = results[0] as List<WeatherHour>;
    final nwpAnchors = results[1] as List<SnowAnchorPoint>;
    final nivoseAnchors = results[2] as List<SnowAnchorPoint>;
    final bera = results[3] as BeraBulletin?;
    final horizon = results[4] as HorizonProfile;

    final mergedAnchors = <SnowAnchorPoint>[...nivoseAnchors, ...nwpAnchors];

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
        config: _algorithmConfig,
      ),
    );
  }
}
