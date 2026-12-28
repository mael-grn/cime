// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

/// Difficulté officielle d'une piste de ski alpin (tags OSM `piste:difficulty`).
enum SkiPisteDifficulty {
  novice('Verte', Color(0xFF2E9E5B)),
  easy('Bleue', Color(0xFF2478B8)),
  intermediate('Rouge', Color(0xFFD63E47)),
  advanced('Noire', Color(0xFF1F242D)),
  freeride('Freeride', Color(0xFFE0A800)),
  unknown('Piste', Color(0xFF6B7280));

  const SkiPisteDifficulty(this.label, this.color);

  final String label;
  final Color color;

  static SkiPisteDifficulty fromOsm(String? raw) => switch (raw) {
        'novice' => SkiPisteDifficulty.novice,
        'easy' => SkiPisteDifficulty.easy,
        'intermediate' => SkiPisteDifficulty.intermediate,
        'advanced' || 'expert' => SkiPisteDifficulty.advanced,
        'freeride' => SkiPisteDifficulty.freeride,
        _ => SkiPisteDifficulty.unknown,
      };
}

/// Type de remontée mécanique (tags OSM `aerialway`).
enum SkiLiftType {
  cableCar('Téléphérique'),
  gondola('Télécabine'),
  chairLift('Télésiège'),
  dragLift('Téléski'),
  other('Remontée');

  const SkiLiftType(this.label);

  final String label;

  static SkiLiftType fromOsm(String? raw) => switch (raw) {
        'cable_car' => SkiLiftType.cableCar,
        'gondola' || 'mixed_lift' => SkiLiftType.gondola,
        'chair_lift' => SkiLiftType.chairLift,
        'drag_lift' || 't-bar' || 'j-bar' || 'platter' => SkiLiftType.dragLift,
        _ => SkiLiftType.other,
      };
}

/// Échantillon topographique pré-calculé (altitude, pente °, exposition °).
typedef SkiTerrainSample = ({
  double elevationM,
  double slopeDeg,
  double aspectDeg,
});

final class SkiPiste {
  const SkiPiste({
    required this.id,
    required this.name,
    required this.difficulty,
    required this.points,
    this.ref = '',
    this.isArea = false,
    this.lengthMeters = 0.0,
    this.startElevM,
    this.endElevM,
    this.freerideSamples = const <SkiTerrainSample>[],
  });

  /// Largeur standard uniforme (en mètres) pour toutes les pistes sans polygone
  /// de surface damée (`isArea`).
  static const double standardWidthMeters = 32.0;

  double get baseWidthMeters => standardWidthMeters;

  /// Indique si la piste (ou le polygone de surface) dépasse le seuil minimal.
  bool meetsMinLength(double minMeters) => lengthMeters >= minMeters;

  /// Demi-largeur uniforme en pixels pour le niveau de zoom courant.
  double halfWidthPx(double metersPerPx) =>
      (baseWidthMeters / metersPerPx).clamp(1.8, 54.0) * 0.5;

  /// Calcule la longueur géographique approximative (mètres) d'une polyligne.
  static double computeLengthMeters(List<LatLng> pts) {
    var total = 0.0;
    for (var i = 1; i < pts.length; i++) {
      final dLat = (pts[i].latitude - pts[i - 1].latitude) * 111195.0;
      final dLon = (pts[i].longitude - pts[i - 1].longitude) * 78626.0;
      total += math.sqrt(dLat * dLat + dLon * dLon);
    }
    return total;
  }

  /// Calcule la surface approximative (m²) d'un polygone fermé (formule de Shoelace).
  static double computeAreaSquareMeters(List<LatLng> pts) {
    if (pts.length < 3) return 0.0;
    final refLat = pts.first.latitude;
    final refLng = pts.first.longitude;
    final cosLat = math.cos(refLat * math.pi / 180.0);
    var sum = 0.0;
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % pts.length];
      final ax = (a.longitude - refLng) * 111195.0 * cosLat;
      final ay = (a.latitude - refLat) * 111195.0;
      final bx = (b.longitude - refLng) * 111195.0 * cosLat;
      final by = (b.latitude - refLat) * 111195.0;
      sum += ax * by - bx * ay;
    }
    return sum.abs() * 0.5;
  }

  final int id;
  final String name;
  final SkiPisteDifficulty difficulty;
  final List<LatLng> points;
  final String ref;

  /// `true` si la géométrie OSM est un polygone fermé de surface damée (`area=yes`).
  final bool isArea;

  /// Longueur cumulée (ou périmètre pour un polygone) en mètres.
  final double lengthMeters;

  /// Altitudes pré-calculées (m) au départ et à l'arrivée de la piste.
  final double? startElevM;
  final double? endElevM;

  /// Échantillons MNT pré-calculés le long d'une piste freeride (100 % local).
  final List<SkiTerrainSample> freerideSamples;
}

final class SkiLift {
  const SkiLift({
    required this.id,
    required this.name,
    required this.type,
    required this.points,
    this.startElevM,
    this.endElevM,
  });

  final int id;
  final String name;
  final SkiLiftType type;
  final List<LatLng> points;
  final double? startElevM;
  final double? endElevM;

  LatLng get midpoint => points[points.length ~/ 2];
}

final class SkiResortData {
  const SkiResortData({
    required this.pistes,
    required this.lifts,
    this.errorMessage,
  });

  static const SkiResortData empty = SkiResortData(
    pistes: <SkiPiste>[],
    lifts: <SkiLift>[],
  );

  final List<SkiPiste> pistes;
  final List<SkiLift> lifts;
  final String? errorMessage;
}
