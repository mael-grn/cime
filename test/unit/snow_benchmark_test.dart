// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/snow_algorithm.dart';

/// Benchmark scientifique terrain de `SnowAlgorithm.analyzePoint`
/// (10 cas de référence inspirés Col de Porte 1325 m, Weissfluhjoch 2536 m et Alpes).
void main() {
  test('Benchmark terrain V4 : 10 scénarios alpins de référence', () {
    final cases = _buildReferenceCases();
    var matchedQuality = 0;

    debugPrint('\n=== CIME SnowAlgorithm V4 — Benchmark Terrain ===');
    debugPrint(
      '${'Cas'.padRight(34)} | ${'Attendu'.padRight(14)} | ${'Prédit'.padRight(14)} | ${'Hauteur'.padRight(9)} | OK',
    );
    debugPrint('-' * 88);

    for (final c in cases) {
      final report = SnowAlgorithm.analyzePoint(
        SnowPointAnalysisInput(
          sectorKey: 'bench',
          lat: c.lat,
          lng: c.lng,
          elevationM: c.elevationM,
          slopeDeg: c.slopeDeg,
          aspectDeg: c.aspectDeg,
          hours: c.hours,
          targetTimeUtc: c.hours.last.timeUtc,
          config: SnowAlgorithmConfig.defaults,
        ),
      );
      final predQ = report.finalProfile.quality;
      final ok = c.expectedQualities.contains(predQ);
      if (ok) matchedQuality++;

      final depthStr = '${report.finalProfile.depthCm.round()} cm';
      debugPrint(
        '${c.name.padRight(34)} | '
        '${c.expectedQualities.first.name.padRight(14)} | '
        '${predQ.name.padRight(14)} | '
        '${depthStr.padRight(9)} | '
        '${ok ? 'OK' : 'ECART'}',
      );
    }

    final acc = (matchedQuality / cases.length) * 100.0;
    debugPrint('-' * 88);
    debugPrint(
      'Précision qualité : $matchedQuality/${cases.length} (${acc.toStringAsFixed(1)} %)\n',
    );
    expect(matchedQuality, greaterThanOrEqualTo(9));
  });
}

final class _BenchCase {
  const _BenchCase({
    required this.name,
    required this.lat,
    required this.lng,
    required this.elevationM,
    required this.slopeDeg,
    required this.aspectDeg,
    required this.hours,
    required this.expectedQualities,
  });

  final String name;
  final double lat;
  final double lng;
  final double elevationM;
  final double slopeDeg;
  final double aspectDeg;
  final List<WeatherHour> hours;
  final List<SnowQuality> expectedQualities;
}

List<_BenchCase> _buildReferenceCases() {
  final tWinter = DateTime.utc(2026, 1, 20, 0);
  final tSpring = DateTime.utc(2026, 4, 10, 0);

  WeatherHour h(
    DateTime t, {
    double modelElev = 2000,
    double temp = -4,
    double rh = 75,
    double precip = 0,
    double freeze = 1400,
    double wind = 8,
    double windDir = 270,
    double direct = 0,
    double diffuse = 0,
    double cloud = 50,
  }) =>
      WeatherHour(
        timeUtc: t,
        modelElevationM: modelElev,
        temperatureC: temp,
        relativeHumidityPct: rh,
        precipitationMm: precip,
        rainMm: 0,
        snowfallCm: 0,
        freezingLevelM: freeze,
        windSpeedKmh: wind,
        windDirectionDeg: windDir,
        directRadiationWm2: direct,
        diffuseRadiationWm2: diffuse,
        cloudCoverPct: cloud,
      );

  final freshDump = <WeatherHour>[
    for (var i = 0; i < 24; i++)
      h(tWinter.add(Duration(hours: i)), temp: -6, precip: 2.0, wind: 6, cloud: 95),
  ];

  final windStorm = <WeatherHour>[
    ...freshDump,
    for (var i = 24; i < 42; i++)
      h(tWinter.add(Duration(hours: i)), temp: -5, wind: 55, windDir: 270, cloud: 40),
  ];

  final settledCold = <WeatherHour>[
    ...freshDump,
    for (var i = 24; i < 24 + 144; i++)
      h(tWinter.add(Duration(hours: i)), temp: -4, wind: 5, cloud: 60),
  ];

  final rainCrust = <WeatherHour>[
    ...freshDump,
    for (var i = 24; i < 30; i++)
      h(tWinter.add(Duration(hours: i)), temp: 3.5, rh: 92, precip: 3.0, freeze: 2600, cloud: 100),
    for (var i = 30; i < 42; i++)
      h(tWinter.add(Duration(hours: i)), temp: -5.0, rh: 55, freeze: 1300, cloud: 5),
  ];

  List<WeatherHour> springDays(int extraMorningHours) => <WeatherHour>[
        for (var i = 0; i < 24; i++)
          h(tSpring.add(Duration(hours: i)), temp: -5, precip: 3.0, cloud: 90),
        for (var d = 0; d < 3; d++)
          for (var hr = 0; hr < 24; hr++)
            h(
              tSpring.add(Duration(hours: 24 + d * 24 + hr)),
              temp: (hr >= 9 && hr <= 16) ? 3.5 : -4.5,
              rh: 55,
              freeze: (hr >= 9 && hr <= 16) ? 2600 : 1400,
              wind: 6,
              direct: (hr >= 9 && hr <= 16) ? 620 : 0,
              diffuse: (hr >= 9 && hr <= 16) ? 100 : 0,
              cloud: 5,
            ),
        for (var hr = 0; hr < extraMorningHours; hr++)
          h(
            tSpring.add(Duration(hours: 24 + 72 + hr)),
            temp: hr >= 8 ? (hr >= 12 ? 5.5 : 1.8) : -4.5,
            rh: 55,
            freeze: hr >= 8 ? 2700 : 1400,
            wind: 5,
            direct: hr >= 8 ? 640 : 0,
            diffuse: hr >= 8 ? 100 : 0,
            cloud: 5,
          ),
      ];

  final alpeHuez4d = <WeatherHour>[
    ...freshDump,
    for (var i = 24; i < 72; i++)
      h(tWinter.add(Duration(hours: i)), temp: -3, wind: 10, cloud: 40),
    for (var i = 72; i < 90; i++)
      h(tWinter.add(Duration(hours: i)), temp: -2, wind: 42, cloud: 50),
    for (var i = 90; i < 102; i++)
      h(
        tWinter.add(Duration(hours: i)),
        temp: 3.0,
        freeze: 2500,
        wind: 10,
        direct: 500,
        diffuse: 90,
        cloud: 15,
      ),
  ];

  final valleyRain = <WeatherHour>[
    for (var i = 0; i < 24; i++)
      h(tWinter.add(Duration(hours: i)), modelElev: 1000, temp: 4.5, precip: 3.0, freeze: 1800, cloud: 100),
  ];

  return <_BenchCase>[
    _BenchCase(
      name: '1. Poudre froide (WFJ 2500m)',
      lat: 46.83,
      lng: 9.81,
      elevationM: 2500,
      slopeDeg: 25,
      aspectDeg: 0,
      hours: freshDump,
      expectedQualities: <SnowQuality>[SnowQuality.powder],
    ),
    _BenchCase(
      name: '2. Neige ventée / plaque (2500m)',
      lat: 45.1,
      lng: 6.1,
      elevationM: 2500,
      slopeDeg: 30,
      aspectDeg: 90,
      hours: windStorm,
      expectedQualities: <SnowQuality>[SnowQuality.windPacked],
    ),
    _BenchCase(
      name: '3. Froide tassée J+6 (2200m)',
      lat: 45.1,
      lng: 6.1,
      elevationM: 2200,
      slopeDeg: 20,
      aspectDeg: 0,
      hours: settledCold,
      expectedQualities: <SnowQuality>[SnowQuality.settled],
    ),
    _BenchCase(
      name: '4. Croûte pluie+regel (Col Porte)',
      lat: 45.29,
      lng: 5.77,
      elevationM: 1800,
      slopeDeg: 15,
      aspectDeg: 180,
      hours: rainCrust,
      expectedQualities: <SnowQuality>[SnowQuality.crust, SnowQuality.hardFrozen],
    ),
    _BenchCase(
      name: '5. Printemps 7h (Neige dure)',
      lat: 45.1,
      lng: 6.1,
      elevationM: 2200,
      slopeDeg: 30,
      aspectDeg: 180,
      hours: springDays(7),
      expectedQualities: <SnowQuality>[SnowQuality.hardFrozen, SnowQuality.crust],
    ),
    _BenchCase(
      name: '6. Printemps 11h (Moquette)',
      lat: 45.1,
      lng: 6.1,
      elevationM: 2200,
      slopeDeg: 30,
      aspectDeg: 180,
      hours: springDays(11),
      expectedQualities: <SnowQuality>[SnowQuality.springCorn],
    ),
    _BenchCase(
      name: '7. Printemps 15h (Humide/Soupe)',
      lat: 45.1,
      lng: 6.1,
      elevationM: 2200,
      slopeDeg: 30,
      aspectDeg: 180,
      hours: springDays(16),
      expectedQualities: <SnowQuality>[SnowQuality.wet],
    ),
    _BenchCase(
      name: '8. Alpe Huez J+4 vent+redoux',
      lat: 45.09,
      lng: 6.07,
      elevationM: 2200,
      slopeDeg: 23,
      aspectDeg: 270,
      hours: alpeHuez4d,
      expectedQualities: <SnowQuality>[
        SnowQuality.wet,
        SnowQuality.windPacked,
        SnowQuality.crust,
        SnowQuality.settled,
      ],
    ),
    _BenchCase(
      name: '9. Vallée 900m pluie (Sol nu)',
      lat: 45.1,
      lng: 6.1,
      elevationM: 900,
      slopeDeg: 10,
      aspectDeg: 180,
      hours: valleyRain,
      expectedQualities: <SnowQuality>[SnowQuality.bare],
    ),
    _BenchCase(
      name: '10. Paroi raide 65° (Sol nu)',
      lat: 45.1,
      lng: 6.1,
      elevationM: 2500,
      slopeDeg: 65,
      aspectDeg: 0,
      hours: freshDump,
      expectedQualities: <SnowQuality>[SnowQuality.bare],
    ),
  ];
}
