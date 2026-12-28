// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/models/avalanche_alert_event.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/services/avalanche_alert_service.dart';
import 'package:cime/services/avalanche_zone_monitor.dart';
import 'package:cime/services/ski_resort_service.dart';
import 'package:cime/utils/ski_piste_proximity.dart';

final class _FakeAlertService extends AvalancheAlertService {
  final List<AvalancheAlertEvent> triggered = <AvalancheAlertEvent>[];
  int stopCount = 0;

  @override
  Future<void> triggerAlert(
    AvalancheAlertEvent event, {
    double volume = 1.0,
  }) async {
    triggered.add(event);
  }

  @override
  Future<void> stopAlert() async {
    stopCount++;
  }
}

void main() {
  BeraBulletin makeBera({
    int riskMax = 3,
    List<String> dangerousAspects = const <String>['N', 'NE', 'E'],
  }) {
    return BeraBulletin(
      massifId: 3,
      massifName: 'Mont-Blanc',
      publishedAtUtc: DateTime.utc(2026, 2, 10, 16),
      riskMax: riskMax,
      riskLow: riskMax,
      riskHigh: riskMax,
      dangerousAspects: dangerousAspects,
    );
  }

  const point = ElevationPoint(lat: 45.92, lng: 6.87, elevationM: 2450);

  group('AvalancheZoneMonitor', () {
    test('ne déclenche rien sous le risque estimé 4/5 (level < 3)', () async {
      final fakeService = _FakeAlertService();
      final monitor = AvalancheZoneMonitor(
        terrainSampler: (_, _) async => (
          elevationM: 2450.0,
          slopeDeg: 31.0, // BERA 3 + pente 31° (0.0) + N (+0.75) = 3.25 -> level 2 (Marqué)
          aspectDeg: 0.0,
        ),
        beraFetcher: (_, _) async => makeBera(riskMax: 3),
        alertService: fakeService,
      );

      final event = await monitor.evaluate(point);
      expect(event, isNull);
      expect(fakeService.triggered, isEmpty);
    });

    test('déclenche une alerte 4/5 (Fort, level 3) puis respecte le cooldown', () async {
      var now = DateTime(2026, 2, 10, 10, 0, 0);
      final fakeService = _FakeAlertService();
      final monitor = AvalancheZoneMonitor(
        terrainSampler: (_, _) async => (
          elevationM: 2450.0,
          slopeDeg: 37.0, // BERA 3 (2.5) + pente 37° (0.75) + N (0.75) = 4.0 -> level 3 (4/5 Fort)
          aspectDeg: 0.0,
        ),
        beraFetcher: (_, _) async => makeBera(riskMax: 3),
        alertService: fakeService,
        clock: () => now,
      );

      final first = await monitor.evaluate(point);
      expect(first, isNotNull);
      expect(first!.riskLevel, 3);
      expect(first.estimatedScale, 4);
      expect(first.isExtreme, isFalse);
      expect(fakeService.triggered.length, 1);

      // 30 s plus tard toujours dans la zone -> pas de spam
      now = now.add(const Duration(seconds: 30));
      expect(await monitor.evaluate(point), isNull);
      expect(fakeService.triggered.length, 1);

      // Après le cooldown de 120 s -> nouvelle alerte
      now = now.add(const Duration(seconds: 95));
      final second = await monitor.evaluate(point);
      expect(second, isNotNull);
      expect(fakeService.triggered.length, 2);
    });

    test('déclenche immédiatement sur escalade 4/5 -> 5/5 (Extrême)', () async {
      var now = DateTime(2026, 2, 10, 10, 0, 0);
      var slopeDeg = 37.0;
      final fakeService = _FakeAlertService();
      final monitor = AvalancheZoneMonitor(
        terrainSampler: (_, _) async => (
          elevationM: 2450.0,
          slopeDeg: slopeDeg,
          aspectDeg: 0.0,
        ),
        beraFetcher: (_, _) async => makeBera(riskMax: 3),
        alertService: fakeService,
        clock: () => now,
      );

      // Entrée en zone 4/5 (level 3)
      final first = await monitor.evaluate(point);
      expect(first?.estimatedScale, 4);

      // Escalade vers 5/5 (pente 42° => 2.5 + 1.25 + 0.75 = 4.5 -> level 4) après 20 s
      now = now.add(const Duration(seconds: 20));
      slopeDeg = 42.0;
      final escalated = await monitor.evaluate(point);
      expect(escalated, isNotNull);
      expect(escalated!.riskLevel, 4);
      expect(escalated.estimatedScale, 5);
      expect(escalated.isExtreme, isTrue);
      expect(fakeService.triggered.length, 2);
    });

    test('se réarme après sortie de zone et intervalle minimal', () async {
      var now = DateTime(2026, 2, 10, 10, 0, 0);
      var slopeDeg = 37.0;
      final fakeService = _FakeAlertService();
      final monitor = AvalancheZoneMonitor(
        terrainSampler: (_, _) async => (
          elevationM: 2450.0,
          slopeDeg: slopeDeg,
          aspectDeg: 0.0,
        ),
        beraFetcher: (_, _) async => makeBera(riskMax: 3),
        alertService: fakeService,
        clock: () => now,
      );

      expect(await monitor.evaluate(point), isNotNull);

      // Sortie de zone (2 échantillons sûrs)
      slopeDeg = 20.0;
      now = now.add(const Duration(seconds: 15));
      expect(await monitor.evaluate(point), isNull);
      now = now.add(const Duration(seconds: 15));
      expect(await monitor.evaluate(point), isNull);

      // Ré-entrée en zone 4/5 après 35 s total (>= rearmMinInterval 30 s)
      slopeDeg = 37.0;
      now = now.add(const Duration(seconds: 5));
      final reentered = await monitor.evaluate(point);
      expect(reentered, isNotNull);
      expect(fakeService.triggered.length, 2);
    });

    test('ignore proprement si BERA ou MNT indisponible', () async {
      final fakeService = _FakeAlertService();
      final monitor = AvalancheZoneMonitor(
        terrainSampler: (_, _) async => null,
        beraFetcher: (_, _) async => null,
        alertService: fakeService,
      );

      expect(await monitor.evaluate(point), isNull);
      expect(fakeService.triggered, isEmpty);
    });

    test('inhibe l\'alerte à moins de 50 m d\'une piste balisée mais pas sur freeride', () async {
      const redPiste = SkiPiste(
        id: 1,
        name: 'Piste Rouge',
        difficulty: SkiPisteDifficulty.intermediate,
        points: <LatLng>[
          LatLng(45.9200, 6.8700),
          LatLng(45.9220, 6.8700),
        ],
      );
      const freerideRun = SkiPiste(
        id: 2,
        name: 'Couloir Freeride',
        difficulty: SkiPisteDifficulty.freeride,
        points: <LatLng>[
          LatLng(45.9200, 6.8800),
          LatLng(45.9220, 6.8800),
        ],
      );
      final cellKey = SkiResortIndex.cellKey(
        (45.92 / SkiResortIndex.cellSizeDeg).floor(),
        (6.87 / SkiResortIndex.cellSizeDeg).floor(),
      );
      final index = SkiResortIndex(
        pistesByCell: <int, List<SkiPiste>>{
          cellKey: <SkiPiste>[redPiste, freerideRun],
        },
        liftsByCell: const <int, List<SkiLift>>{},
      );

      // ~20 m de la piste rouge -> exclu
      expect(
        SkiPisteProximity.isNearMarkedPiste(
          index: index,
          lat: 45.9210,
          lng: 6.87025,
        ),
        isTrue,
      );

      // ~100 m de la piste rouge -> non exclu
      expect(
        SkiPisteProximity.isNearMarkedPiste(
          index: index,
          lat: 45.9210,
          lng: 6.8713,
        ),
        isFalse,
      );

      // Sur la piste freeride -> non exclu (hors-piste non sécurisé)
      expect(
        SkiPisteProximity.isNearMarkedPiste(
          index: index,
          lat: 45.9210,
          lng: 6.8800,
        ),
        isFalse,
      );

      final fakeService = _FakeAlertService();
      final monitor = AvalancheZoneMonitor(
        terrainSampler: (_, _) async => (
          elevationM: 2450.0,
          slopeDeg: 38.0,
          aspectDeg: 0.0,
        ),
        beraFetcher: (_, _) async => makeBera(riskMax: 4),
        isNearMarkedPiste: (lat, lng) async =>
            SkiPisteProximity.isNearMarkedPiste(
              index: index,
              lat: lat,
              lng: lng,
            ),
        alertService: fakeService,
      );

      // Sur la piste rouge -> pas d'alerte
      expect(
        await monitor.evaluate(
          const ElevationPoint(lat: 45.9210, lng: 6.8702, elevationM: 2450),
        ),
        isNull,
      );
      expect(fakeService.triggered, isEmpty);

      // Sur l'itinéraire freeride -> alerte déclenchée
      final alert = await monitor.evaluate(
        const ElevationPoint(lat: 45.9210, lng: 6.8800, elevationM: 2450),
      );
      expect(alert, isNotNull);
      expect(fakeService.triggered.length, 1);
    });
  });
}
