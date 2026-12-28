// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/utils/freeride_risk_utils.dart';

void main() {
  group('FreerideRiskUtils.aspectToCardinal', () {
    test('mappe correctement les 8 secteurs cardinaux et les angles limites', () {
      expect(FreerideRiskUtils.aspectToCardinal(0), 'N');
      expect(FreerideRiskUtils.aspectToCardinal(355), 'N');
      expect(FreerideRiskUtils.aspectToCardinal(-10), 'N');
      expect(FreerideRiskUtils.aspectToCardinal(45), 'NE');
      expect(FreerideRiskUtils.aspectToCardinal(90), 'E');
      expect(FreerideRiskUtils.aspectToCardinal(135), 'SE');
      expect(FreerideRiskUtils.aspectToCardinal(180), 'S');
      expect(FreerideRiskUtils.aspectToCardinal(225), 'SO');
      expect(FreerideRiskUtils.aspectToCardinal(270), 'O');
      expect(FreerideRiskUtils.aspectToCardinal(315), 'NO');
    });
  });

  group('FreerideRiskUtils.samplePistePoints', () {
    test('répartit uniformément les points le long d’une polyligne', () {
      const piste = SkiPiste(
        id: 1,
        name: 'Couloir Nord',
        difficulty: SkiPisteDifficulty.freeride,
        points: <LatLng>[
          LatLng(45.000, 6.000),
          LatLng(45.010, 6.000),
        ],
      );

      final samples = FreerideRiskUtils.samplePistePoints(piste, maxSamples: 5);
      expect(samples.length, 5);
      expect(samples.first.latitude, closeTo(45.000, 1e-6));
      expect(samples.last.latitude, closeTo(45.010, 1e-6));
      expect(samples[2].latitude, closeTo(45.005, 1e-6));
    });

    test('inclut le centroïde pour une zone freeride (isArea = true)', () {
      const piste = SkiPiste(
        id: 2,
        name: 'Face Ouest',
        difficulty: SkiPisteDifficulty.freeride,
        isArea: true,
        points: <LatLng>[
          LatLng(45.000, 6.000),
          LatLng(45.000, 6.010),
          LatLng(45.010, 6.010),
          LatLng(45.010, 6.000),
        ],
      );

      final samples = FreerideRiskUtils.samplePistePoints(piste, maxSamples: 5);
      expect(samples.length, 5);
      expect(samples.first.latitude, closeTo(45.005, 1e-6));
      expect(samples.first.longitude, closeTo(6.005, 1e-6));
    });
  });

  group('FreerideRiskUtils.evaluate', () {
    final bera = BeraBulletin(
      massifId: 10,
      massifName: 'Vanoise',
      publishedAtUtc: DateTime.utc(2026, 2, 10, 15),
      riskMax: 3,
      riskLow: 2,
      riskHigh: 3,
      altitudeLimitM: 2200,
      dangerousAspects: const <String>['N', 'NE', 'NO'],
      riskComment: 'Plaques à vent en altitude.',
      stabilitySummary: 'Couches fragiles persistantes en versants nord.',
      snowpackSummary: 'Neige froide au-dessus de 2000 m.',
    );

    test('croise pente, exposition dangereuse et seuil d’altitude BERA', () {
      const samples = <TerrainSample>[
        (elevationM: 2500.0, slopeDeg: 38.0, aspectDeg: 350.0), // N, >2200m (risk 3) -> score 2.5 + 0.75 + 0.75 = 4.0 (level 3)
        (elevationM: 2300.0, slopeDeg: 33.0, aspectDeg: 320.0), // NO, >2200m (risk 3) -> score 2.5 + 0.0 + 0.75 = 3.25 (level 2)
        (elevationM: 2000.0, slopeDeg: 22.0, aspectDeg: 310.0), // NO, <2200m (risk 2), <28° -> level 0
      ];

      final res = FreerideRiskUtils.evaluate(samples: samples, bera: bera);
      expect(res, isNotNull);
      final assessment = res!;
      expect(assessment.hasBera, isTrue);
      expect(assessment.maxRiskLevel, 3);
      expect(assessment.exposedRatio, closeTo(2 / 3, 1e-6));
      expect(assessment.maxSlopeDeg, 38.0);
      expect(assessment.avgSlopeDeg, closeTo(31.0, 1e-6));
      expect(assessment.minElevationM, 2000.0);
      expect(assessment.maxElevationM, 2500.0);
      expect(assessment.beraRiskMin, 2);
      expect(assessment.beraRiskMax, 3);
      expect(assessment.hasDangerousAspectMatch, isTrue);
      expect(assessment.matchingDangerousAspects, containsAll(<String>['N', 'NO']));
    });

    test('signale aucun versant défavorable si hors secteurs critiques du BERA', () {
      const samples = <TerrainSample>[
        (elevationM: 2400.0, slopeDeg: 32.0, aspectDeg: 180.0), // S, hors N/NE/NO -> score 2.5 + 0 - 0.5 = 2.0 (level 1)
      ];

      final res = FreerideRiskUtils.evaluate(samples: samples, bera: bera);
      expect(res, isNotNull);
      expect(res!.maxRiskLevel, 1);
      expect(res.dominantAspect, 'S');
      expect(res.hasDangerousAspectMatch, isFalse);
      expect(res.matchingDangerousAspects, isEmpty);
    });

    test('reste fonctionnel sans BERA en conservant les métriques MNT', () {
      const samples = <TerrainSample>[
        (elevationM: 2600.0, slopeDeg: 41.0, aspectDeg: 45.0),
        (elevationM: 2100.0, slopeDeg: 31.0, aspectDeg: 50.0),
      ];

      final res = FreerideRiskUtils.evaluate(samples: samples, bera: null);
      expect(res, isNotNull);
      expect(res!.hasBera, isFalse);
      expect(res.maxRiskLevel, -1);
      expect(res.exposedRatio, 0.0);
      expect(res.maxSlopeDeg, 41.0);
      expect(res.dominantAspect, 'NE');
    });
  });
}
