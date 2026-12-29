// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:cime/core/config/french_ski_resorts.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/models/snow_route_sample.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/ski_resort_service.dart';

/// Utilitaires purs pour identifier une station de ski et extraire ses
/// 3 points représentatifs d'altitude (Bas, Milieu, Sommet) à partir des pistes.
abstract final class SkiResortUtils {
  /// Rayon par défaut (km) autour du cœur de station pour recenser ses pistes.
  static const double defaultStationRadiusKm = 7.0;

  static const double _metersPerLatDeg = 111195.0;

  /// Indique si [track] correspond à un point sauvegardé de station de ski
  /// (soit par son `placeType`, soit par correspondance avec `FrenchSkiResorts`).
  static bool isSkiResortTrack(Track track) {
    if (!track.isPoint || track.points.isEmpty) return false;
    final placeType = track.placeType?.trim().toLowerCase();
    if (placeType != null && placeType.contains('station')) {
      return true;
    }
    final pt = track.points.first;
    final normTitle =
        (track.massif.isNotEmpty ? track.massif : track.name).toLowerCase();
    for (final resort in FrenchSkiResorts.all) {
      if (resort.name.toLowerCase() == normTitle) return true;
      if ((pt.lat - resort.lat).abs() < 0.015 &&
          (pt.lng - resort.lng).abs() < 0.015) {
        return true;
      }
    }
    return false;
  }

  /// Extrait 3 points représentatifs (Bas, Milieu, Sommet) pour une station :
  /// - **Bas** : le cœur de la station (`stationLat`, `stationLng`),
  /// - **Sommet** : le point le plus haut parmi toutes les pistes de la station,
  /// - **Milieu** : le point de piste le plus proche de l'altitude intermédiaire
  ///   entre le bas et le sommet.
  ///
  /// Retourne une liste vide si aucune piste exploitable n'est trouvée autour
  /// de la station (repli sur l'analyse mono-point).
  static List<SnowRouteSample> extractStationSnowSamples({
    required SkiResortIndex index,
    required double stationLat,
    required double stationLng,
    double? stationElevM,
    double radiusKm = defaultStationRadiusKm,
  }) {
    if (index.isEmpty || radiusKm <= 0.0) return const <SnowRouteSample>[];

    final cosLat = math.cos(stationLat * math.pi / 180.0).clamp(0.1, 1.0);
    const kmPerLatDeg = _metersPerLatDeg / 1000.0;
    final kmPerLonDeg = kmPerLatDeg * cosLat;
    final padLat = radiusKm / kmPerLatDeg;
    final padLon = radiusKm / kmPerLonDeg;

    final data = index.queryBounds(
      south: stationLat - padLat,
      west: stationLng - padLon,
      north: stationLat + padLat,
      east: stationLng + padLon,
    );
    if (data.pistes.isEmpty) return const <SnowRouteSample>[];

    final maxDistSq = radiusKm * radiusKm;
    final candidates = <({double lat, double lng, double elevM, double distSq})>[];

    void addCandidate(double lat, double lng, double? elevM) {
      if (elevM == null) return;
      final dLat = (lat - stationLat) * kmPerLatDeg;
      final dLon = (lng - stationLng) * kmPerLonDeg;
      final dSq = dLat * dLat + dLon * dLon;
      if (dSq <= maxDistSq) {
        candidates.add((lat: lat, lng: lng, elevM: elevM, distSq: dSq));
      }
    }

    for (final piste in data.pistes) {
      if (piste.difficulty == SkiPisteDifficulty.unknown) continue;
      final pts = piste.points;
      if (pts.isEmpty) continue;
      addCandidate(pts.first.latitude, pts.first.longitude, piste.startElevM);
      if (pts.length >= 2) {
        addCandidate(pts.last.latitude, pts.last.longitude, piste.endElevM);
      }
    }

    if (candidates.isEmpty) return const <SnowRouteSample>[];

    // Sommet : point le plus haut parmi toutes les pistes de la station.
    var top = candidates.first;
    var nearestToBase = candidates.first;
    for (final c in candidates) {
      if (c.elevM > top.elevM) top = c;
      if (c.distSq < nearestToBase.distSq) nearestToBase = c;
    }

    final baseElevM = stationElevM ?? nearestToBase.elevM;
    final targetMidElevM = (baseElevM + top.elevM) * 0.5;
    final midGeoLat = (stationLat + top.lat) * 0.5;
    final midGeoLng = (stationLng + top.lng) * 0.5;

    // Milieu : point de piste le plus proche de l'altitude médiane,
    // départagé par la proximité au point géométrique entre bas et sommet.
    var mid = candidates.first;
    var bestScore = double.infinity;
    for (final c in candidates) {
      final dLat = (c.lat - midGeoLat) * kmPerLatDeg;
      final dLon = (c.lng - midGeoLng) * kmPerLonDeg;
      final geoDistKm = math.sqrt(dLat * dLat + dLon * dLon);
      final score = (c.elevM - targetMidElevM).abs() + geoDistKm * 2.0;
      if (score < bestScore) {
        bestScore = score;
        mid = c;
      }
    }

    return <SnowRouteSample>[
      SnowRouteSample(label: 'Bas', lat: stationLat, lng: stationLng),
      SnowRouteSample(label: 'Milieu', lat: mid.lat, lng: mid.lng),
      SnowRouteSample(label: 'Sommet', lat: top.lat, lng: top.lng),
    ];
  }
}
