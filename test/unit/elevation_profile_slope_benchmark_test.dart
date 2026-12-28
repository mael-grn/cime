// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/widgets/specific/tracks/elevation_profile_chart.dart';

/// Génère un profil linéaire d'altitude sur [samples] points.
List<double> _linearProfile(double startM, double endM, {int samples = 40}) {
  return List<double>.generate(
    samples,
    (i) => startM + (endM - startM) * (i / (samples - 1)),
    growable: false,
  );
}

void main() {
  group('ElevationProfileChart longitudinal slope benchmark', () {
    test('Plat parfait (0 m de dénivelé sur 500 m) -> 0.0°', () {
      final elevs = _linearProfile(1800, 1800);
      for (final frac in const <double>[0.0, 0.25, 0.5, 0.75, 1.0]) {
        final deg = ElevationProfileChart.computeLongitudinalSlopeDeg(
          orientedElevations: elevs,
          totalDistanceMeters: 500,
          frac: frac,
        );
        expect(deg, closeTo(0.0, 0.01));
      }
    });

    test('Piste verte (type Copies : 120 m sur 1200 m, pente 10 %) -> ~5.7°', () {
      final elevs = _linearProfile(1920, 1800, samples: 48);
      final expectedDeg = math.atan(120 / 1200) * 180 / math.pi; // 5.71°
      for (final frac in const <double>[0.0, 0.2, 0.5, 0.8, 1.0]) {
        final deg = ElevationProfileChart.computeLongitudinalSlopeDeg(
          orientedElevations: elevs,
          totalDistanceMeters: 1200,
          frac: frac,
        );
        expect(deg, closeTo(expectedDeg, 0.1));
        expect(deg, lessThan(8.0));
      }
    });

    test('Piste bleue (300 m sur 1200 m, pente 25 %) -> ~14.0°', () {
      final elevs = _linearProfile(2100, 1800, samples: 48);
      final expectedDeg = math.atan(300 / 1200) * 180 / math.pi; // 14.04°
      final deg = ElevationProfileChart.computeLongitudinalSlopeDeg(
        orientedElevations: elevs,
        totalDistanceMeters: 1200,
        frac: 0.5,
      );
      expect(deg, closeTo(expectedDeg, 0.1));
    });

    test('Piste rouge (450 m sur 1100 m, pente 41 %) -> ~22.2°', () {
      final elevs = _linearProfile(2250, 1800, samples: 48);
      final expectedDeg = math.atan(450 / 1100) * 180 / math.pi; // 22.25°
      final deg = ElevationProfileChart.computeLongitudinalSlopeDeg(
        orientedElevations: elevs,
        totalDistanceMeters: 1100,
        frac: 0.5,
      );
      expect(deg, closeTo(expectedDeg, 0.1));
    });

    test('Piste noire (type Crêtes : 600 m sur 1000 m, pente 60 %) -> ~31.0°', () {
      final elevs = _linearProfile(2400, 1800, samples: 48);
      final expectedDeg = math.atan(600 / 1000) * 180 / math.pi; // 30.96°
      final deg = ElevationProfileChart.computeLongitudinalSlopeDeg(
        orientedElevations: elevs,
        totalDistanceMeters: 1000,
        frac: 0.5,
      );
      expect(deg, closeTo(expectedDeg, 0.1));
    });

    test('Couloir raide à 45° (500 m sur 500 m) -> 45.0°', () {
      final elevs = _linearProfile(2800, 2300, samples: 40);
      final deg = ElevationProfileChart.computeLongitudinalSlopeDeg(
        orientedElevations: elevs,
        totalDistanceMeters: 500,
        frac: 0.5,
      );
      expect(deg, closeTo(45.0, 0.1));
    });

    test('Profil mixte (plat -> mur noir -> faux-plat) distingue chaque zone', () {
      // 30 segments de 50 m = 1500 m total :
      // 0..10 : plat (2200 m -> 2170 m, ~3.4°)
      // 10..20 : mur raide (2170 m -> 1820 m, ~35.0°)
      // 20..30 : sortie douce (1820 m -> 1770 m, ~5.7°)
      final elevs = <double>[
        for (var i = 0; i <= 10; i++) 2200.0 - i * 3.0,
        for (var i = 1; i <= 10; i++) 2170.0 - i * 35.0,
        for (var i = 1; i <= 10; i++) 1820.0 - i * 5.0,
      ];
      final startDeg = ElevationProfileChart.computeLongitudinalSlopeDeg(
        orientedElevations: elevs,
        totalDistanceMeters: 1500,
        frac: 0.15,
      );
      final wallDeg = ElevationProfileChart.computeLongitudinalSlopeDeg(
        orientedElevations: elevs,
        totalDistanceMeters: 1500,
        frac: 0.50,
      );
      final endDeg = ElevationProfileChart.computeLongitudinalSlopeDeg(
        orientedElevations: elevs,
        totalDistanceMeters: 1500,
        frac: 0.85,
      );

      expect(startDeg, closeTo(3.4, 0.2));
      expect(wallDeg, closeTo(35.0, 0.2));
      expect(endDeg, closeTo(5.7, 0.2));
    });

    test('Résilience au bruit MNT (±0.5 m) sur piste verte', () {
      final base = _linearProfile(1920, 1800, samples: 48);
      final noisy = List<double>.generate(
        base.length,
        (i) => base[i] + (i.isEven ? 0.5 : -0.5),
        growable: false,
      );
      final deg = ElevationProfileChart.computeLongitudinalSlopeDeg(
        orientedElevations: noisy,
        totalDistanceMeters: 1200,
        frac: 0.5,
      );
      // Grâce à la fenêtre centrée ±1 segment, le bruit alterné s'annule totalement.
      expect(deg, closeTo(5.71, 0.2));
    });

    test('Pente max avec fenêtre min 40 m ignore un artefact ponctuel', () {
      // Piste verte 5.7° avec un pic aberrant de +3 m sur 1 seul point (~25 m)
      final elevs = List<double>.of(_linearProfile(1920, 1800, samples: 48));
      elevs[20] += 3.0;
      final maxDeg = ElevationProfileChart.computeMaxLongitudinalSlopeDeg(
        elevationsM: elevs,
        totalDistanceMeters: 1200,
        minWindowMeters: 40.0,
      );
      expect(maxDeg, isNotNull);
      expect(maxDeg, lessThan(10.0));
    });
  });
}
