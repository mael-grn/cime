// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/freeride_avalanche_assessment.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/utils/avalanche_risk_utils.dart';

/// Échantillon terrain MNT pour un point d'une piste freeride.
typedef TerrainSample = ({
  double elevationM,
  double slopeDeg,
  double aspectDeg,
});

/// Fonctions pures d'échantillonnage et d'évaluation du risque avalanche
/// pour une piste freeride à partir du MNT et du BERA.
abstract final class FreerideRiskUtils {
  static const List<String> _cardinals = <String>[
    'N',
    'NE',
    'E',
    'SE',
    'S',
    'SO',
    'O',
    'NO',
  ];

  static const double _degToRad = math.pi / 180.0;
  static const double _radToDeg = 180.0 / math.pi;

  /// Convertit un azimut d'exposition en degrés `[0, 360[` en secteur cardinal français.
  static String aspectToCardinal(double aspectDeg) {
    final norm = ((aspectDeg % 360.0) + 360.0) % 360.0;
    final idx = ((norm + 22.5) ~/ 45) % 8;
    return _cardinals[idx];
  }

  /// Sélectionne jusqu'à [maxSamples] points régulièrement répartis le long d'une piste
  /// (départ, arrivée et points intermédiaires ; inclut le centroïde si polygone `isArea`).
  static List<LatLng> samplePistePoints(
    SkiPiste piste, {
    int maxSamples = 14,
  }) {
    final pts = piste.points;
    if (pts.isEmpty) return const <LatLng>[];
    if (pts.length == 1) return <LatLng>[pts.first];

    final target = maxSamples.clamp(2, 64);
    final sampled = <LatLng>[];

    if (piste.isArea) {
      var sumLat = 0.0;
      var sumLng = 0.0;
      for (final p in pts) {
        sumLat += p.latitude;
        sumLng += p.longitude;
      }
      sampled.add(LatLng(sumLat / pts.length, sumLng / pts.length));
      final boundaryTarget = target - 1;
      for (var i = 0; i < boundaryTarget; i++) {
        final idx = (i * pts.length / boundaryTarget).floor().clamp(0, pts.length - 1);
        sampled.add(pts[idx]);
      }
      return sampled;
    }

    // Calcul des distances cumulées le long de la polyligne pour répartir uniformément.
    final cumulative = List<double>.filled(pts.length, 0.0);
    for (var i = 1; i < pts.length; i++) {
      final dLat = (pts[i].latitude - pts[i - 1].latitude) * 111195.0;
      final dLon = (pts[i].longitude - pts[i - 1].longitude) * 78626.0;
      cumulative[i] = cumulative[i - 1] + math.sqrt(dLat * dLat + dLon * dLon);
    }
    final totalDist = cumulative.last;
    if (totalDist <= 1.0) {
      return <LatLng>[pts.first, pts.last];
    }

    var seg = 0;
    for (var k = 0; k < target; k++) {
      final d = totalDist * (k / (target - 1));
      while (seg < pts.length - 2 && cumulative[seg + 1] < d) {
        seg++;
      }
      final segStart = cumulative[seg];
      final segLen = cumulative[seg + 1] - segStart;
      final t = segLen > 0.0 ? ((d - segStart) / segLen).clamp(0.0, 1.0) : 0.0;
      final a = pts[seg];
      final b = pts[seg + 1];
      sampled.add(
        LatLng(
          a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t,
        ),
      );
    }
    return sampled;
  }

  /// Évalue le risque d'avalanche global d'une piste freeride à partir des échantillons MNT
  /// et du bulletin BERA officiel.
  static FreerideAvalancheAssessment? evaluate({
    required List<TerrainSample> samples,
    required BeraBulletin? bera,
  }) {
    if (samples.isEmpty) return null;

    var minElev = double.infinity;
    var maxElev = double.negativeInfinity;
    var maxSlope = 0.0;
    var sumSlope = 0.0;
    var sumSin = 0.0;
    var sumCos = 0.0;
    final aspectCounts = <String, int>{};

    final hasBera = bera != null && bera.riskMax > 0;
    final dangerousMask = hasBera
        ? AvalancheRiskUtils.dangerousAspectMask(bera.dangerousAspects)
        : 0;
    var maxLevel = hasBera ? 0 : -1;
    var exposedCount = 0;
    var beraRiskMin = hasBera ? 5 : 0;
    var beraRiskMax = 0;

    for (final s in samples) {
      if (s.elevationM < minElev) minElev = s.elevationM;
      if (s.elevationM > maxElev) maxElev = s.elevationM;
      if (s.slopeDeg > maxSlope) maxSlope = s.slopeDeg;
      sumSlope += s.slopeDeg;

      final weight = math.max(1.0, s.slopeDeg);
      final rad = s.aspectDeg * _degToRad;
      sumSin += math.sin(rad) * weight;
      sumCos += math.cos(rad) * weight;

      final cardinal = aspectToCardinal(s.aspectDeg);
      aspectCounts[cardinal] = (aspectCounts[cardinal] ?? 0) + 1;

      if (hasBera) {
        final elevRisk = bera.riskForElevation(s.elevationM);
        if (elevRisk < beraRiskMin) beraRiskMin = elevRisk;
        if (elevRisk > beraRiskMax) beraRiskMax = elevRisk;

        final level = AvalancheRiskUtils.riskLevel(
          beraRisk: elevRisk,
          slopeDeg: s.slopeDeg,
          aspectDeg: s.aspectDeg,
          dangerousMask: dangerousMask,
        );
        if (level > maxLevel) maxLevel = level;
        if (level >= 1) exposedCount++;
      }
    }

    final meanAspectDeg =
        (math.atan2(sumSin, sumCos) * _radToDeg + 360.0) % 360.0;
    final dominantAspect = aspectToCardinal(meanAspectDeg);

    final sortedAspects = aspectCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final aspects = sortedAspects.map((e) => e.key).toList(growable: false);

    final dangerousSet = hasBera ? bera.dangerousAspects.toSet() : const <String>{};
    final matchingDangerous = aspects
        .where(dangerousSet.contains)
        .toList(growable: false);

    return FreerideAvalancheAssessment(
      bera: bera,
      maxRiskLevel: maxLevel,
      exposedRatio: hasBera ? exposedCount / samples.length : 0.0,
      maxSlopeDeg: maxSlope,
      avgSlopeDeg: sumSlope / samples.length,
      minElevationM: minElev,
      maxElevationM: maxElev,
      dominantAspect: dominantAspect,
      aspects: aspects,
      matchingDangerousAspects: matchingDangerous,
      beraRiskMin: beraRiskMin,
      beraRiskMax: beraRiskMax,
      sampleCount: samples.length,
    );
  }
}
