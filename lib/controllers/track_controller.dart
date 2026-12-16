import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/background_activity_service.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';
import 'package:cime/utils/geo_utils.dart';

/// Contrôleur des itinéraires, import/export GPX et enregistrement d'activité live
/// avec support pause/reprise (durée, distance, D+, D-, vitesse maximale).
final class TrackController extends ChangeNotifier {
  TrackController({
    required GpxService gpxService,
    required GpsService gpsService,
    BackgroundActivityService backgroundActivityService =
        const BackgroundActivityService(),
  })  : _gpxService = gpxService,
        _gpsService = gpsService,
        _backgroundActivityService = backgroundActivityService,
        _tracks = List<Track>.of(_starterTracks) {
    _backgroundActivityService.setTogglePauseHandler(togglePause);
  }

  final GpxService _gpxService;
  final GpsService _gpsService;
  final BackgroundActivityService _backgroundActivityService;

  String _lastNotifMetricsKey = '';

  final List<Track> _tracks;
  final List<ElevationPoint> _recordingPoints = <ElevationPoint>[];
  StreamSubscription<ElevationPoint>? _gpsSub;
  Timer? _elapsedTimer;

  GpsAccuracyMode _accuracyMode = GpsAccuracyMode.balanced;
  bool _autoPauseEnabled = true;
  bool _isRecording = false;
  bool _isPaused = false;
  DateTime? _segmentStartedAt;
  Duration _accumulatedDuration = Duration.zero;
  Duration _recordingDuration = Duration.zero;
  double _recordingDistanceMeters = 0.0;
  double _recordingGainMeters = 0.0;
  double _recordingLossMeters = 0.0;
  double _recordingMaxSpeedKmh = 0.0;

  List<Track> get tracks => List<Track>.unmodifiable(_tracks);
  bool get isRecording => _isRecording;
  bool get isPaused => _isPaused;
  GpsAccuracyMode get accuracyMode => _accuracyMode;
  bool get autoPauseEnabled => _autoPauseEnabled;
  List<ElevationPoint> get recordingPoints =>
      List<ElevationPoint>.unmodifiable(_recordingPoints);

  Duration get recordingDuration => _recordingDuration;
  double get recordingDistanceMeters => _recordingDistanceMeters;
  double get recordingGainMeters => _recordingGainMeters;
  double get recordingLossMeters => _recordingLossMeters;
  double get recordingMaxSpeedKmh => _recordingMaxSpeedKmh;

  double get totalSeasonElevationGain => _tracks.fold<double>(
        0,
        (sum, t) => sum + t.elevationGainMeters,
      );

  void setAccuracyMode(GpsAccuracyMode mode) {
    if (_accuracyMode == mode) return;
    _accuracyMode = mode;
    notifyListeners();
  }

  void setAutoPauseEnabled(bool value) {
    if (_autoPauseEnabled == value) return;
    _autoPauseEnabled = value;
    notifyListeners();
  }

  Future<Track> importGpxXml(String xmlContent) async {
    final id = 'trk_${DateTime.now().millisecondsSinceEpoch}';
    final track = await _gpxService.parseGpx(xmlContent, id: id);
    _tracks.insert(0, track);
    notifyListeners();
    return track;
  }

  String exportTrackGpx(Track track) => _gpxService.exportGpx(track);

  void removeTrack(String id) {
    _tracks.removeWhere((t) => t.id == id);
    notifyListeners();
  }

  Future<void> startRecording() async {
    if (_isRecording) return;
    await _gpsService.ensurePermission();
    await _backgroundActivityService.ensureNotificationPermission();

    _recordingPoints.clear();
    _accumulatedDuration = Duration.zero;
    _segmentStartedAt = DateTime.now();
    _recordingDuration = Duration.zero;
    _recordingDistanceMeters = 0.0;
    _recordingGainMeters = 0.0;
    _recordingLossMeters = 0.0;
    _recordingMaxSpeedKmh = 0.0;
    _lastNotifMetricsKey = '';
    _isPaused = false;
    _isRecording = true;
    notifyListeners();

    unawaited(
      _backgroundActivityService.start(
        elapsed: _recordingDuration,
        distanceMeters: _recordingDistanceMeters,
        gainMeters: _recordingGainMeters,
        lossMeters: _recordingLossMeters,
        maxSpeedKmh: _recordingMaxSpeedKmh,
        isPaused: _isPaused,
      ),
    );
    _lastNotifMetricsKey = _currentNotifMetricsKey();

    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final started = _segmentStartedAt;
      if (!_isRecording || _isPaused || started == null) return;
      _recordingDuration =
          _accumulatedDuration + DateTime.now().difference(started);
      notifyListeners();
    });

    _gpsSub = _gpsService.watchPosition(_accuracyMode).listen(
          recordPoint,
          onError: (_) {},
        );
    unawaited(_seedDeparturePoint());
  }

  /// Capture immédiatement la position de départ si le stream GPS n'a pas
  /// encore émis (utile pour résoudre la ville de départ et l'aperçu carte).
  Future<void> _seedDeparturePoint() async {
    try {
      final last = await _gpsService.getLastKnownPoint();
      if (last != null && _isRecording && _recordingPoints.isEmpty) {
        recordPoint(last);
        return;
      }
      final current = await _gpsService.getCurrentPoint();
      if (_isRecording && _recordingPoints.isEmpty) {
        recordPoint(current);
      }
    } catch (_) {
      // Le stream GPS principal prendra le relais dès qu'un fix est disponible.
    }
  }

  void togglePause() {
    if (!_isRecording) return;
    if (_isPaused) {
      _isPaused = false;
      _segmentStartedAt = DateTime.now();
    } else {
      final started = _segmentStartedAt;
      if (started != null) {
        _accumulatedDuration += DateTime.now().difference(started);
        _recordingDuration = _accumulatedDuration;
      }
      _segmentStartedAt = null;
      _isPaused = true;
    }
    notifyListeners();
    _syncBackgroundNotification(force: true);
  }

  String _currentNotifMetricsKey() {
    return '${GeoUtils.formatDistance(_recordingDistanceMeters)}|'
        '${GeoUtils.formatElevation(_recordingGainMeters)}|'
        '${_recordingLossMeters.round()}|'
        '${_recordingMaxSpeedKmh.toStringAsFixed(0)}|'
        '$_isPaused';
  }

  void _syncBackgroundNotification({bool force = false}) {
    if (!_isRecording) return;
    final key = _currentNotifMetricsKey();
    if (!force && key == _lastNotifMetricsKey) return;
    _lastNotifMetricsKey = key;
    unawaited(
      _backgroundActivityService.update(
        elapsed: _recordingDuration,
        distanceMeters: _recordingDistanceMeters,
        gainMeters: _recordingGainMeters,
        lossMeters: _recordingLossMeters,
        maxSpeedKmh: _recordingMaxSpeedKmh,
        isPaused: _isPaused,
      ),
    );
  }

  /// Ajoute un point GPS à l'activité active (ignoré si en pause).
  void recordPoint(ElevationPoint point) {
    if (!_isRecording || _isPaused) return;

    if (_recordingPoints.isNotEmpty) {
      final prev = _recordingPoints.last;
      final dist = GeoUtils.distanceMeters(
        prev.lat,
        prev.lng,
        point.lat,
        point.lng,
      );

      final prevTime = prev.timestamp;
      final currTime = point.timestamp;
      double? computedSpeedKmh;
      if (prevTime != null && currTime != null) {
        final dtSec = currTime.difference(prevTime).inMilliseconds / 1000.0;
        if (dtSec >= 0.5) {
          computedSpeedKmh = (dist / dtSec) * 3.6;
          if (_autoPauseEnabled &&
              dtSec >= 2.0 &&
              computedSpeedKmh < 0.8 &&
              dist < 3.0) {
            return;
          }
        }
      }

      _recordingDistanceMeters += dist;

      final prevEle = prev.elevationM;
      final currEle = point.elevationM;
      if (prevEle != null && currEle != null) {
        final delta = currEle - prevEle;
        if (delta > 0) {
          _recordingGainMeters += delta;
        } else {
          _recordingLossMeters += -delta;
        }
      }

      if (computedSpeedKmh != null &&
          computedSpeedKmh <= 160.0 &&
          computedSpeedKmh > _recordingMaxSpeedKmh) {
        _recordingMaxSpeedKmh = computedSpeedKmh;
      }
    }

    _recordingPoints.add(point);
    notifyListeners();
    _syncBackgroundNotification();
  }

  void addTrack(Track track) {
    _tracks.insert(0, track);
    notifyListeners();
  }

  /// Sauvegarde un point géographique dans la liste des traces.
  Track addPoint({
    required String name,
    required double lat,
    required double lng,
  }) {
    final trimmed = name.trim();
    final label = trimmed.isNotEmpty ? trimmed : 'Point';
    final pointTrack = Track(
      id: 'pt_${DateTime.now().millisecondsSinceEpoch}',
      name: label,
      massif: label,
      points: <ElevationPoint>[ElevationPoint(lat: lat, lng: lng)],
      createdAt: DateTime.now(),
      isPoint: true,
    );
    _tracks.insert(0, pointTrack);
    notifyListeners();
    return pointTrack;
  }

  /// Restaure les traces/activités d'une sauvegarde en évitant les doublons.
  int restoreTracks(List<Track> imported) {
    final existingIds = _tracks.map((t) => t.id).toSet();
    var addedCount = 0;
    for (final track in imported.reversed) {
      if (existingIds.add(track.id)) {
        _tracks.insert(0, track);
        addedCount++;
      }
    }
    if (addedCount > 0) {
      notifyListeners();
    }
    return addedCount;
  }

  Track? stopRecording({
    String name = 'Sortie ski',
    String? massif,
    bool addToList = true,
  }) {
    if (!_isRecording) return null;
    final started = _segmentStartedAt;
    if (!_isPaused && started != null) {
      _accumulatedDuration += DateTime.now().difference(started);
      _recordingDuration = _accumulatedDuration;
    }

    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _gpsSub?.cancel();
    _gpsSub = null;
    _isRecording = false;
    _isPaused = false;
    _segmentStartedAt = null;
    final totalDuration = _recordingDuration;
    _accumulatedDuration = Duration.zero;

    final points = List<ElevationPoint>.of(_recordingPoints);
    final resolvedLocation = massif ??
        (points.isNotEmpty
            ? '${points.first.lat.toStringAsFixed(2)}°N, '
                '${points.first.lng.toStringAsFixed(2)}°E'
            : 'Zone de départ');
    final track = Track(
      id: 'rec_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      points: points,
      createdAt: DateTime.now(),
      distanceMeters: _recordingDistanceMeters,
      elevationGainMeters: _recordingGainMeters,
      elevationLossMeters: _recordingLossMeters,
      massif: resolvedLocation,
      isActivity: true,
      duration: totalDuration,
      maxSpeedKmh: _recordingMaxSpeedKmh,
    );
    if (addToList) {
      _tracks.insert(0, track);
    }
    _recordingPoints.clear();
    _lastNotifMetricsKey = '';
    unawaited(_backgroundActivityService.stop());
    notifyListeners();
    return track;
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _gpsSub?.cancel();
    _backgroundActivityService.setTogglePauseHandler(null);
    unawaited(_backgroundActivityService.stop());
    super.dispose();
  }

  static final List<Track> _starterTracks = <Track>[
    Track(
      id: 'starter_crochues',
      name: 'Col des Crochues',
      massif: 'Aiguilles Rouges',
      createdAt: DateTime(2026, 2, 14),
      distanceMeters: 7400,
      elevationGainMeters: 860,
      elevationLossMeters: 860,
      isActivity: true,
      duration: const Duration(hours: 2, minutes: 48),
      maxSpeedKmh: 46,
      points: const <ElevationPoint>[
        ElevationPoint(lat: 45.9510, lng: 6.8790, elevationM: 1894),
        ElevationPoint(lat: 45.9538, lng: 6.8768, elevationM: 2010),
        ElevationPoint(lat: 45.9565, lng: 6.8815, elevationM: 2145),
        ElevationPoint(lat: 45.9592, lng: 6.8794, elevationM: 2260),
        ElevationPoint(lat: 45.9618, lng: 6.8855, elevationM: 2390),
        ElevationPoint(lat: 45.9652, lng: 6.8840, elevationM: 2540),
        ElevationPoint(lat: 45.9688, lng: 6.8902, elevationM: 2704),
      ],
    ),
    Track(
      id: 'starter_berard',
      name: 'Vallon de Bérard',
      massif: 'Chamonix',
      createdAt: DateTime(2026, 2, 8),
      distanceMeters: 11200,
      elevationGainMeters: 1180,
      elevationLossMeters: 1180,
      isActivity: true,
      duration: const Duration(hours: 3, minutes: 35),
      maxSpeedKmh: 52,
      points: const <ElevationPoint>[
        ElevationPoint(lat: 46.0124, lng: 6.9125, elevationM: 1380),
        ElevationPoint(lat: 46.0080, lng: 6.9060, elevationM: 1520),
        ElevationPoint(lat: 46.0045, lng: 6.9095, elevationM: 1690),
        ElevationPoint(lat: 45.9990, lng: 6.9020, elevationM: 1850),
        ElevationPoint(lat: 45.9960, lng: 6.8935, elevationM: 2040),
        ElevationPoint(lat: 45.9905, lng: 6.8840, elevationM: 2310),
        ElevationPoint(lat: 45.9840, lng: 6.8750, elevationM: 2560),
      ],
    ),
    Track(
      id: 'starter_passon',
      name: 'Col du Passon',
      massif: 'Argentière',
      createdAt: DateTime(2026, 1, 29),
      distanceMeters: 13600,
      elevationGainMeters: 1420,
      elevationLossMeters: 1750,
      points: const <ElevationPoint>[
        ElevationPoint(lat: 45.9810, lng: 6.9290, elevationM: 1972),
        ElevationPoint(lat: 45.9785, lng: 6.9390, elevationM: 2150),
        ElevationPoint(lat: 45.9740, lng: 6.9480, elevationM: 2340),
        ElevationPoint(lat: 45.9720, lng: 6.9610, elevationM: 2510),
        ElevationPoint(lat: 45.9770, lng: 6.9720, elevationM: 2780),
        ElevationPoint(lat: 45.9835, lng: 6.9820, elevationM: 3028),
      ],
    ),
  ];
}
