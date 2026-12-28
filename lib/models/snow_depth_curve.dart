// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/snow_algorithm.dart';

/// Profil vertical brut de hauteur de neige `hauteur(altitude)` construit
/// directement à partir des ancres externes (balises Nivôse Météo-France +
/// Open-Meteo `snow_depth`), sans simulation saisonnière complète.
final class SnowDepthCurve {
  const SnowDepthCurve({
    required this.sectorKey,
    required this.computedAtUtc,
    required this.anchors,
    this.bareSnowThresholdCm = 5.0,
    this.enableSlopeHolding = true,
    this.slopeHoldingStartDeg = 35.0,
    this.slopeHoldingZeroDeg = 65.0,
    this.isOfflinePack = false,
  });

  factory SnowDepthCurve.fromAnchors({
    required String sectorKey,
    required DateTime computedAtUtc,
    required List<SnowAnchorPoint> rawAnchors,
    double bareSnowThresholdCm = 5.0,
    bool enableSlopeHolding = true,
    double slopeHoldingStartDeg = 35.0,
    double slopeHoldingZeroDeg = 65.0,
    bool isOfflinePack = false,
  }) {
    final smoothed = rawAnchors.isEmpty
        ? const <SnowAnchorPoint>[]
        : SnowAlgorithm.pavaMonotonicSmooth(rawAnchors);
    return SnowDepthCurve(
      sectorKey: sectorKey,
      computedAtUtc: computedAtUtc,
      anchors: List<SnowAnchorPoint>.unmodifiable(smoothed),
      bareSnowThresholdCm: bareSnowThresholdCm,
      enableSlopeHolding: enableSlopeHolding,
      slopeHoldingStartDeg: slopeHoldingStartDeg,
      slopeHoldingZeroDeg: slopeHoldingZeroDeg,
      isOfflinePack: isOfflinePack,
    );
  }

  final String sectorKey;
  final DateTime computedAtUtc;
  final List<SnowAnchorPoint> anchors;
  final double bareSnowThresholdCm;
  final bool enableSlopeHolding;
  final double slopeHoldingStartDeg;
  final double slopeHoldingZeroDeg;
  final bool isOfflinePack;

  /// Interpole la hauteur de neige brute (cm) à partir de l'altitude et de la
  /// pente MNT (avec coupure progressive en paroi raide).
  double lookupDepthCm({
    required double elevationM,
    required double slopeDeg,
  }) {
    if (anchors.isEmpty || elevationM < 300.0) return 0.0;

    final rawDepth = _interpolateAltitudeCm(elevationM);
    if (rawDepth <= 0.0) return 0.0;

    final holding = _holdingAt(slopeDeg);
    final depthCm = rawDepth * holding;
    return depthCm < bareSnowThresholdCm ? 0.0 : depthCm;
  }

  /// Construit un profil minimal (hauteur pure) pour la bulle d'inspection rapide.
  SnowProfile lookupProfile({
    required double elevationM,
    required double slopeDeg,
  }) {
    final depthCm = lookupDepthCm(elevationM: elevationM, slopeDeg: slopeDeg);
    if (depthCm < bareSnowThresholdCm) return SnowProfile.bare;
    return SnowProfile(
      depthCm: depthCm,
      sweMm: depthCm * 3.0,
      quality: SnowQuality.settled,
      surfaceTempC: 0.0,
      liquidWaterMm: 0.0,
      recentSnowCm: 0.0,
    );
  }

  double _interpolateAltitudeCm(double elevationM) {
    final first = anchors.first;
    final last = anchors.last;

    if (elevationM <= first.elevationM) {
      if (first.depthCm <= 1.0) return 0.0;
      final drop = (first.elevationM - elevationM) * 0.14;
      return math.max(0.0, first.depthCm - drop);
    }

    if (elevationM >= last.elevationM) {
      final extraM = math.min(elevationM - last.elevationM, 1200.0);
      // Gradient altitudinal réaliste (7,5 cm / 100 m, borné par le gradient observé
      // entre les ancres enneigées) pour éviter de sous-estimer les sommets.
      final slopeCmPerM = _upperSlopeCmPerM();
      return last.depthCm + extraM * slopeCmPerM;
    }

    for (var i = 0; i < anchors.length - 1; i++) {
      final a = anchors[i];
      final b = anchors[i + 1];
      if (elevationM >= a.elevationM && elevationM <= b.elevationM) {
        final span = b.elevationM - a.elevationM;
        if (span < 1.0) return (a.depthCm + b.depthCm) * 0.5;
        final t = (elevationM - a.elevationM) / span;
        return a.depthCm + (b.depthCm - a.depthCm) * t;
      }
    }
    return 0.0;
  }

  /// Estime le gradient d'enneigement en altitude (cm/m) à partir des ancres enneigées,
  /// borné dans une plage alpine réaliste (`6,5 .. 10,5 cm / 100 m`).
  double _upperSlopeCmPerM() {
    if (anchors.length >= 2) {
      final top = anchors.last;
      for (var i = anchors.length - 2; i >= 0; i--) {
        final low = anchors[i];
        final dz = top.elevationM - low.elevationM;
        if (dz >= 250.0 && top.depthCm > low.depthCm) {
          return ((top.depthCm - low.depthCm) / dz).clamp(0.065, 0.105);
        }
      }
    }
    return 0.075;
  }

  double _holdingAt(double slopeDeg) {
    if (!enableSlopeHolding || slopeDeg <= slopeHoldingStartDeg) return 1.0;
    final zeroDeg = math.max(slopeHoldingStartDeg + 5.0, slopeHoldingZeroDeg);
    if (slopeDeg >= zeroDeg) return 0.0;
    final u = (slopeDeg - slopeHoldingStartDeg) /
        (zeroDeg - slopeHoldingStartDeg);
    final c = math.cos(u * math.pi * 0.5);
    return (c * c).clamp(0.0, 1.0);
  }

  static (int r, int g, int b, int a) depthToRgba(
    double depthCm, {
    double minDepthCm = 5.0,
  }) =>
      SnowLookupTable.depthToRgba(depthCm, minDepthCm: minDepthCm);
}
