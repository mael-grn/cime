// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/services/snow_analysis_pdf_service.dart';
import 'package:cime/utils/dem_horizon_utils.dart';

void main() {
  test('SnowAlgorithm.analyzePoint génère un rapport complet et un PDF valide',
      () {
    final t0 = DateTime.utc(2026, 2, 12, 0);
    final hours = <WeatherHour>[
      for (var i = 0; i < 18; i++)
        WeatherHour(
          timeUtc: t0.add(Duration(hours: i)),
          modelElevationM: 1800.0,
          temperatureC: -4.0,
          relativeHumidityPct: 80.0,
          precipitationMm: 3.5,
          rainMm: 0.0,
          snowfallCm: 0.0,
          freezingLevelM: 1200.0,
          windSpeedKmh: 12.0,
          windDirectionDeg: 270.0,
          directRadiationWm2: 0.0,
          diffuseRadiationWm2: 0.0,
          cloudCoverPct: 90.0,
        ),
      for (var i = 18; i < 36; i++)
        WeatherHour(
          timeUtc: t0.add(Duration(hours: i)),
          modelElevationM: 1800.0,
          temperatureC: -1.0,
          relativeHumidityPct: 60.0,
          precipitationMm: 0.0,
          rainMm: 0.0,
          snowfallCm: 0.0,
          freezingLevelM: 1650.0,
          windSpeedKmh: 15.0,
          windDirectionDeg: 270.0,
          directRadiationWm2: (i % 24 >= 9 && i % 24 <= 15) ? 550.0 : 0.0,
          diffuseRadiationWm2: (i % 24 >= 9 && i % 24 <= 15) ? 110.0 : 0.0,
          cloudCoverPct: 10.0,
        ),
    ];

    final report = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: 'alpes',
        lat: 45.1234,
        lng: 6.1234,
        elevationM: 2350.0,
        slopeDeg: 32.0,
        aspectDeg: 180.0,
        hours: hours,
        targetTimeUtc: hours.last.timeUtc,
        config: SnowAlgorithmConfig.defaults,
      ),
    );

    expect(report.weatherHoursCount, 36);
    expect(report.finalProfile.depthCm, greaterThan(20.0));
    expect(report.finalProfile.quality, isNot(SnowQuality.bare));
    expect(report.totalSnowfallSweMm, greaterThan(40.0));
    expect(report.decisionSteps.where((s) => s.matched).length, 1);
    expect(report.diagnosticSummary, isNotEmpty);

    final pdfBytes = SnowAnalysisPdfService.buildPdf(report);
    expect(pdfBytes.length, greaterThan(1200));
    final pdfText = latin1.decode(pdfBytes);
    expect(pdfText.startsWith('%PDF-1.4\n'), isTrue);
    expect(pdfText.contains('xref\n'), isTrue);
    expect(pdfText.trimRight().endsWith('%%EOF'), isTrue);
    expect(pdfText.contains('CIME - Analyse detaillee de la neige'), isTrue);
    expect(pdfText.contains('BERA'), isTrue);
  });

  test('V3.1: moquette (springCorn) accessible après cycles gel/dégel + T_surface=0°C',
      () {
    final t0 = DateTime.utc(2026, 4, 10, 0);
    final hours = <WeatherHour>[
      // 12 h de chute froide pour constituer le manteau
      for (var i = 0; i < 12; i++)
        WeatherHour(
          timeUtc: t0.add(Duration(hours: i)),
          modelElevationM: 2200.0,
          temperatureC: -5.0,
          relativeHumidityPct: 85.0,
          precipitationMm: 4.0,
          rainMm: 0.0,
          snowfallCm: 0.0,
          freezingLevelM: 1400.0,
          windSpeedKmh: 8.0,
          windDirectionDeg: 270.0,
          directRadiationWm2: 0.0,
          diffuseRadiationWm2: 0.0,
          cloudCoverPct: 90.0,
        ),
      // 3 jours printaniers : nuits claires froides (-4°C) + journées ensoleillées (+3°C)
      for (var d = 0; d < 3; d++)
        for (var h = 0; h < 24; h++)
          WeatherHour(
            timeUtc: t0.add(Duration(hours: 24 + d * 24 + h)),
            modelElevationM: 2200.0,
            temperatureC: (h >= 9 && h <= 16) ? 3.0 : -4.0,
            relativeHumidityPct: 55.0,
            precipitationMm: 0.0,
            rainMm: 0.0,
            snowfallCm: 0.0,
            freezingLevelM: (h >= 9 && h <= 16) ? 2700.0 : 1600.0,
            windSpeedKmh: 6.0,
            windDirectionDeg: 180.0,
            directRadiationWm2: (h >= 9 && h <= 16) ? 620.0 : 0.0,
            diffuseRadiationWm2: (h >= 9 && h <= 16) ? 100.0 : 0.0,
            cloudCoverPct: 5.0,
          ),
      // 4e matinée : décaillage printanier doux sous ciel clair (+1.5°C, fort soleil)
      for (var h = 0; h < 12; h++)
        WeatherHour(
          timeUtc: t0.add(Duration(hours: 24 + 72 + h)),
          modelElevationM: 2200.0,
          temperatureC: h >= 8 ? 1.5 : -4.0,
          relativeHumidityPct: 55.0,
          precipitationMm: 0.0,
          rainMm: 0.0,
          snowfallCm: 0.0,
          freezingLevelM: h >= 8 ? 2450.0 : 1600.0,
          windSpeedKmh: 5.0,
          windDirectionDeg: 180.0,
          directRadiationWm2: h >= 8 ? 550.0 : 0.0,
          diffuseRadiationWm2: h >= 8 ? 90.0 : 0.0,
          cloudCoverPct: 5.0,
        ),
    ];

    final report = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: 'alpes',
        lat: 45.1,
        lng: 6.1,
        elevationM: 2200.0,
        slopeDeg: 30.0,
        aspectDeg: 180.0,
        hours: hours,
        targetTimeUtc: hours.last.timeUtc,
      ),
    );

    expect(report.meltFreezeCycles, greaterThanOrEqualTo(2));
    expect(report.finalProfile.surfaceTempC, closeTo(0.0, 0.05));
    expect(
      report.finalProfile.quality,
      anyOf(SnowQuality.springCorn, SnowQuality.wet),
    );
  });

  test('V3.1: inversion thermique préserve le gradient négatif et >50° respecte enableSlopeHolding',
      () {
    final t0 = DateTime.utc(2026, 1, 15, 3);
    // Vallée à 1000 m à -4 °C avec iso-0 °C en altitude à 2200 m -> inversion (-3.3 °C/km)
    final invHours = <WeatherHour>[
      WeatherHour(
        timeUtc: t0,
        modelElevationM: 1000.0,
        temperatureC: -4.0,
        relativeHumidityPct: 80.0,
        precipitationMm: 0.0,
        rainMm: 0.0,
        snowfallCm: 0.0,
        freezingLevelM: 2200.0,
        windSpeedKmh: 5.0,
        windDirectionDeg: 0.0,
        directRadiationWm2: 0.0,
        diffuseRadiationWm2: 0.0,
        cloudCoverPct: 10.0,
      ),
    ];
    final lowReport = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: 'inv',
        lat: 45.1,
        lng: 6.1,
        elevationM: 1000.0,
        slopeDeg: 10.0,
        aspectDeg: 0.0,
        hours: invHours,
        targetTimeUtc: t0,
      ),
    );
    final highReport = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: 'inv',
        lat: 45.1,
        lng: 6.1,
        elevationM: 2000.0,
        slopeDeg: 10.0,
        aspectDeg: 0.0,
        hours: invHours,
        targetTimeUtc: t0,
      ),
    );
    expect(highReport.lastAirTempC, greaterThan(lowReport.lastAirTempC));

    // Vérifie que enableSlopeHolding: false n'atténue pas les pentes > 50°.
    final snowHours = <WeatherHour>[
      for (var i = 0; i < 10; i++)
        WeatherHour(
          timeUtc: t0.add(Duration(hours: i)),
          modelElevationM: 2000.0,
          temperatureC: -5.0,
          relativeHumidityPct: 85.0,
          precipitationMm: 4.0,
          rainMm: 0.0,
          snowfallCm: 0.0,
          freezingLevelM: 1200.0,
          windSpeedKmh: 5.0,
          windDirectionDeg: 0.0,
          directRadiationWm2: 0.0,
          diffuseRadiationWm2: 0.0,
          cloudCoverPct: 90.0,
        ),
    ];
    final tableNoHold = SnowAlgorithm.simulate(
      SnowSimulationInput(
        sectorKey: 'steep',
        centerLat: 45.1,
        centerLng: 6.1,
        hours: snowHours,
        targetTimeUtc: snowHours.last.timeUtc,
        config: const SnowAlgorithmConfig(enableSlopeHolding: false),
      ),
    );
    final at50 = tableNoHold.lookup(elevationM: 2000.0, slopeDeg: 50.0, aspectDeg: 0.0);
    final at60 = tableNoHold.lookup(elevationM: 2000.0, slopeDeg: 60.0, aspectDeg: 0.0);
    expect(at60.depthCm, closeTo(at50.depthCm, 0.5));
  });

  test('V4: parseurs BERA XML, Nivôse DPObs v2 et masque d\'horizon DEM 360°', () {
    const sampleXml = '''
<BULLETINS_NEIGE_AVALANCHE DATEBULLETIN="2026-02-15T16:00:00">
  <CARTOUCHERISQUE>
    <RISQUE RISQUEMAXI="3" RISQUE1="2" RISQUE2="3" ALTITUDE="2200" COMMENTAIRE="Au-dessus de 2200m"/>
    <PENTE N="true" NE="true" E="false" SE="false" S="false" SW="false" W="false" NW="true"/>
  </CARTOUCHERISQUE>
  <STABILITE><TEXTE>Plaques à vent en versants Nord.</TEXTE></STABILITE>
  <QUALITE><TEXTE>Poudre récente en altitude.</TEXTE></QUALITE>
</BULLETINS_NEIGE_AVALANCHE>
''';
    final bera = BeraBulletin.parseXml(
      sampleXml,
      massifId: 8,
      massifName: 'Belledonne',
    );
    expect(bera, isNotNull);
    expect(bera?.riskMax, 3);
    expect(bera?.altitudeLimitM, 2200);
    expect(bera?.dangerousAspects, <String>['N', 'NE', 'NO']);
    expect(bera?.stabilitySummary, contains('Plaques'));

    final depthCm = MeteoFranceService.parseNivoseDepthCm(
      '[{"date":"2026-02-15T12:00:00Z","ht_neige":1.85}]',
    );
    expect(depthCm, closeTo(185.0, 0.1));

    // Grille 64x64 avec une haute barre rocheuse au Sud (+800 m) -> ombre portée.
    const size = 64;
    final grid = Float32List(size * size);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        grid[y * size + x] = y > 40 ? 2800.0 : 2000.0;
      }
    }
    final horizon = DemHorizonUtils.computeFromGrid(
      grid: grid,
      gridSize: size,
      originPx: 32,
      originPy: 32,
      cellSizeM: 30.0,
      maxSteps: 28,
    );
    expect(horizon.skyViewFactor, lessThan(0.95));
    // Soleil bas au Sud (180°, élévation 15°) bloqué par la barre à +800 m.
    final unshadedRad = SnowAlgorithm.effectiveSlopeRadiationWm2(
      utcTime: DateTime.utc(2026, 1, 15, 12, 0),
      latDeg: 45.2,
      lngDeg: 6.1,
      slopeDeg: 10.0,
      aspectDeg: 180.0,
      directHorizontalWm2: 500.0,
      diffuseWm2: 80.0,
    );
    final shadedRad = SnowAlgorithm.effectiveSlopeRadiationWm2(
      utcTime: DateTime.utc(2026, 1, 15, 12, 0),
      latDeg: 45.2,
      lngDeg: 6.1,
      slopeDeg: 10.0,
      aspectDeg: 180.0,
      directHorizontalWm2: 500.0,
      diffuseWm2: 80.0,
      horizon: horizon,
    );
    expect(shadedRad, lessThan(unshadedRad * 0.4));
  });
}
