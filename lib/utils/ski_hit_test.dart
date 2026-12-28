// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'dart:ui' show Offset;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:cime/models/ski_feature.dart';
import 'package:cime/services/ski_resort_service.dart';

/// Résultat d'un clic sur la couche Stations & pistes.
sealed class SkiHitResult {
  const SkiHitResult();
}

final class SkiPisteHit extends SkiHitResult {
  const SkiPisteHit(this.piste);

  final SkiPiste piste;
}

final class SkiLiftHit extends SkiHitResult {
  const SkiLiftHit(this.lift);

  final SkiLift lift;
}

/// Détecte la remontée ou piste la plus proche d'un tap écran (en pixels).
/// Les remontées (traits fins au-dessus) sont prioritaires à ≤ 16 px.
SkiHitResult? hitTestSkiFeature({
  required SkiResortIndex index,
  required MapCamera camera,
  required LatLng tapLatLng,
}) {
  if (index.isEmpty || camera.zoom < 10.5) return null;

  const queryPadDeg = 0.0025; // ~280 m autour du tap
  final candidates = index.queryBounds(
    south: tapLatLng.latitude - queryPadDeg,
    west: tapLatLng.longitude - queryPadDeg,
    north: tapLatLng.latitude + queryPadDeg,
    east: tapLatLng.longitude + queryPadDeg,
  );
  if (candidates.pistes.isEmpty && candidates.lifts.isEmpty) return null;

  final tapPx = camera.latLngToScreenOffset(tapLatLng);
  final latRad = tapLatLng.latitude * math.pi / 180.0;
  final metersPerPx =
      156543.03392 * math.cos(latRad) / math.pow(2.0, camera.zoom);

  // 1. Test des remontées mécaniques (prioritaires si très proches)
  SkiLift? bestLift;
  var bestLiftDist = 18.0;
  for (final lift in candidates.lifts) {
    final d = _distanceToPolylinePx(tapPx, lift.points, camera);
    if (d < bestLiftDist) {
      bestLiftDist = d;
      bestLift = lift;
    }
  }
  if (bestLift != null && bestLiftDist <= 16.0) {
    return SkiLiftHit(bestLift);
  }

  // 2. Test des pistes (priorité aux polygones de surface damée si le tap est dedans,
  //    pour éviter qu'une ligne centrale superposée n'écrase la pleine largeur damée).
  SkiPiste? bestAreaPiste;
  var bestAreaPerim = double.infinity;
  SkiPiste? bestLinePiste;
  var bestLineDist = double.infinity;
  for (final piste in candidates.pistes) {
    if (piste.isArea) {
      if (_pointInPolygonPx(tapPx, piste.points, camera)) {
        final perim = piste.lengthMeters > 0
            ? piste.lengthMeters
            : SkiPiste.computeLengthMeters(piste.points);
        if (perim < bestAreaPerim) {
          bestAreaPerim = perim;
          bestAreaPiste = piste;
        }
      }
      continue;
    }
    final threshold = math.max(18.0, piste.halfWidthPx(metersPerPx) + 6.0);
    final d = _distanceToPolylinePx(tapPx, piste.points, camera);
    if (d <= threshold && d < bestLineDist) {
      bestLineDist = d;
      bestLinePiste = piste;
    }
  }

  if (bestAreaPiste != null) return SkiPisteHit(bestAreaPiste);
  if (bestLinePiste != null) return SkiPisteHit(bestLinePiste);
  if (bestLift != null) return SkiLiftHit(bestLift);
  return null;
}

double _distanceToPolylinePx(
  Offset tap,
  List<LatLng> points,
  MapCamera camera,
) {
  if (points.length < 2) return double.infinity;
  var minDist = double.infinity;
  var prev = camera.latLngToScreenOffset(points.first);
  for (var i = 1; i < points.length; i++) {
    final cur = camera.latLngToScreenOffset(points[i]);
    final d = _distanceToSegment(tap, prev, cur);
    if (d < minDist) minDist = d;
    prev = cur;
  }
  return minDist;
}

double _distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lenSq <= 0.0001) return (p - a).distance;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq)
      .clamp(0.0, 1.0);
  final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (p - proj).distance;
}

bool _pointInPolygonPx(Offset p, List<LatLng> polygon, MapCamera camera) {
  if (polygon.length < 3) return false;
  var inside = false;
  var prev = camera.latLngToScreenOffset(polygon.last);
  for (final ll in polygon) {
    final cur = camera.latLngToScreenOffset(ll);
    final intersects = ((cur.dy > p.dy) != (prev.dy > p.dy)) &&
        (p.dx <
            (prev.dx - cur.dx) * (p.dy - cur.dy) / (prev.dy - cur.dy) + cur.dx);
    if (intersects) inside = !inside;
    prev = cur;
  }
  return inside;
}
