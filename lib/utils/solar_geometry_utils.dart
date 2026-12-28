// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;

/// Calculs astronomiques purs pour l'ensoleillement direct sur pente inclinée.
abstract final class SolarGeometryUtils {
  static const double _degToRad = math.pi / 180.0;

  /// Calcule l'élévation et l'azimut solaire (radians, azimut 0 = Nord, sens horaire).
  static ({double elevationRad, double azimuthRad}) solarPosition({
    required DateTime utcTime,
    required double latDeg,
    required double lngDeg,
  }) {
    final dayOfYear = _dayOfYear(utcTime);
    final fractionalHour = utcTime.hour + utcTime.minute / 60.0;

    // Angle annuel (formule de Spencer).
    final gamma = 2.0 * math.pi / 365.0 * (dayOfYear - 1 + (fractionalHour - 12.0) / 24.0);

    final eqTimeMin = 229.18 *
        (0.000075 +
            0.001868 * math.cos(gamma) -
            0.032077 * math.sin(gamma) -
            0.014615 * math.cos(2 * gamma) -
            0.040849 * math.sin(2 * gamma));

    final declRad = 0.006918 -
        0.399912 * math.cos(gamma) +
        0.070257 * math.sin(gamma) -
        0.006758 * math.cos(2 * gamma) +
        0.000907 * math.sin(2 * gamma) -
        0.002697 * math.cos(3 * gamma) +
        0.00148 * math.sin(3 * gamma);

    final trueSolarTimeMin = (fractionalHour * 60.0 + eqTimeMin + 4.0 * lngDeg) % 1440.0;
    final hourAngleRad = ((trueSolarTimeMin / 4.0) - 180.0) * _degToRad;
    final latRad = latDeg * _degToRad;

    final sinElev = (math.sin(latRad) * math.sin(declRad) +
            math.cos(latRad) * math.cos(declRad) * math.cos(hourAngleRad))
        .clamp(-1.0, 1.0);
    final elevRad = math.asin(sinElev);

    final cosElev = math.cos(elevRad);
    if (cosElev < 1e-6) {
      return (elevationRad: elevRad, azimuthRad: math.pi);
    }

    final cosAz = ((math.sin(declRad) - math.sin(latRad) * sinElev) /
            (math.cos(latRad) * cosElev))
        .clamp(-1.0, 1.0);
    var azRad = math.acos(cosAz);
    if (hourAngleRad > 0) {
      azRad = 2.0 * math.pi - azRad;
    }

    return (elevationRad: elevRad, azimuthRad: azRad);
  }

  /// Rayonnement solaire effectif reçu par une pente (W/m²).
  static double effectiveSlopeRadiationWm2({
    required DateTime utcTime,
    required double latDeg,
    required double lngDeg,
    required double slopeDeg,
    required double aspectDeg,
    required double directHorizontalWm2,
    required double diffuseWm2,
  }) {
    if (directHorizontalWm2 <= 0.1 && diffuseWm2 <= 0.1) return 0.0;

    final pos = solarPosition(utcTime: utcTime, latDeg: latDeg, lngDeg: lngDeg);
    final slopeRad = slopeDeg * _degToRad;
    final skyViewFactor = math.pow(math.cos(slopeRad / 2.0), 2).toDouble();
    final diffuseOnSlope = diffuseWm2 * skyViewFactor;

    if (pos.elevationRad <= 0.02 || directHorizontalWm2 <= 0.1) {
      return diffuseOnSlope;
    }

    final aspectRad = aspectDeg * _degToRad;
    final sinSun = math.sin(pos.elevationRad);
    final cosSun = math.cos(pos.elevationRad);

    // cos(theta_i) = cos(slope)*sin(sunElev) + sin(slope)*cos(sunElev)*cos(sunAz - aspect)
    final cosIncidence = math.cos(slopeRad) * sinSun +
        math.sin(slopeRad) * cosSun * math.cos(pos.azimuthRad - aspectRad);

    if (cosIncidence <= 0.0) {
      return diffuseOnSlope;
    }

    final ratio = (cosIncidence / math.max(sinSun, 0.12)).clamp(0.0, 2.2);
    return directHorizontalWm2 * ratio + diffuseOnSlope;
  }

  static int _dayOfYear(DateTime utcTime) {
    final startOfYear = DateTime.utc(utcTime.year, 1, 1);
    return utcTime.difference(startOfYear).inDays + 1;
  }
}
