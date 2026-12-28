// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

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
    this.placeType,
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
  final String? placeType;
  final Duration? duration;
  final double? maxSpeedKmh;
  final String? folderName;

  /// Libellé lisible du type d'élément (Station, Sommet, Refuge, Ville, Point, Activité, Tracé…).
  String get typeLabel {
    final custom = placeType?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    if (isPoint || points.length <= 1) return 'Point';
    return isActivity ? 'Activité' : 'Tracé';
  }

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
    String? placeType,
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
      placeType: placeType ?? this.placeType,
      duration: duration ?? this.duration,
      maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
      folderName: clearFolder ? null : (folderName ?? this.folderName),
    );
  }
}
