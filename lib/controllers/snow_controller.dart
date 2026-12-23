import 'package:flutter/foundation.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/enums/snow_overlay_mode.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/offline_outing.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/snow_table_4d.dart';
import 'package:cime/models/snow_timeline_event.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/services/snow_render_worker.dart';
import 'package:cime/services/snow_table_4d_store.dart';
import 'package:cime/utils/dem_horizon_utils.dart';

/// Contrôleur d'état de la couche d'estimation d'enneigement (quantité & qualité).
final class SnowController extends ChangeNotifier {
  SnowController({
    required OpenMeteoService weatherService,
    required DemTileService demService,
    MeteoFranceService? meteoFranceService,
    SnowTable4DStore? table4DStore,
    OfflineOuting? Function(double lat, double lng)? offlineOutingFinder,
  })  : _weatherService = weatherService,
        _demService = demService,
        _meteoFranceService = meteoFranceService ?? MeteoFranceService(),
        _table4DStore = table4DStore ?? SnowTable4DStore(),
        _offlineOutingFinder = offlineOutingFinder;

  final OpenMeteoService _weatherService;
  final DemTileService _demService;
  final MeteoFranceService _meteoFranceService;
  final SnowTable4DStore _table4DStore;
  final OfflineOuting? Function(double lat, double lng)? _offlineOutingFinder;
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
  bool _isInspectedDepthLoading = false;
  int _offlineErrorSeq = 0;
  ({double lat, double lng})? _pendingInspectLocation;
  int _inspectRequestSeq = 0;
  String? _activeLoadSectorKey;
  SnowAlgorithmConfig _algorithmConfig = SnowAlgorithmConfig.defaults;
  static const Duration _pointCacheTtl = Duration(minutes: 15);
  static const int _maxCachedPoints = 40;
  final Map<String, ({SnowAnalysisReport report, DateTime cachedAt})>
      _pointReportCache =
      <String, ({SnowAnalysisReport report, DateTime cachedAt})>{};
  final Map<String, ({SnowPointEstimate estimate, DateTime cachedAt})>
      _pointEstimateCache =
      <String, ({SnowPointEstimate estimate, DateTime cachedAt})>{};

  String _pointCacheKey(double lat, double lng) =>
      '${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}';

  bool get isVisible => _isVisible;
  SnowOverlayMode get mode => _mode;
  double get opacity => _opacity;
  bool get isLoading => _isLoading;
  bool get isRiskVisible => _isRiskVisible;
  double get riskOpacity => _riskOpacity;
  bool get isRiskLoading => _isRiskLoading;
  BeraBulletin? get currentBera => _currentBera;
  bool get isBeraRateLimited => _meteoFranceService.isRateLimited;
  String? get errorMessage => _errorMessage;
  SnowLookupTable? get currentTable => _currentTable;
  SnowPointEstimate? get inspectedPoint => _inspectedPoint;
  bool get isInspectedDepthLoading => _isInspectedDepthLoading;
  int get offlineErrorSeq => _offlineErrorSeq;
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
    _pointReportCache.clear();
    _pointEstimateCache.clear();
    SnowRenderWorker.instance.clearCache();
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

  /// Récupère le BERA officiel du massif le plus proche d'un point (cache SQLite / offline-first)
  /// sans modifier l'état d'affichage de la couche risque sur la carte.
  Future<BeraBulletin?> fetchBeraForLocation({
    required double lat,
    required double lng,
  }) {
    return _meteoFranceService.fetchBera(lat: lat, lng: lng);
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
        _meteoFranceService.fetchNivoseAnchors(
          lat: sector.lat,
          lng: sector.lng,
        ),
      ]);
      final hours = results[0] as List<WeatherHour>;
      final nwpAnchors = results[1] as List<SnowAnchorPoint>;
      final nivoseAnchors = results[2] as List<SnowAnchorPoint>;
      final mergedAnchors = <SnowAnchorPoint>[...nivoseAnchors, ...nwpAnchors];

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

  /// Estime rapidement la hauteur de neige sur un point précis (appui long sur la carte)
  /// à partir de la table du secteur (comme le gradient), sans lancer l'analyse V4 complète
  /// ni les appels Nivôse / BERA / horizon. L'analyse V4 complète se lance à l'ouverture
  /// de `SnowAnalysisPage`.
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

    // Priorité absolue aux données hors-ligne uniquement si une sortie active
    // couvre réellement ce point.
    final offline4D = await _loadValidOfflineTable4D(lat, lng, sector.key);
    if (reqId != _inspectRequestSeq) return;
    if (offline4D != null) {
      final cachedBera = await _meteoFranceService.fetchBera(
        lat: lat,
        lng: lng,
        offlineOnly: true,
      );
      if (reqId != _inspectRequestSeq) return;
      final nowUtc = DateTime.now().toUtc();
      final hourIdx = nowUtc
          .difference(offline4D.startDayUtc)
          .inHours
          .clamp(0, SnowTable4D.hoursCount - 1);
      final snap = offline4D.lookupHour(
        elevationM: terrain.elevationM,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
        svf: 0.85,
        hourIdx: hourIdx,
        bareSnowThresholdCm: _algorithmConfig.bareSnowThresholdCm,
        enableSlopeHolding: _algorithmConfig.enableSlopeHolding,
        slopeHoldingStartDeg: _algorithmConfig.slopeHoldingStartDeg,
        slopeHoldingZeroDeg: _algorithmConfig.slopeHoldingZeroDeg,
      );
      _pendingInspectLocation = null;
      _isInspectedDepthLoading = false;
      _inspectedPoint = SnowPointEstimate(
        lat: lat,
        lng: lng,
        elevationM: terrain.elevationM,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
        profile: SnowProfile(
          depthCm: snap.depthCm,
          sweMm: snap.depthCm * 3.0,
          recentSnowCm: 0.0,
          surfaceTempC: snap.tempC,
          liquidWaterMm: 0.0,
          quality: snap.quality,
        ),
        bera: cachedBera,
        isOfflinePack: true,
      );
      notifyListeners();
      return;
    }

    final cachedTable = _sectorTables[sector.key] ??
        (_currentTable?.sectorKey == sector.key ? _currentTable : null);
    final pointBeraFuture = _meteoFranceService.fetchBera(lat: lat, lng: lng);

    // Affiche immédiatement la bulle avec ALT / PENTE / EXPO et la hauteur si la table
    // du secteur est déjà en mémoire ; sinon un loader compact remplace juste le nombre.
    _pendingInspectLocation = null;
    _isInspectedDepthLoading = cachedTable == null;
    _inspectedPoint = SnowPointEstimate(
      lat: lat,
      lng: lng,
      elevationM: terrain.elevationM,
      slopeDeg: terrain.slopeDeg,
      aspectDeg: terrain.aspectDeg,
      profile: cachedTable != null
          ? cachedTable.lookup(
              elevationM: terrain.elevationM,
              slopeDeg: terrain.slopeDeg,
              aspectDeg: terrain.aspectDeg,
            )
          : SnowProfile.bare,
    );
    notifyListeners();

    if (cachedTable != null) {
      final pointBera = await pointBeraFuture;
      if (reqId != _inspectRequestSeq) return;
      if (pointBera != null) {
        _inspectedPoint = SnowPointEstimate(
          lat: lat,
          lng: lng,
          elevationM: terrain.elevationM,
          slopeDeg: terrain.slopeDeg,
          aspectDeg: terrain.aspectDeg,
          profile: cachedTable.lookup(
            elevationM: terrain.elevationM,
            slopeDeg: terrain.slopeDeg,
            aspectDeg: terrain.aspectDeg,
          ),
          bera: pointBera,
        );
        notifyListeners();
      }
      return;
    }

    await Future.wait<Object?>(<Future<Object?>>[
      ensureSectorLoaded(lat: lat, lng: lng),
      pointBeraFuture,
    ]);
    if (reqId != _inspectRequestSeq) return;
    final pointBera = await pointBeraFuture;

    final loadedTable = _sectorTables[sector.key] ??
        (_currentTable?.sectorKey == sector.key ? _currentTable : null);
    _isInspectedDepthLoading = false;
    _inspectedPoint = SnowPointEstimate(
      lat: lat,
      lng: lng,
      elevationM: terrain.elevationM,
      slopeDeg: terrain.slopeDeg,
      aspectDeg: terrain.aspectDeg,
      profile: loadedTable != null
          ? loadedTable.lookup(
              elevationM: terrain.elevationM,
              slopeDeg: terrain.slopeDeg,
              aspectDeg: terrain.aspectDeg,
            )
          : SnowProfile.bare,
      bera: pointBera,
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
      onStatus?.call('Lecture du relief local (MNT)…');
      final terrain = await _demService.samplePoint(
        lat: lat,
        lng: lng,
        zoom: zoom,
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

  /// Vide intégralement tous les caches mémoire (points, rapports, tables de
  /// secteur, BERA actif et inspection en cours).
  void clearPointCaches() {
    _inspectRequestSeq++;
    _pointReportCache.clear();
    _pointEstimateCache.clear();
    _sectorTables.clear();
    _currentTable = null;
    _currentBera = null;
    _activeBeraMassifId = null;
    _inspectedPoint = null;
    _inspectedReport = null;
    _pendingInspectLocation = null;
    _isInspectedDepthLoading = false;
    notifyListeners();
  }

  Future<SnowTable4D?> _loadValidOfflineTable4D(
    double lat,
    double lng,
    String sectorKey,
  ) async {
    final outing = _offlineOutingFinder?.call(lat, lng);
    if (outing == null) return null;
    try {
      final table = await _table4DStore.loadForOuting(outing.id, sectorKey);
      if (table == null) return null;
      final nowUtc = DateTime.now().toUtc();
      final endUtc = table.startDayUtc.add(
        Duration(hours: table.includeTomorrow ? 48 : 24),
      );
      if (nowUtc.isBefore(table.startDayUtc.subtract(const Duration(hours: 6))) ||
          nowUtc.isAfter(endUtc)) {
        return null;
      }
      return table;
    } catch (_) {
      return null;
    }
  }

  SnowAnalysisReport _buildOfflineReport({
    required SnowTable4D table4D,
    required double lat,
    required double lng,
    required double elevationM,
    required double slopeDeg,
    required double aspectDeg,
    BeraBulletin? bera,
  }) {
    final nowUtc = DateTime.now().toUtc();
    final curHourIdx = nowUtc
        .difference(table4D.startDayUtc)
        .inHours
        .clamp(0, SnowTable4D.hoursCount - 1);
    final curSnap = table4D.lookupHour(
      elevationM: elevationM,
      slopeDeg: slopeDeg,
      aspectDeg: aspectDeg,
      svf: 0.85,
      hourIdx: curHourIdx,
      bareSnowThresholdCm: _algorithmConfig.bareSnowThresholdCm,
      enableSlopeHolding: _algorithmConfig.enableSlopeHolding,
      slopeHoldingStartDeg: _algorithmConfig.slopeHoldingStartDeg,
      slopeHoldingZeroDeg: _algorithmConfig.slopeHoldingZeroDeg,
    );

    final dayCount = table4D.includeTomorrow ? 2 : 1;
    final events = <SnowTimelineEvent>[];
    for (var dayIdx = 0; dayIdx < dayCount; dayIdx++) {
      final hourly = <int, SnowHourSnapshot>{};
      var minT = double.infinity;
      var maxT = double.negativeInfinity;
      var maxW = 0.0;
      for (var h = 0; h < 24; h++) {
        final s = table4D.lookupHour(
          elevationM: elevationM,
          slopeDeg: slopeDeg,
          aspectDeg: aspectDeg,
          svf: 0.85,
          hourIdx: dayIdx * 24 + h,
          bareSnowThresholdCm: _algorithmConfig.bareSnowThresholdCm,
          enableSlopeHolding: _algorithmConfig.enableSlopeHolding,
          slopeHoldingStartDeg: _algorithmConfig.slopeHoldingStartDeg,
          slopeHoldingZeroDeg: _algorithmConfig.slopeHoldingZeroDeg,
        );
        hourly[h] = s;
        if (s.tempC < minT) minT = s.tempC;
        if (s.tempC > maxT) maxT = s.tempC;
        if (s.windKmh > maxW) maxW = s.windKmh;
      }
      final refSnap = hourly[12] ?? curSnap;
      final dayDate = table4D.startDayUtc.add(Duration(days: dayIdx));
      events.add(
        SnowTimelineEvent(
          dateUtc: dayDate,
          type: SnowTimelineEventType.currentState,
          title: refSnap.quality.label,
          reason: 'Données enregistrées pour la sortie (hors ligne).',
          depthBeforeCm: refSnap.depthCm,
          depthAfterCm: refSnap.depthCm,
          qualityAfter: refSnap.quality,
          tempC: refSnap.tempC,
          minTempC: minT.isFinite ? minT : refSnap.tempC,
          maxTempC: maxT.isFinite ? maxT : refSnap.tempC,
          windKmh: maxW,
          isForecast: dayIdx > 0,
          hourlySnapshots: hourly,
        ),
      );
    }

    return SnowAnalysisReport(
      lat: lat,
      lng: lng,
      elevationM: elevationM,
      slopeDeg: slopeDeg,
      aspectDeg: aspectDeg,
      computedAtUtc: table4D.computedAtUtc,
      seasonStartUtc: table4D.startDayUtc,
      weatherHoursCount: dayCount * 24,
      finalProfile: SnowProfile(
        depthCm: curSnap.depthCm,
        sweMm: curSnap.depthCm * 3.0,
        recentSnowCm: 0.0,
        surfaceTempC: curSnap.tempC,
        liquidWaterMm: 0.0,
        quality: curSnap.quality,
      ),
      rawPhysicalDepthCm: curSnap.depthCm,
      averageDensityKgM3: 320.0,
      surfaceDensityKgM3: 260.0,
      albedo: 0.72,
      coldContentMm: 0.0,
      windWorked: curSnap.windKmh >= 35.0 ? 1.0 : 0.0,
      leewardLoadBalance: 0.0,
      crustStrengthMm: 0.0,
      hasRefrozenCrust: false,
      meltFreezeCycles: 0,
      totalSnowfallSweMm: 0.0,
      totalRainMm: 0.0,
      totalThermalMeltMm: 0.0,
      totalSolarMeltMm: 0.0,
      totalRainMeltMm: 0.0,
      slopeHoldingFactor: 1.0,
      orographicFactor: 1.0,
      lastAirTempC: curSnap.tempC,
      lastPhaseTempC: curSnap.tempC,
      lastLongwaveCoolingC: 0.0,
      anchorCalibrationApplied: true,
      anchorsUsedCount: 0,
      bera: bera,
      timelineEvents: events.reversed.toList(growable: false),
      isOfflinePack: true,
      config: _algorithmConfig,
    );
  }

  Future<SnowAnalysisReport> _computePointReport({
    required double lat,
    required double lng,
    required double elevationM,
    required double slopeDeg,
    required double aspectDeg,
    ValueChanged<String>? onStatus,
  }) async {
    final sector = OpenMeteoConfig.sectorFor(lat, lng);

    // Priorité absolue aux données hors-ligne uniquement si une sortie active
    // couvre réellement ce point.
    final offline4D = await _loadValidOfflineTable4D(lat, lng, sector.key);
    if (offline4D != null) {
      onStatus?.call('Lecture des données de sortie hors ligne…');
      final cachedBera = await _meteoFranceService.fetchBera(
        lat: lat,
        lng: lng,
        offlineOnly: true,
      );
      return _buildOfflineReport(
        table4D: offline4D,
        lat: lat,
        lng: lng,
        elevationM: elevationM,
        slopeDeg: slopeDeg,
        aspectDeg: aspectDeg,
        bera: cachedBera,
      );
    }
    final pending = <String>[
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
        _weatherService.fetchSeasonHours(lat: sector.lat, lng: sector.lng),
      ),
      tracked(
        'Profil d\'ancrage (Open-Meteo)…',
        _weatherService.fetchSnowAnchors(lat: sector.lat, lng: sector.lng),
      ),
      if (MeteoFranceConfig.hasDpobsKey)
        tracked(
          'Balises Nivôse (Météo-France)…',
          _meteoFranceService.fetchNivoseAnchors(lat: lat, lng: lng),
        )
      else
        _meteoFranceService.fetchNivoseAnchors(lat: lat, lng: lng),
      if (MeteoFranceConfig.hasDpbraKey)
        tracked(
          'Bulletin BERA (Météo-France)…',
          _meteoFranceService.fetchBera(lat: lat, lng: lng),
        )
      else
        _meteoFranceService.fetchBera(lat: lat, lng: lng),
      tracked(
        'Calcul du masque d\'horizon…',
        _demService.sampleHorizonProfile(lat: lat, lng: lng),
      ),
    ]);
    final hours = results[0] as List<WeatherHour>;
    final nwpAnchors = results[1] as List<SnowAnchorPoint>;
    final nivoseAnchors = results[2] as List<SnowAnchorPoint>;
    final bera = results[3] as BeraBulletin?;
    final horizon = results[4] as HorizonProfile;

    final mergedAnchors = <SnowAnchorPoint>[...nivoseAnchors, ...nwpAnchors];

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
        config: _algorithmConfig,
      ),
    );
  }
}
