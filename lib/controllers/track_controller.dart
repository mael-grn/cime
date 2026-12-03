import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';
import 'package:cime/utils/geo_utils.dart';

/// Contrôleur des itinéraires ski de rando, import/export GPX et enregistrement live.
final class TrackController extends ChangeNotifier {
  TrackController({
    required GpxService gpxService,
    required GpsService gpsService,
  })  : _gpxService = gpxService,
        _gpsService = gpsService,
        _tracks = List<Track>.of(_starterTracks);

  final GpxService _gpxService;
  final GpsService _gpsService;

  final List<Track> _tracks;
  final List<ElevationPoint> _recordingPoints = <ElevationPoint>[];
  StreamSubscription<ElevationPoint>? _gpsSub;

  GpsAccuracyMode _accuracyMode = GpsAccuracyMode.balanced;
  bool _isRecording = false;
  String _searchQuery = '';

  List<Track> get tracks {
    if (_searchQuery.isEmpty) {
      return List<Track>.unmodifiable(_tracks);
    }
    final q = _searchQuery.toLowerCase();
    return _tracks
        .where(
          (t) =>
              t.name.toLowerCase().contains(q) ||
              t.massif.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  bool get isRecording => _isRecording;
  GpsAccuracyMode get accuracyMode => _accuracyMode;
  List<ElevationPoint> get recordingPoints =>
      List<ElevationPoint>.unmodifiable(_recordingPoints);

  double get totalSeasonElevationGain => _tracks.fold<double>(
        0,
        (sum, t) => sum + t.elevationGainMeters,
      );

  void setSearchQuery(String query) {
    _searchQuery = query.trim();
    notifyListeners();
  }

  void setAccuracyMode(GpsAccuracyMode mode) {
    if (_accuracyMode == mode) return;
    _accuracyMode = mode;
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
    _recordingPoints.clear();
    _isRecording = true;
    notifyListeners();

    _gpsSub = _gpsService.watchPosition(_accuracyMode).listen((point) {
      _recordingPoints.add(point);
      notifyListeners();
    });
  }

  Track? stopRecording({String name = 'Sortie ski'}) {
    if (!_isRecording) return null;
    _gpsSub?.cancel();
    _gpsSub = null;
    _isRecording = false;

    if (_recordingPoints.isEmpty) {
      notifyListeners();
      return null;
    }

    final points = List<ElevationPoint>.of(_recordingPoints);
    final stats = GeoUtils.computeStats(points);
    final track = Track(
      id: 'rec_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      points: points,
      createdAt: DateTime.now(),
      distanceMeters: stats.distanceMeters,
      elevationGainMeters: stats.elevationGainMeters,
      elevationLossMeters: stats.elevationLossMeters,
      massif: 'Enregistrement',
    );
    _tracks.insert(0, track);
    _recordingPoints.clear();
    notifyListeners();
    return track;
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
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
      points: const <ElevationPoint>[
        ElevationPoint(lat: 45.9510, lng: 6.8790, elevationM: 1894),
        ElevationPoint(lat: 45.9612, lng: 6.8855, elevationM: 2340),
        ElevationPoint(lat: 45.9688, lng: 6.8902, elevationM: 2704),
      ],
    ),
    Track(
      id: 'starter_berard',
      name: 'Vallon de Bérard',
      massif: 'Mont-Blanc',
      createdAt: DateTime(2026, 2, 8),
      distanceMeters: 11200,
      elevationGainMeters: 1180,
      elevationLossMeters: 1180,
      points: const <ElevationPoint>[
        ElevationPoint(lat: 46.0124, lng: 6.9125, elevationM: 1380),
        ElevationPoint(lat: 45.9960, lng: 6.8980, elevationM: 1924),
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
        ElevationPoint(lat: 45.9720, lng: 6.9610, elevationM: 2510),
        ElevationPoint(lat: 45.9835, lng: 6.9820, elevationM: 3028),
      ],
    ),
  ];
}
