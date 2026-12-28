// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'dart:typed_data';

/// Profil d'horizon topographique 360° (36 azimuts par pas de 10°) autour d'un point.
/// Permet de calculer les ombres portées réelles du relief environnant, le SVF
/// et l'indice de position topographique (TPI) modulant l'exposition au vent (crête vs combe).
final class HorizonProfile {
  const HorizonProfile({
    required this.horizonAnglesRad,
    required this.skyViewFactor,
    this.tpiM = 0.0,
    this.windExposureFactor = 1.0,
  });

  static const int binCount = 36; // pas de 10° (0° = N, 90° = E, 180° = S, 270° = O)

  /// Horizon plat (aucun masque topographique environnant).
  static const HorizonProfile flat = HorizonProfile(
    horizonAnglesRad: <double>[
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ],
    skyViewFactor: 1.0,
    tpiM: 0.0,
    windExposureFactor: 1.0,
  );

  final List<double> horizonAnglesRad;
  final double skyViewFactor;

  /// Topographic Position Index (m) : >0 sur crête/épaule, <0 en combe/vallon.
  final double tpiM;

  /// Facteur multiplicatif de vent local dérivé du relief (0.50 combe abritée .. 1.50 crête).
  final double windExposureFactor;

  /// Retourne `true` si le soleil est masqué par le relief environnant (ombre portée).
  bool isShaded(double solarAzimuthRad, double solarElevationRad) {
    if (horizonAnglesRad.length != binCount) return false;
    final azDeg = ((solarAzimuthRad * 180.0 / math.pi) % 360.0 + 360.0) % 360.0;
    final pos = azDeg / (360.0 / binCount);
    final i0 = pos.floor() % binCount;
    final i1 = (i0 + 1) % binCount;
    final t = pos - pos.floor();
    final hAngle =
        horizonAnglesRad[i0] + (horizonAnglesRad[i1] - horizonAnglesRad[i0]) * t;
    return solarElevationRad < hAngle;
  }

  /// Angle moyen d'horizon en degrés (indicateur d'encaissement de la combe/vallée).
  double get meanHorizonDeg {
    if (horizonAnglesRad.isEmpty) return 0.0;
    var sum = 0.0;
    for (final a in horizonAnglesRad) {
      sum += a;
    }
    return (sum / horizonAnglesRad.length) * 180.0 / math.pi;
  }
}

/// Calculateur pur CPU du profil d'horizon 360° par ray-marching sur une grille MNT.
abstract final class DemHorizonUtils {
  static const double _earthRadiusM = 6371000.0;

  /// Calcule le profil d'horizon 360° à partir d'une grille d'altitudes carrée [grid]
  /// de taille [gridSize]×[gridSize] (ex. 256×256 ou mosaïque 3×3) et de résolution [cellSizeM].
  static HorizonProfile computeFromGrid({
    required Float32List grid,
    required int gridSize,
    required int originPx,
    required int originPy,
    required double cellSizeM,
    int maxSteps = 120,
  }) {
    if (originPx < 0 ||
        originPx >= gridSize ||
        originPy < 0 ||
        originPy >= gridSize) {
      return HorizonProfile.flat;
    }
    final z0 = grid[originPy * gridSize + originPx];
    if (!z0.isFinite || z0 < -500.0 || z0 > 9000.0) {
      return HorizonProfile.flat;
    }

    final angles = List<double>.filled(HorizonProfile.binCount, 0.0);
    var svfSum = 0.0;
    final tpiStep = (150.0 / math.max(cellSizeM, 5.0)).round().clamp(3, 18);
    var ringSum = 0.0;
    var ringCount = 0;

    for (var bin = 0; bin < HorizonProfile.binCount; bin++) {
      final azRad = (bin * (360.0 / HorizonProfile.binCount)) * math.pi / 180.0;
      // En Web Mercator : +x = Est (sin az), +y = Sud (-cos az).
      final dx = math.sin(azRad);
      final dy = -math.cos(azRad);

      final rPx = (originPx + dx * tpiStep).round();
      final rPy = (originPy + dy * tpiStep).round();
      if (rPx >= 0 && rPx < gridSize && rPy >= 0 && rPy < gridSize) {
        final rz = grid[rPy * gridSize + rPx];
        if (rz.isFinite && rz >= -500.0 && rz <= 9000.0) {
          ringSum += rz;
          ringCount++;
        }
      }

      var maxAngle = 0.0;
      for (var step = 2; step <= maxSteps; step++) {
        final px = (originPx + dx * step).round();
        final py = (originPy + dy * step).round();
        if (px < 0 || px >= gridSize || py < 0 || py >= gridSize) break;
        final z = grid[py * gridSize + px];
        if (!z.isFinite || z < -500.0 || z > 9000.0) continue;

        final distM = step * cellSizeM;
        final curvDropM = (distM * distM) / (2.0 * _earthRadiusM);
        final dz = (z - z0) - curvDropM;
        if (dz > 0.0) {
          final angle = math.atan2(dz, distM);
          if (angle > maxAngle) maxAngle = angle;
        }
      }

      angles[bin] = maxAngle;
      final c = math.cos(maxAngle);
      svfSum += c * c;
    }

    final svf = (svfSum / HorizonProfile.binCount).clamp(0.15, 1.0);
    final tpiM = ringCount > 0 ? z0 - (ringSum / ringCount) : 0.0;
    final windExposure = windExposureFromTpi(tpiM, svf);
    return HorizonProfile(
      horizonAnglesRad: angles,
      skyViewFactor: svf,
      tpiM: tpiM,
      windExposureFactor: windExposure,
    );
  }

  /// Convertit l'indice TPI (m) et le SVF en facteur multiplicatif de vent local.
  static double windExposureFromTpi(double tpiM, double skyViewFactor) {
    final tpiTerm = (tpiM / 90.0).clamp(-0.40, 0.45);
    final shelterTerm = (skyViewFactor - 0.85).clamp(-0.20, 0.08);
    return (1.0 + tpiTerm + shelterTerm).clamp(0.50, 1.50);
  }
}
