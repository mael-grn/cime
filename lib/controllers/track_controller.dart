import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/models/avalanche_alert_event.dart';
import 'package:cime/models/carnet_folder.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/avalanche_zone_monitor.dart';
import 'package:cime/services/background_activity_service.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';
import 'package:cime/services/track_store.dart';
import 'package:cime/services/track_thumbnail_service.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';

/// Contrôleur des itinéraires, import/export GPX et enregistrement d'activité live
/// avec support pause/reprise (durée, distance, D+, D-, vitesse maximale)
/// et persistance SQLite (`cime_user.db` via [TrackStore]).
final class TrackController extends ChangeNotifier {
  TrackController({
    required GpxService gpxService,
    required GpsService gpsService,
    BackgroundActivityService backgroundActivityService =
        const BackgroundActivityService(),
    AvalancheZoneMonitor? avalancheMonitor,
    TrackStore? trackStore,
    Future<void> Function(Iterable<String> trackIds)? onTracksDeleted,
  })  : _gpxService = gpxService,
        _gpsService = gpsService,
        _backgroundActivityService = backgroundActivityService,
        _avalancheMonitor = avalancheMonitor,
        _trackStore = trackStore ?? TrackStore(),
        _onTracksDeleted = onTracksDeleted,
        _tracks = List<Track>.of(_starterTracks) {
    _backgroundActivityService.setTogglePauseHandler(togglePause);
    _avalancheMonitor?.setOnAlertStoppedHandler(_handleNativeAlertStopped);
  }

  void _handleNativeAlertStopped() {
    if (_activeAvalancheAlert == null) return;
    _activeAvalancheAlert = null;
    notifyListeners();
  }

  final GpxService _gpxService;
  final GpsService _gpsService;
  final BackgroundActivityService _backgroundActivityService;
  final AvalancheZoneMonitor? _avalancheMonitor;
  final TrackStore _trackStore;
  final Future<void> Function(Iterable<String> trackIds)? _onTracksDeleted;

  String _lastNotifMetricsKey = '';

  static const int maxPinnedItems = 4;

  final List<Track> _tracks;
  final List<CarnetFolder> _folders = <CarnetFolder>[];
  final List<String> _pinnedIds = <String>[];
  String? _currentFolderId;
  final List<ElevationPoint> _recordingPoints = <ElevationPoint>[];
  StreamSubscription<ElevationPoint>? _gpsSub;
  Timer? _elapsedTimer;
  Timer? _speedHapticTimer;

  GpsAccuracyMode _accuracyMode = GpsAccuracyMode.balanced;
  bool _autoPauseEnabled = true;
  bool _avalancheAlertsEnabled = true;
  AvalancheAlertEvent? _activeAvalancheAlert;
  bool _isEvaluatingAvalanche = false;
  bool _speedHapticsEnabled = true;
  bool _gForceHapticsEnabled = false;
  double _gForceMaxG = 2.5;
  int _speedHapticLowKmh = 15;
  int _speedHapticMidKmh = 35;
  int _speedHapticHighKmh = 55;
  bool _isRecording = false;
  bool _isPaused = false;
  DateTime? _segmentStartedAt;
  Duration _accumulatedDuration = Duration.zero;
  Duration _recordingDuration = Duration.zero;
  double _recordingDistanceMeters = 0.0;
  double _recordingGainMeters = 0.0;
  double _recordingLossMeters = 0.0;
  double _recordingMaxSpeedKmh = 0.0;
  double _currentSpeedKmh = 0.0;

  List<Track> get tracks => List<Track>.unmodifiable(_tracks);
  List<CarnetFolder> get folders => List<CarnetFolder>.unmodifiable(_folders);
  List<String> get pinnedIds => List<String>.unmodifiable(_pinnedIds);
  String? get currentFolderId => _currentFolderId;

  bool isPinned(String id) => _pinnedIds.contains(id);

  /// Charge traces, dossiers et épingles depuis `cime_user.db`.
  Future<void> loadPersisted() async {
    final loaded = await _trackStore.loadAll();
    if (loaded.tracks.isNotEmpty || loaded.folders.isNotEmpty) {
      _tracks
        ..clear()
        ..addAll(loaded.tracks);
      _folders
        ..clear()
        ..addAll(loaded.folders);
    }
    _pinnedIds
      ..clear()
      ..addAll(loaded.pinnedIds.take(maxPinnedItems));
    _pruneOrphanPinnedIds();
    notifyListeners();
  }

  /// Efface toutes les traces, dossiers, épingles et miniatures de la Bibliothèque.
  Future<void> clearAllUserLibrary() async {
    final allIds = _tracks.map((t) => t.id).toList(growable: false);
    _tracks.clear();
    _folders.clear();
    _pinnedIds.clear();
    _currentFolderId = null;
    notifyListeners();
    await _trackStore.clearAll();
    await TrackThumbnailService.instance.clearAll();
    if (allIds.isNotEmpty) {
      await _onTracksDeleted?.call(allIds);
    }
  }

  void _pruneOrphanPinnedIds() {
    final validRootIds = <String>{
      for (final f in _folders) f.id,
      for (final t in _tracks)
        if (t.folderName == null) t.id,
    };
    final before = _pinnedIds.length;
    _pinnedIds.removeWhere((id) => !validRootIds.contains(id));
    if (_pinnedIds.length != before) {
      unawaited(_trackStore.savePinnedIds(_pinnedIds));
    }
  }

  /// Épingle ou désépingle un élément (max 4). Retourne `false` si déjà plein.
  bool togglePin(String id) {
    _pruneOrphanPinnedIds();
    if (_pinnedIds.contains(id)) {
      _pinnedIds.remove(id);
      unawaited(_trackStore.savePinnedIds(_pinnedIds));
      notifyListeners();
      return true;
    }
    if (_pinnedIds.length >= maxPinnedItems) {
      return false;
    }
    _pinnedIds.add(id);
    unawaited(_trackStore.savePinnedIds(_pinnedIds));
    notifyListeners();
    return true;
  }

  void unpin(String id) {
    if (!_pinnedIds.remove(id)) return;
    unawaited(_trackStore.savePinnedIds(_pinnedIds));
    notifyListeners();
  }

  void openFolder(String folderId) {
    if (_currentFolderId == folderId) return;
    _currentFolderId = folderId;
    notifyListeners();
  }

  bool popFolder() {
    if (_currentFolderId == null) return false;
    _currentFolderId = null;
    notifyListeners();
    return true;
  }
  bool get isRecording => _isRecording;
  bool get isPaused => _isPaused;
  GpsAccuracyMode get accuracyMode => _accuracyMode;
  bool get autoPauseEnabled => _autoPauseEnabled;
  bool get avalancheAlertsEnabled => _avalancheAlertsEnabled;
  AvalancheAlertEvent? get activeAvalancheAlert => _activeAvalancheAlert;
  bool get speedHapticsEnabled => _speedHapticsEnabled;
  double get currentSpeedKmh => _currentSpeedKmh;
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

  void setAvalancheAlertsEnabled(bool value) {
    if (_avalancheAlertsEnabled == value) return;
    _avalancheAlertsEnabled = value;
    if (!value) {
      _activeAvalancheAlert = null;
      _avalancheMonitor?.reset(stopAudio: true);
    }
    notifyListeners();
  }

  void dismissAvalancheAlert() {
    if (_activeAvalancheAlert == null) return;
    _activeAvalancheAlert = null;
    final monitor = _avalancheMonitor;
    if (monitor != null) {
      unawaited(monitor.stopAlert());
    }
    notifyListeners();
  }

  /// Déclenche une alerte avalanche simulée (risque 4/5) depuis Réglages > Tests
  /// afin de vérifier le son moderne, la longue vibration, la notification push et la popup.
  Future<void> triggerTestAvalancheAlert() async {
    await _backgroundActivityService.ensureNotificationPermission();
    final event = AvalancheAlertEvent(
      riskLevel: 3,
      slopeDeg: 38.0,
      aspectDeg: 45.0,
      elevationM: 2450.0,
      massifName: 'Test',
      beraRisk: 3,
      triggeredAt: DateTime.now(),
    );
    _activeAvalancheAlert = event;
    final monitor = _avalancheMonitor;
    if (monitor != null) {
      unawaited(monitor.triggerManualAlert(event));
    }
    notifyListeners();
  }

  void setSpeedHapticsEnabled(bool value) {
    if (_speedHapticsEnabled == value) return;
    _speedHapticsEnabled = value;
    if (value) _gForceHapticsEnabled = false;
    _syncSpeedHaptics();
    notifyListeners();
  }

  void setGForceHapticsEnabled(bool value) {
    if (_gForceHapticsEnabled == value) return;
    _gForceHapticsEnabled = value;
    if (value) _speedHapticsEnabled = false;
    _syncSpeedHaptics();
    notifyListeners();
  }

  void setGForceMaxG(double value) {
    _gForceMaxG = value.clamp(1.5, 4.0);
    if (_isRecording && !_isPaused && _gForceHapticsEnabled) {
      CimeHaptics.startGForceHaptics(maxG: _gForceMaxG);
    }
  }

  void setSpeedHapticThresholds({
    required int low,
    required int mid,
    required int high,
  }) {
    _speedHapticLowKmh = low;
    _speedHapticMidKmh = mid;
    _speedHapticHighKmh = high;
  }

  void _syncSpeedHaptics() {
    _speedHapticTimer?.cancel();
    _speedHapticTimer = null;
    if (_isRecording && !_isPaused && _gForceHapticsEnabled) {
      CimeHaptics.startGForceHaptics(maxG: _gForceMaxG);
    } else {
      CimeHaptics.stopGForceHaptics();
      if (_isRecording && !_isPaused && _speedHapticsEnabled) {
        _scheduleNextSpeedPulse();
      }
    }
  }

  void _scheduleNextSpeedPulse() {
    _speedHapticTimer?.cancel();
    if (!_isRecording || _isPaused || !_speedHapticsEnabled) return;

    final low = _speedHapticLowKmh.toDouble();
    final high = _speedHapticHighKmh.toDouble();
    final speed = _currentSpeedKmh;
    final int delayMs;
    if (speed < low) {
      delayMs = 1500;
    } else if (speed < high) {
      final span = (high - low).clamp(1.0, 100.0);
      final t = ((speed - low) / span).clamp(0.0, 1.0);
      delayMs = (950 - t * 350).round();
    } else {
      final t = ((speed - high) / 35.0).clamp(0.0, 1.0);
      delayMs = (850 - t * 200).round().clamp(650, 850);
    }

    _speedHapticTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!_isRecording || _isPaused || !_speedHapticsEnabled) return;
      final liveSpeed = _currentSpeedKmh;
      if (liveSpeed >= high) {
        CimeHaptics.speedPulse(2);
      } else if (liveSpeed >= low) {
        CimeHaptics.speedPulse(1);
      }
      _scheduleNextSpeedPulse();
    });
  }

  Future<Track> importGpxXml(String xmlContent) async {
    final id = 'trk_${DateTime.now().millisecondsSinceEpoch}';
    final parsed = await _gpxService.parseGpx(xmlContent, id: id);
    final track = currentFolderId != null
        ? parsed.copyWith(folderName: currentFolderId)
        : parsed;
    _tracks.insert(0, track);
    unawaited(_trackStore.upsertTrack(track));
    notifyListeners();
    return track;
  }

  String exportTrackGpx(Track track) => _gpxService.exportGpx(track);

  void removeTrack(String id) {
    _tracks.removeWhere((t) => t.id == id);
    _pinnedIds.remove(id);
    unawaited(_trackStore.deleteTracks(<String>[id]));
    unawaited(TrackThumbnailService.instance.delete(id));
    final cb = _onTracksDeleted;
    if (cb != null) unawaited(cb(<String>[id]));
    notifyListeners();
  }

  void renameTrack(String id, String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return;
    final idx = _tracks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final updated = _tracks[idx].copyWith(name: name, massif: name);
    _tracks[idx] = updated;
    unawaited(_trackStore.upsertTrack(updated));
    notifyListeners();
  }

  void removeTracks(Iterable<String> ids) {
    final idSet = ids.toSet();
    if (idSet.isEmpty) return;
    _tracks.removeWhere((t) => idSet.contains(t.id));
    _pinnedIds.removeWhere(idSet.contains);
    unawaited(_trackStore.deleteTracks(idSet));
    for (final id in idSet) {
      unawaited(TrackThumbnailService.instance.delete(id));
    }
    final cb = _onTracksDeleted;
    if (cb != null) unawaited(cb(idSet));
    notifyListeners();
  }

  void removeFolders(Iterable<String> folderIds) {
    final toRemove = folderIds.toSet();
    if (toRemove.isEmpty) return;
    final removedTrackIds = <String>[
      for (final t in _tracks)
        if (t.folderName != null && toRemove.contains(t.folderName)) t.id,
    ];
    _folders.removeWhere((f) => toRemove.contains(f.id));
    _pinnedIds.removeWhere(toRemove.contains);
    if (_currentFolderId != null && toRemove.contains(_currentFolderId)) {
      _currentFolderId = null;
    }
    _tracks.removeWhere(
      (t) => t.folderName != null && toRemove.contains(t.folderName),
    );
    unawaited(_trackStore.deleteFolders(toRemove));
    if (removedTrackIds.isNotEmpty) {
      unawaited(_trackStore.deleteTracks(removedTrackIds));
      for (final id in removedTrackIds) {
        unawaited(TrackThumbnailService.instance.delete(id));
      }
      final cb = _onTracksDeleted;
      if (cb != null) unawaited(cb(removedTrackIds));
    }
    notifyListeners();
  }

  CarnetFolder? createFolder(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return null;
    final folder = CarnetFolder(
      id: 'fld_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
    );
    _folders.add(folder);
    unawaited(_trackStore.upsertFolder(folder));
    notifyListeners();
    return folder;
  }

  /// Déplace des éléments (traces, activités, points) vers [targetFolderId] (`null` = racine).
  /// Les dossiers ne peuvent jamais être imbriqués dans d'autres dossiers.
  void moveTracksToFolder({
    required Iterable<String> trackIds,
    required String? targetFolderId,
  }) {
    final trackSet = trackIds.toSet();
    if (trackSet.isEmpty) return;

    final updated = <Track>[];
    for (var i = 0; i < _tracks.length; i++) {
      if (trackSet.contains(_tracks[i].id)) {
        final next = targetFolderId == null
            ? _tracks[i].copyWith(clearFolder: true)
            : _tracks[i].copyWith(folderName: targetFolderId);
        _tracks[i] = next;
        updated.add(next);
      }
    }
    if (updated.isNotEmpty) {
      unawaited(_trackStore.upsertTracks(updated));
    }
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
    _activeAvalancheAlert = null;
    _avalancheMonitor?.reset();
    _isPaused = false;
    _isRecording = true;
    _syncSpeedHaptics();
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
      _activeAvalancheAlert = null;
      _avalancheMonitor?.reset(stopAudio: true);
    }
    notifyListeners();
    _syncSpeedHaptics();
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

      if (computedSpeedKmh != null && computedSpeedKmh <= 160.0) {
        _currentSpeedKmh = computedSpeedKmh;
        if (computedSpeedKmh > _recordingMaxSpeedKmh) {
          _recordingMaxSpeedKmh = computedSpeedKmh;
        }
      }
    }

    _recordingPoints.add(point);
    if (_speedHapticTimer == null && _speedHapticsEnabled) {
      _syncSpeedHaptics();
    }
    if (_avalancheAlertsEnabled &&
        _avalancheMonitor != null &&
        !_isEvaluatingAvalanche) {
      unawaited(_evaluateAvalancheRisk(point));
    }
    notifyListeners();
    _syncBackgroundNotification();
  }

  Future<void> _evaluateAvalancheRisk(ElevationPoint point) async {
    final monitor = _avalancheMonitor;
    if (monitor == null) return;
    _isEvaluatingAvalanche = true;
    try {
      final event = await monitor.evaluate(point);
      if (event != null &&
          _isRecording &&
          !_isPaused &&
          _avalancheAlertsEnabled) {
        _activeAvalancheAlert = event;
        notifyListeners();
      }
    } finally {
      _isEvaluatingAvalanche = false;
    }
  }

  void addTrack(Track track) {
    final resolved = (track.folderName == null && currentFolderId != null)
        ? track.copyWith(folderName: currentFolderId)
        : track;
    _tracks.insert(0, resolved);
    unawaited(_trackStore.upsertTrack(resolved));
    notifyListeners();
  }

  /// Sauvegarde un point géographique dans la liste des traces.
  Track addPoint({
    required String name,
    required double lat,
    required double lng,
    String? massif,
    String? placeType,
  }) {
    final trimmed = name.trim();
    final label = trimmed.isNotEmpty ? trimmed : 'Point';
    final trimmedMassif = massif?.trim();
    final trimmedType = placeType?.trim();
    final pointTrack = Track(
      id: 'pt_${DateTime.now().millisecondsSinceEpoch}',
      name: label,
      massif: (trimmedMassif != null && trimmedMassif.isNotEmpty)
          ? trimmedMassif
          : label,
      points: <ElevationPoint>[ElevationPoint(lat: lat, lng: lng)],
      createdAt: DateTime.now(),
      isPoint: true,
      placeType: (trimmedType != null && trimmedType.isNotEmpty)
          ? trimmedType
          : null,
      folderName: currentFolderId,
    );
    _tracks.insert(0, pointTrack);
    unawaited(_trackStore.upsertTrack(pointTrack));
    notifyListeners();
    return pointTrack;
  }

  /// Restaure les traces/activités d'une sauvegarde en évitant les doublons.
  int restoreTracks(List<Track> imported) {
    final existingIds = _tracks.map((t) => t.id).toSet();
    final added = <Track>[];
    for (final track in imported.reversed) {
      if (existingIds.add(track.id)) {
        _tracks.insert(0, track);
        added.add(track);
      }
    }
    if (added.isNotEmpty) {
      unawaited(_trackStore.upsertTracks(added));
      notifyListeners();
    }
    return added.length;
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
    _speedHapticTimer?.cancel();
    _speedHapticTimer = null;
    CimeHaptics.stopGForceHaptics();
    _currentSpeedKmh = 0.0;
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
      unawaited(_trackStore.upsertTrack(track));
    }
    _recordingPoints.clear();
    _lastNotifMetricsKey = '';
    _activeAvalancheAlert = null;
    _avalancheMonitor?.reset(stopAudio: true);
    unawaited(_backgroundActivityService.stop());
    notifyListeners();
    return track;
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _speedHapticTimer?.cancel();
    CimeHaptics.stopGForceHaptics();
    _gpsSub?.cancel();
    _avalancheMonitor?.setOnAlertStoppedHandler(null);
    _avalancheMonitor?.reset(stopAudio: true);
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
