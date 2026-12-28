// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_profile.dart';

/// Table de pentes virtuelles pré-calculée pour un secteur météo (lookup O(1)
/// avec interpolation trilinéaire altitude × exposition × pente).
final class SnowLookupTable {
  const SnowLookupTable({
    required this.sectorKey,
    required this.centerLat,
    required this.centerLng,
    required this.computedAtUtc,
    required this.seasonStartUtc,
    required this.weatherHoursCount,
    required this.profiles,
    this.bareSnowThresholdCm = 5.0,
    this.enableSlopeHolding = true,
    this.slopeHoldingStartDeg = 35.0,
    this.slopeHoldingZeroDeg = 65.0,
  });

  static const int minAltitudeM = 800;
  static const int altitudeStepM = 200;
  static const int altitudeCount = 17; // 800 m -> 4000 m

  static const int aspectCount = 8; // N, NE, E, SE, S, SO, O, NO (pas 45°)
  static const List<double> slopeClassesDeg = <double>[0.0, 20.0, 35.0, 50.0];
  static const int slopeCount = 4;
  static const int totalProfiles = altitudeCount * aspectCount * slopeCount;

  final String sectorKey;
  final double centerLat;
  final double centerLng;
  final DateTime computedAtUtc;
  final DateTime seasonStartUtc;
  final int weatherHoursCount;
  final List<SnowProfile> profiles;
  final double bareSnowThresholdCm;
  final bool enableSlopeHolding;
  final double slopeHoldingStartDeg;
  final double slopeHoldingZeroDeg;

  static int indexOf(int altIdx, int aspIdx, int slpIdx) {
    return (altIdx * aspectCount + aspIdx) * slopeCount + slpIdx;
  }

  /// Interpole trilinéairement hauteur, SWE et scalaires de surface, puis choisit
  /// la qualité dominante non-bare si l'enneigement dépasse [bareSnowThresholdCm].
  SnowProfile lookup({
    required double elevationM,
    required double slopeDeg,
    required double aspectDeg,
  }) {
    if (profiles.length != totalProfiles) return SnowProfile.bare;
    if (elevationM < 300.0) return SnowProfile.bare;

    // 1. Indice d'altitude continu.
    final altPos = ((elevationM - minAltitudeM) / altitudeStepM)
        .clamp(0.0, (altitudeCount - 1).toDouble());
    final altLow = altPos.floor();
    final altHigh = (altLow + 1).clamp(0, altitudeCount - 1);
    final altT = altPos - altLow;

    // 2. Indice d'exposition circulaire (0..7).
    final normAspect = ((aspectDeg % 360.0) + 360.0) % 360.0;
    final aspPos = normAspect / 45.0;
    final aspLow = aspPos.floor() % aspectCount;
    final aspHigh = (aspLow + 1) % aspectCount;
    final aspT = aspPos - aspPos.floor();

    // 3. Indice de pente continu sur [0°, 20°, 35°, 50°].
    var slpLow = 0;
    var slpHigh = 0;
    var slpT = 0.0;
    final clampedSlope = slopeDeg.clamp(0.0, slopeClassesDeg.last);
    for (var i = 0; i < slopeCount - 1; i++) {
      final a = slopeClassesDeg[i];
      final b = slopeClassesDeg[i + 1];
      if (clampedSlope <= b || i == slopeCount - 2) {
        slpLow = i;
        slpHigh = i + 1;
        slpT = ((clampedSlope - a) / (b - a)).clamp(0.0, 1.0);
        break;
      }
    }

    // 4. Interpolation trilinéaire des 8 sommets + vote pondéré par classe de qualité.
    var depthCm = 0.0;
    var sweMm = 0.0;
    var surfTempC = 0.0;
    var liqMm = 0.0;
    var recentCm = 0.0;
    var snowWeightSum = 0.0;
    final qualityWeights = List<double>.filled(SnowQuality.values.length, 0.0);

    for (var ia = 0; ia <= 1; ia++) {
      final aIdx = ia == 0 ? altLow : altHigh;
      final wa = ia == 0 ? (1.0 - altT) : altT;
      for (var io = 0; io <= 1; io++) {
        final oIdx = io == 0 ? aspLow : aspHigh;
        final wo = io == 0 ? (1.0 - aspT) : aspT;
        for (var islp = 0; islp <= 1; islp++) {
          final sIdx = islp == 0 ? slpLow : slpHigh;
          final ws = islp == 0 ? (1.0 - slpT) : slpT;
          final w = wa * wo * ws;
          if (w <= 0.0) continue;

          final p = profiles[indexOf(aIdx, oIdx, sIdx)];
          depthCm += p.depthCm * w;
          sweMm += p.sweMm * w;
          if (p.quality != SnowQuality.bare) {
            surfTempC += p.surfaceTempC * w;
            liqMm += p.liquidWaterMm * w;
            recentCm += p.recentSnowCm * w;
            snowWeightSum += w;
            qualityWeights[p.quality.index] += w;
          }
        }
      }
    }

    var bestQuality = SnowQuality.bare;
    var bestQualityWeight = 0.0;
    for (var i = 0; i < qualityWeights.length; i++) {
      if (qualityWeights[i] > bestQualityWeight) {
        bestQualityWeight = qualityWeights[i];
        bestQuality = SnowQuality.values[i];
      }
    }

    // 5. Facteurs post-interpolation continus (ratio exact holding(s)/holding(50°)).
    var scale = 1.0;
    if (elevationM < minAltitudeM) {
      scale *= ((elevationM - 400.0) / (minAltitudeM - 400.0)).clamp(0.0, 1.0);
    }
    if (enableSlopeHolding && slopeDeg > slopeClassesDeg.last) {
      final hRef = _holdingAt(slopeClassesDeg.last);
      final hCur = _holdingAt(slopeDeg);
      scale *= hRef > 1e-4 ? (hCur / hRef).clamp(0.0, 1.0) : 0.0;
    }
    depthCm *= scale;
    sweMm *= scale;

    if (depthCm < bareSnowThresholdCm || snowWeightSum <= 0.0) {
      return SnowProfile.bare;
    }

    return SnowProfile(
      depthCm: depthCm,
      sweMm: sweMm,
      quality: bestQuality,
      surfaceTempC: surfTempC / snowWeightSum,
      liquidWaterMm: liqMm / snowWeightSum,
      recentSnowCm: math.min(depthCm, recentCm / snowWeightSum),
    );
  }

  double _holdingAt(double slopeDeg) {
    if (!enableSlopeHolding || slopeDeg <= slopeHoldingStartDeg) return 1.0;
    final zeroDeg = math.max(slopeHoldingStartDeg + 5.0, slopeHoldingZeroDeg);
    if (slopeDeg >= zeroDeg) return 0.0;
    final u = (slopeDeg - slopeHoldingStartDeg) / (zeroDeg - slopeHoldingStartDeg);
    final c = math.cos(u * math.pi * 0.5);
    return (c * c).clamp(0.0, 1.0);
  }

  static const List<(double cm, int r, int g, int b)> _depthStops =
      <(double, int, int, int)>[
    (5.0, 224, 242, 254),
    (30.0, 125, 211, 252),
    (70.0, 14, 165, 233),
    (120.0, 37, 99, 235),
    (180.0, 67, 56, 202),
    (250.0, 124, 58, 237),
  ];

  /// Convertit une hauteur de neige pure (cm) en couleur RGBA lisse et continue.
  static (int r, int g, int b, int a) depthToRgba(
    double depthCm, {
    double minDepthCm = 5.0,
  }) {
    if (depthCm < minDepthCm) return (0, 0, 0, 0);
    if (depthCm >= _depthStops.last.$1) {
      final last = _depthStops.last;
      return (last.$2, last.$3, last.$4, 245);
    }

    for (var i = 0; i < _depthStops.length - 1; i++) {
      final a = _depthStops[i];
      final b = _depthStops[i + 1];
      if (depthCm <= b.$1) {
        final t = ((depthCm - a.$1) / (b.$1 - a.$1)).clamp(0.0, 1.0);
        final r = (a.$2 + (b.$2 - a.$2) * t).round();
        final g = (a.$3 + (b.$3 - a.$3) * t).round();
        final bl = (a.$4 + (b.$4 - a.$4) * t).round();
        return (r, g, bl, 245);
      }
    }

    final first = _depthStops.first;
    return (first.$2, first.$3, first.$4, 245);
  }
}
