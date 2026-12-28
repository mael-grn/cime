// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

/// Secteur géographique de la grille hors-ligne (tuile Web Mercator au zoom [zoom]).
final class GridSector {
  const GridSector({
    required this.x,
    required this.y,
    this.zoom = defaultZoom,
  });

  /// Zoom de découpage de la grille (~3,5 km × 3,5 km dans les Alpes).
  static const int defaultZoom = 13;

  final int x;
  final int y;
  final int zoom;

  String get id => 'sector_${zoom}_${x}_$y';

  GridSector get north => GridSector(x: x, y: y - 1, zoom: zoom);
  GridSector get south => GridSector(x: x, y: y + 1, zoom: zoom);
  GridSector get west => GridSector(x: x - 1, y: y, zoom: zoom);
  GridSector get east => GridSector(x: x + 1, y: y, zoom: zoom);

  static GridSector fromLatLng(LatLng point, {int zoom = defaultZoom}) {
    final n = math.pow(2.0, zoom).toDouble();
    final x = ((point.longitude + 180.0) / 360.0 * n).floor();
    final latRad = point.latitude * math.pi / 180.0;
    final y = ((1.0 -
                math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
            2.0 *
            n)
        .floor();
    return GridSector(x: x, y: y, zoom: zoom);
  }

  /// Retourne `(minLat, maxLat, minLng, maxLng)` du secteur.
  ({double minLat, double maxLat, double minLng, double maxLng}) get bounds {
    final n = math.pow(2.0, zoom).toDouble();
    final minLng = x / n * 360.0 - 180.0;
    final maxLng = (x + 1) / n * 360.0 - 180.0;
    final maxLat = _tileYToLat(y, n);
    final minLat = _tileYToLat(y + 1, n);
    return (minLat: minLat, maxLat: maxLat, minLng: minLng, maxLng: maxLng);
  }

  LatLng get northWest {
    final b = bounds;
    return LatLng(b.maxLat, b.minLng);
  }

  LatLng get southEast {
    final b = bounds;
    return LatLng(b.minLat, b.maxLng);
  }

  static double _tileYToLat(int tileY, double n) {
    final rad = math.atan(_sinh(math.pi * (1.0 - 2.0 * tileY / n)));
    return rad * 180.0 / math.pi;
  }

  static double _sinh(double v) => (math.exp(v) - math.exp(-v)) * 0.5;

  @override
  bool operator ==(Object other) {
    return other is GridSector &&
        other.x == x &&
        other.y == y &&
        other.zoom == zoom;
  }

  @override
  int get hashCode => Object.hash(x, y, zoom);
}
