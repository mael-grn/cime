import 'package:flutter/foundation.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/enums/snow_overlay_mode.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_simulation_engine.dart';

/// Contrôleur d'état de la couche d'estimation d'enneigement (quantité & qualité).
final class SnowController extends ChangeNotifier {
  SnowController({
    required OpenMeteoService weatherService,
    required DemTileService demService,
  })  : _weatherService = weatherService,
        _demService = demService;

  final OpenMeteoService _weatherService;
  final DemTileService _demService;
  final Map<String, SnowLookupTable> _sectorTables = <String, SnowLookupTable>{};

  bool _isVisible = false;
  SnowOverlayMode _mode = SnowOverlayMode.depth;
  double _opacity = 0.58;
  bool _isLoading = false;
  String? _errorMessage;
  SnowLookupTable? _currentTable;
  SnowPointEstimate? _inspectedPoint;
  ({double lat, double lng})? _pendingInspectLocation;
  int _inspectRequestSeq = 0;
  String? _activeLoadSectorKey;

  bool get isVisible => _isVisible;
  SnowOverlayMode get mode => _mode;
  double get opacity => _opacity;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  SnowLookupTable? get currentTable => _currentTable;
  SnowPointEstimate? get inspectedPoint => _inspectedPoint;
  ({double lat, double lng})? get pendingInspectLocation =>
      _pendingInspectLocation;
  bool get isInspectingPoint => _pendingInspectLocation != null;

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

  void clearInspectedPoint() {
    if (_inspectedPoint == null && _pendingInspectLocation == null) return;
    _inspectRequestSeq++;
    _inspectedPoint = null;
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
        SnowSimulationEngine.simulate,
        SnowSimulationInput(
          sectorKey: sector.key,
          centerLat: sector.lat,
          centerLng: sector.lng,
          hours: hours,
          anchors: anchors,
        ),
      );

      _sectorTables[sector.key] = table;
      _currentTable = table;
    } catch (_) {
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
    _pendingInspectLocation = (lat: lat, lng: lng);
    notifyListeners();

    await ensureSectorLoaded(lat: lat, lng: lng);
    if (reqId != _inspectRequestSeq) return;

    final table = _currentTable;
    if (table == null) {
      _pendingInspectLocation = null;
      notifyListeners();
      return;
    }

    final terrain = await _demService.samplePoint(
      lat: lat,
      lng: lng,
      zoom: zoom,
    );
    if (reqId != _inspectRequestSeq) return;

    if (terrain == null) {
      _pendingInspectLocation = null;
      notifyListeners();
      return;
    }

    final profile = table.lookup(
      elevationM: terrain.elevationM,
      slopeDeg: terrain.slopeDeg,
      aspectDeg: terrain.aspectDeg,
    );

    _pendingInspectLocation = null;
    _inspectedPoint = SnowPointEstimate(
      lat: lat,
      lng: lng,
      elevationM: terrain.elevationM,
      slopeDeg: terrain.slopeDeg,
      aspectDeg: terrain.aspectDeg,
      profile: profile,
    );
    notifyListeners();
  }
}
