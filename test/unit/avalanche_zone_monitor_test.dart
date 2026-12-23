import 'package:flutter_test/flutter_test.dart';
import 'package:cime/models/avalanche_alert_event.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/services/avalanche_alert_service.dart';
import 'package:cime/services/avalanche_zone_monitor.dart';

final class _FakeAlertService extends AvalancheAlertService {
  final List<AvalancheAlertEvent> triggered = <AvalancheAlertEvent>[];
  int stopCount = 0;

  @override
  Future<void> triggerAlert(AvalancheAlertEvent event) async {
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
  });
}
