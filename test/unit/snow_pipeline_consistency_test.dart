import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_table_4d.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/utils/snow_timeline_tracker.dart';

List<WeatherHour> _buildSyntheticSeason(DateTime nowUtc) {
  final start = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day)
      .subtract(const Duration(days: 60));
  final totalHours = 62 * 24;
  final hours = <WeatherHour>[];

  for (var i = 0; i < totalHours; i++) {
    final t = start.add(Duration(hours: i));
    final day = i ~/ 24;
    final h = t.hour;
    final diurnal = 3.5 * math.sin((h - 8) * math.pi / 12.0);
    final isStorm = (day % 9 == 2 || day % 9 == 3);
    final isWarm = (day % 11 == 6);
    final baseTemp = isWarm ? 3.0 : (isStorm ? -4.0 : -1.5);
    final tempC = baseTemp + diurnal;
    final precip = isStorm ? 2.8 : 0.0;
    final isDay = h >= 8 && h <= 16;
    final directRad =
        isDay && !isStorm ? 420.0 * math.sin((h - 7) * math.pi / 10.0) : 0.0;
    final diffuseRad = isDay ? (isStorm ? 60.0 : 95.0) : 0.0;

    hours.add(
      WeatherHour(
        timeUtc: t,
        temperatureC: tempC,
        freezingLevelM: 1800.0 + (tempC / 6.5) * 1000.0,
        precipitationMm: precip,
        rainMm: tempC > 1.0 ? precip : 0.0,
        snowfallCm: tempC <= 1.0 ? precip * 0.9 : 0.0,
        directRadiationWm2: math.max(0.0, directRad),
        diffuseRadiationWm2: diffuseRad,
        windSpeedKmh: isStorm ? 34.0 : 12.0,
        windDirectionDeg: 270.0,
        cloudCoverPct: isStorm ? 95.0 : 15.0,
        modelElevationM: 1800.0,
        relativeHumidityPct: isStorm ? 92.0 : 58.0,
        modelSnowDepthCm: 95.0,
      ),
    );
  }
  return hours;
}

void main() {
  test('Cohérence stricte En ligne (simulate / analyzePoint) ↔ Hors-ligne (simulate4D)', () {
    final nowUtc = DateTime.utc(2026, 2, 15, 11, 0);
    final hours = _buildSyntheticSeason(nowUtc);
    const mergedAnchors = <SnowAnchorPoint>[
      SnowAnchorPoint(elevationM: 1400, depthCm: 35),
      SnowAnchorPoint(elevationM: 2000, depthCm: 110),
      SnowAnchorPoint(elevationM: 2330, depthCm: 165),
      SnowAnchorPoint(elevationM: 2600, depthCm: 190),
    ];

    final onlineTable = SnowAlgorithm.simulate(
      SnowSimulationInput(
        sectorKey: '45.75_6.75',
        centerLat: 45.92,
        centerLng: 6.87,
        hours: hours,
        anchors: mergedAnchors,
        targetTimeUtc: nowUtc,
      ),
    );

    final offline4D = SnowAlgorithm.simulate4D(
      SnowTable4DInput(
        sectorKey: '45.75_6.75',
        centerLat: 45.92,
        centerLng: 6.87,
        hours: hours,
        includeTomorrow: true,
        anchors: mergedAnchors,
        targetTimeUtc: nowUtc,
      ),
    );

    final hourIdx = nowUtc
        .difference(offline4D.startDayUtc)
        .inHours
        .clamp(0, SnowTable4D.hoursCount - 1);

    // 1. Pente Nord 2200 m 30° : Online et Offline 4D doivent être alignés (< 10 cm d'écart)
    final northOnline = onlineTable.lookup(
      elevationM: 2200,
      slopeDeg: 30,
      aspectDeg: 0,
    );
    final northOffline = offline4D.lookupHour(
      elevationM: 2200,
      slopeDeg: 30,
      aspectDeg: 0,
      svf: 1.0,
      hourIdx: hourIdx,
    );
    expect((northOnline.depthCm - northOffline.depthCm).abs(), lessThan(10.0));
    expect(northOffline.quality, equals(northOnline.quality));

    // 2. Pente Sud 2200 m 35° : Online et Offline 4D doivent être alignés (< 10 cm d'écart)
    final southOnline = onlineTable.lookup(
      elevationM: 2200,
      slopeDeg: 35,
      aspectDeg: 180,
    );
    final southOffline = offline4D.lookupHour(
      elevationM: 2200,
      slopeDeg: 35,
      aspectDeg: 180,
      svf: 1.0,
      hourIdx: hourIdx,
    );
    expect((southOnline.depthCm - southOffline.depthCm).abs(), lessThan(10.0));

    // 3. Paroi raide 68° : 0 cm (Sol nu) partout (Online ET Offline 4D)
    final cliffOnline = onlineTable.lookup(
      elevationM: 2800,
      slopeDeg: 68,
      aspectDeg: 45,
    );
    final cliffOffline = offline4D.lookupHour(
      elevationM: 2800,
      slopeDeg: 68,
      aspectDeg: 45,
      svf: 0.85,
      hourIdx: hourIdx,
    );
    expect(cliffOnline.depthCm, equals(0.0));
    expect(cliffOnline.quality, equals(SnowQuality.bare));
    expect(cliffOffline.depthCm, equals(0.0));
    expect(cliffOffline.quality, equals(SnowQuality.bare));

    // 4. Plaine 250 m : 0 cm (Sol nu) partout
    final valleyOffline = offline4D.lookupHour(
      elevationM: 250,
      slopeDeg: 5,
      aspectDeg: 180,
      svf: 1.0,
      hourIdx: hourIdx,
    );
    expect(valleyOffline.depthCm, equals(0.0));
    expect(valleyOffline.quality, equals(SnowQuality.bare));
  });

  test('SnowTimelineTracker conserve les 24h sur les journées calmes en heure locale', () {
    final tracker = SnowTimelineTracker();
    const cfg = SnowAlgorithmConfig.defaults;
    // 3 journées calmes consécutives en heure locale
    final startLocal = DateTime(2026, 2, 10, 0);
    for (var h = 0; h < 72; h++) {
      final tUtc = startLocal.add(Duration(hours: h)).toUtc();
      tracker.recordHour(
        timeUtc: tUtc,
        depthCm: 100.0,
        freshSnowCm: 0.0,
        rainMm: 0.0,
        localTempC: -3.0 + (h % 24) * 0.1,
        localWindKmh: 5.0,
        cloudCoverPct: 10.0,
        meltFreezeCycles: 0,
        quality: SnowQuality.settled,
        cfg: cfg,
      );
    }

    final events = tracker.build(
      finalTimeUtc: startLocal.add(const Duration(hours: 71)).toUtc(),
      finalDepthCm: 100.0,
      finalQuality: SnowQuality.settled,
      cfg: cfg,
    );

    // Jour 2 (milieu) est une journée calme « Conditions stables »
    final calmDay = events.firstWhere((e) => e.title == 'Conditions stables');
    expect(calmDay.hourlySnapshots.length, equals(24));
    expect(calmDay.hourlySnapshots[0]?.tempC, closeTo(-3.0, 0.01));
    expect(calmDay.hourlySnapshots[23]?.tempC, closeTo(-0.7, 0.01));
  });
}
