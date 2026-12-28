// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/services/ski_resort_service.dart';

/// Calcul pur de proximité par rapport aux pistes balisées de ski alpin
/// (vertes, bleues, rouges, noires — hors itinéraires freeride non sécurisés).
abstract final class SkiPisteProximity {
  /// Rayon par défaut autour d'une piste balisée (mètres) dans lequel
  /// l'alerte avalanche est inhibée (couvre la largeur damée + marge GPS).
  static const double defaultExclusionMeters = 50.0;

  static const double _metersPerLatDeg = 111195.0;

  /// Retourne `true` si `(lat, lng)` se trouve à moins de [maxDistanceMeters]
  /// d'une piste balisée sécurisée (ou à l'intérieur d'un polygone damé `isArea`).
  /// Les itinéraires `SkiPisteDifficulty.freeride` ne sont volontairement pas exclus.
  static bool isNearMarkedPiste({
    required SkiResortIndex index,
    required double lat,
    required double lng,
    double maxDistanceMeters = defaultExclusionMeters,
  }) {
    if (index.isEmpty || maxDistanceMeters <= 0.0) return false;

    final cosLat = math.cos(lat * math.pi / 180.0).clamp(0.1, 1.0);
    final metersPerLonDeg = _metersPerLatDeg * cosLat;
    final padLat = (maxDistanceMeters + 80.0) / _metersPerLatDeg;
    final padLon = (maxDistanceMeters + 80.0) / metersPerLonDeg;

    final candidates = index.queryBounds(
      south: lat - padLat,
      west: lng - padLon,
      north: lat + padLat,
      east: lng + padLon,
    );
    if (candidates.pistes.isEmpty) return false;

    final maxDistSq = maxDistanceMeters * maxDistanceMeters;

    for (final piste in candidates.pistes) {
      if (!_isMarkedAlpinePiste(piste.difficulty)) continue;
      final pts = piste.points;
      if (pts.length < 2) continue;

      if (piste.isArea && _isOriginInsidePolygon(pts, lat, lng, metersPerLonDeg)) {
        return true;
      }

      if (_minDistSqToPolyline(pts, lat, lng, metersPerLonDeg) <= maxDistSq) {
        return true;
      }
    }

    return false;
  }

  static bool _isMarkedAlpinePiste(SkiPisteDifficulty difficulty) {
    return difficulty == SkiPisteDifficulty.novice ||
        difficulty == SkiPisteDifficulty.easy ||
        difficulty == SkiPisteDifficulty.intermediate ||
        difficulty == SkiPisteDifficulty.advanced;
  }

  static double _minDistSqToPolyline(
    List<LatLng> pts,
    double originLat,
    double originLng,
    double metersPerLonDeg,
  ) {
    var bestSq = double.infinity;
    var ax = (pts.first.longitude - originLng) * metersPerLonDeg;
    var ay = (pts.first.latitude - originLat) * _metersPerLatDeg;
    for (var i = 1; i < pts.length; i++) {
      final bx = (pts[i].longitude - originLng) * metersPerLonDeg;
      final by = (pts[i].latitude - originLat) * _metersPerLatDeg;
      final dSq = _distSqOriginToSegment(ax, ay, bx, by);
      if (dSq < bestSq) bestSq = dSq;
      ax = bx;
      ay = by;
    }
    return bestSq;
  }

  static double _distSqOriginToSegment(
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final abx = bx - ax;
    final aby = by - ay;
    final lenSq = abx * abx + aby * aby;
    if (lenSq <= 1e-6) return ax * ax + ay * ay;
    final t = (-(ax * abx + ay * aby) / lenSq).clamp(0.0, 1.0);
    final px = ax + abx * t;
    final py = ay + aby * t;
    return px * px + py * py;
  }

  static bool _isOriginInsidePolygon(
    List<LatLng> polygon,
    double originLat,
    double originLng,
    double metersPerLonDeg,
  ) {
    if (polygon.length < 3) return false;
    var inside = false;
    var px = (polygon.last.longitude - originLng) * metersPerLonDeg;
    var py = (polygon.last.latitude - originLat) * _metersPerLatDeg;
    for (final pt in polygon) {
      final cx = (pt.longitude - originLng) * metersPerLonDeg;
      final cy = (pt.latitude - originLat) * _metersPerLatDeg;
      final intersects = ((cy > 0.0) != (py > 0.0)) &&
          (0.0 < (px - cx) * (-cy) / (py - cy) + cx);
      if (intersects) inside = !inside;
      px = cx;
      py = cy;
    }
    return inside;
  }
}
