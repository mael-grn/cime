// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:latlong2/latlong.dart';
import 'package:cime/models/elevation_point.dart';

/// Point d'échantillonnage sur un tracé ou une piste (Bas / Milieu / Sommet)
/// pour l'analyse neige multi-altitudes dans `SnowAnalysisPage`.
final class SnowRouteSample {
  const SnowRouteSample({
    required this.label,
    required this.lat,
    required this.lng,
  });

  final String label;
  final double lat;
  final double lng;

  /// Extrait 3 points représentatifs (Bas, Milieu, Sommet) depuis un tracé GPX
  /// ou une activité.
  static List<SnowRouteSample> fromElevationPoints(List<ElevationPoint> pts) {
    if (pts.isEmpty) return const <SnowRouteSample>[];
    if (pts.length == 1) {
      return <SnowRouteSample>[
        SnowRouteSample(label: 'Point', lat: pts.first.lat, lng: pts.first.lng),
      ];
    }
    var low = pts.first;
    var high = pts.first;
    for (final p in pts) {
      final ele = p.elevationM;
      if (ele != null) {
        if (low.elevationM == null || ele < (low.elevationM ?? ele)) low = p;
        if (high.elevationM == null || ele > (high.elevationM ?? ele)) high = p;
      }
    }
    final mid = pts[pts.length ~/ 2];
    return <SnowRouteSample>[
      SnowRouteSample(label: 'Bas', lat: low.lat, lng: low.lng),
      SnowRouteSample(label: 'Milieu', lat: mid.lat, lng: mid.lng),
      SnowRouteSample(label: 'Sommet', lat: high.lat, lng: high.lng),
    ];
  }

  /// Extrait 3 points (extrémités + milieu) depuis une géométrie de piste.
  /// Le tri définitif Bas / Milieu / Sommet est effectué via l'altitude MNT.
  static List<SnowRouteSample> fromLatLngs(List<LatLng> pts) {
    if (pts.isEmpty) return const <SnowRouteSample>[];
    if (pts.length == 1) {
      return <SnowRouteSample>[
        SnowRouteSample(
          label: 'Point',
          lat: pts.first.latitude,
          lng: pts.first.longitude,
        ),
      ];
    }
    final first = pts.first;
    final mid = pts[pts.length ~/ 2];
    final last = pts.last;
    return <SnowRouteSample>[
      SnowRouteSample(
        label: 'Bas',
        lat: first.latitude,
        lng: first.longitude,
      ),
      SnowRouteSample(
        label: 'Milieu',
        lat: mid.latitude,
        lng: mid.longitude,
      ),
      SnowRouteSample(
        label: 'Sommet',
        lat: last.latitude,
        lng: last.longitude,
      ),
    ];
  }
}
