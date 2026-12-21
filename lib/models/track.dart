import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/waypoint.dart';

/// Trace GPX, activité ski de randonnée ou point sauvegardé immuable.
final class Track {
  const Track({
    required this.id,
    required this.name,
    required this.points,
    required this.createdAt,
    this.waypoints = const <Waypoint>[],
    this.distanceMeters = 0.0,
    this.elevationGainMeters = 0.0,
    this.elevationLossMeters = 0.0,
    this.massif = 'Alpes',
    this.isActivity = false,
    this.isPoint = false,
    this.duration,
    this.maxSpeedKmh,
    this.folderName,
  });

  final String id;
  final String name;
  final List<ElevationPoint> points;
  final List<Waypoint> waypoints;
  final DateTime createdAt;
  final double distanceMeters;
  final double elevationGainMeters;
  final double elevationLossMeters;
  final String massif;
  final bool isActivity;
  final bool isPoint;
  final Duration? duration;
  final double? maxSpeedKmh;
  final String? folderName;

  Track copyWith({
    String? name,
    List<ElevationPoint>? points,
    List<Waypoint>? waypoints,
    double? distanceMeters,
    double? elevationGainMeters,
    double? elevationLossMeters,
    String? massif,
    bool? isActivity,
    bool? isPoint,
    Duration? duration,
    double? maxSpeedKmh,
    String? folderName,
    bool clearFolder = false,
  }) {
    return Track(
      id: id,
      name: name ?? this.name,
      points: points ?? this.points,
      waypoints: waypoints ?? this.waypoints,
      createdAt: createdAt,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      elevationGainMeters: elevationGainMeters ?? this.elevationGainMeters,
      elevationLossMeters: elevationLossMeters ?? this.elevationLossMeters,
      massif: massif ?? this.massif,
      isActivity: isActivity ?? this.isActivity,
      isPoint: isPoint ?? this.isPoint,
      duration: duration ?? this.duration,
      maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
      folderName: clearFolder ? null : (folderName ?? this.folderName),
    );
  }
}
