// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/utils/dem_horizon_utils.dart';
import 'snow_benchmark_harness.dart';

const List<String> _fixturePaths = <String>[
  'test/fixtures/snow_benchmark/cdp_2005_2006.json.gz',
  'test/fixtures/snow_benchmark/cdp_2007_2008.json.gz',
  'test/fixtures/snow_benchmark/cdp_2009_2010.json.gz',
  'test/fixtures/snow_benchmark/wfj_2007_2008.json.gz',
  'test/fixtures/snow_benchmark/wfj_2009_2010.json.gz',
  'test/fixtures/snow_benchmark/wfj_2011_2012.json.gz',
];

/// Benchmark scientifique multi-saisons sur données réelles instrumentées :
/// - Col de Porte (1325 m, Chartreuse, FR — Morin et al. 2012, CC-BY-3.0)
/// - Weissfluhjoch (2540 m, Davos, CH — SLF / Wever et al., ODbL 1.0)
void main() {
  late List<SnowBenchmarkSeason> seasons;

  setUpAll(() {
    seasons = _fixturePaths
        .map(SnowBenchmarkSeason.loadFromFile)
        .toList(growable: false);
  });

  test('Benchmark physique continu (6 hivers réels CDP + WFJ, sans ancres)', () {
    final globalDepth = RegressionMetrics();
    final globalSwe = RegressionMetrics();
    final globalTsurf = RegressionMetrics();
    final globalAlb = RegressionMetrics();

    debugPrint('\n=== CIME SnowAlgorithm V4 — Benchmark Physique Réel (6 saisons) ===');
    debugPrint(
      '${'Saison'.padRight(16)} | ${'Depth RMSE'.padRight(11)} | '
      '${'Depth Biais'.padRight(11)} | ${'R²'.padRight(6)} | '
      '${'SWE RMSE'.padRight(10)} | ${'Tsurf MAE'.padRight(10)} | Alb MAE',
    );
    debugPrint('-' * 88);

    for (final s in seasons) {
      final depthM = RegressionMetrics();
      final sweM = RegressionMetrics();
      final tsurfM = RegressionMetrics();
      final albM = RegressionMetrics();

      // Échantillonnage tous les 7 jours sur la saison complète (oct -> mai/juin)
      for (var i = 0; i < s.dailyObs.length; i += 7) {
        final obs = s.dailyObs[i];
        final report = SnowAlgorithm.analyzePoint(
          SnowPointAnalysisInput(
            sectorKey: s.id,
            lat: s.lat,
            lng: s.lng,
            elevationM: s.elevationM,
            slopeDeg: s.slopeDeg,
            aspectDeg: s.aspectDeg,
            hours: s.hours,
            targetTimeUtc: obs.timeUtc,
            config: SnowAlgorithmConfig.defaults,
          ),
        );

        depthM.add(obs.depthCm, report.finalProfile.depthCm);
        globalDepth.add(obs.depthCm, report.finalProfile.depthCm);

        if (obs.sweMm != null) {
          sweM.add(obs.sweMm!, report.finalProfile.sweMm);
          globalSwe.add(obs.sweMm!, report.finalProfile.sweMm);
        }
        if (obs.surfaceTempC != null && obs.depthCm >= 5.0) {
          tsurfM.add(obs.surfaceTempC!, report.finalProfile.surfaceTempC);
          globalTsurf.add(obs.surfaceTempC!, report.finalProfile.surfaceTempC);
        }
        if (obs.albedo != null && obs.depthCm >= 10.0) {
          albM.add(obs.albedo!, report.albedo);
          globalAlb.add(obs.albedo!, report.albedo);
        }
      }

      debugPrint(
        '${s.id.padRight(16)} | '
        '${'${depthM.rmse.toStringAsFixed(1)} cm'.padRight(11)} | '
        '${'${depthM.bias >= 0 ? '+' : ''}${depthM.bias.toStringAsFixed(1)} cm'.padRight(11)} | '
        '${depthM.rSquared.toStringAsFixed(2).padRight(6)} | '
        '${sweM.count > 0 ? '${sweM.rmse.toStringAsFixed(0)} mm'.padRight(10) : 'n/a'.padRight(10)} | '
        '${tsurfM.count > 0 ? '${tsurfM.mae.toStringAsFixed(1)} °C'.padRight(10) : 'n/a'.padRight(10)} | '
        '${albM.count > 0 ? albM.mae.toStringAsFixed(2) : 'n/a'}',
      );
    }

    debugPrint('-' * 88);
    debugPrint(
      'GLOBAL (${globalDepth.count} pts) | '
      'Depth RMSE=${globalDepth.rmse.toStringAsFixed(1)} cm '
      '(MAE=${globalDepth.mae.toStringAsFixed(1)} cm, '
      'Biais=${globalDepth.bias.toStringAsFixed(1)} cm, '
      'R²=${globalDepth.rSquared.toStringAsFixed(3)}) | '
      'SWE RMSE=${globalSwe.rmse.toStringAsFixed(0)} mm (n=${globalSwe.count}) | '
      'Tsurf MAE=${globalTsurf.mae.toStringAsFixed(1)} °C (n=${globalTsurf.count}) | '
      'Alb MAE=${globalAlb.mae.toStringAsFixed(3)} (n=${globalAlb.count})\n',
    );

    // Garde-fous de non-régression scientifique (physique pure sans ancres, V4 calibré)
    expect(globalDepth.rSquared, greaterThan(0.80));
    expect(globalDepth.rmse, lessThan(45.0));
    expect(globalTsurf.mae, lessThan(2.5));
    expect(globalAlb.mae, lessThan(0.15));
  });

  test('Benchmark qualité de surface sur 117 sondages manuels ICSSG (CDP + WFJ)', () {
    var totalPits = 0;
    var strictMatches = 0;
    var compatibleMatches = 0;
    final confusion = <SnowQuality, Map<SnowQuality, int>>{};

    for (final s in seasons) {
      var siteStrict = 0;
      var siteCompat = 0;

      for (final pit in s.profiles) {
        final report = SnowAlgorithm.analyzePoint(
          SnowPointAnalysisInput(
            sectorKey: s.id,
            lat: s.lat,
            lng: s.lng,
            elevationM: s.elevationM,
            slopeDeg: s.slopeDeg,
            aspectDeg: s.aspectDeg,
            hours: s.hours,
            targetTimeUtc: pit.timeUtc,
            config: SnowAlgorithmConfig.defaults,
          ),
        );
        final pred = report.finalProfile.quality;
        totalPits++;
        if (pred == pit.primaryQuality) {
          strictMatches++;
          siteStrict++;
        }
        if (pit.acceptedQualities.contains(pred)) {
          compatibleMatches++;
          siteCompat++;
        }
        final row = confusion.putIfAbsent(
          pit.primaryQuality,
          () => <SnowQuality, int>{},
        );
        row[pred] = (row[pred] ?? 0) + 1;
      }

      final n = s.profiles.length;
      debugPrint(
        'Sondages ${s.id.padRight(14)} : '
        'strict=$siteStrict/$n (${(100.0 * siteStrict / n).toStringAsFixed(0)}%), '
        'compatible=$siteCompat/$n (${(100.0 * siteCompat / n).toStringAsFixed(0)}%)',
      );
    }

    final strictPct = 100.0 * strictMatches / totalPits;
    final compatPct = 100.0 * compatibleMatches / totalPits;
    debugPrint(
      '\nTOTAL ICSSG ($totalPits sondages réels) : '
      'strict=$strictMatches/$totalPits (${strictPct.toStringAsFixed(1)} %), '
      'compatible=$compatibleMatches/$totalPits (${compatPct.toStringAsFixed(1)} %)',
    );
    debugPrint('Matrice de confusion (ligne=observé primaire -> colonnes=prédit) :');
    for (final obsQ in SnowQuality.values) {
      final row = confusion[obsQ];
      if (row == null || row.isEmpty) continue;
      final summary = row.entries
          .map((e) => '${e.key.name}:${e.value}')
          .join(', ');
      debugPrint('  ${obsQ.name.padRight(12)} -> $summary');
    }

    expect(totalPits, greaterThanOrEqualTo(100));
    expect(compatPct, greaterThanOrEqualTo(52.0));
  });

  test('Cohérence physique pentes/expositions et recalage PAVA sur hivers réels', () {
    // 1. Différenciation Nord vs Sud au printemps sur Col de Porte 2009-2010
    final cdp = seasons.firstWhere((s) => s.id == 'cdp_2009_2010');
    final springTime = DateTime.utc(2010, 4, 5, 13, 0);

    final north30 = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: cdp.id,
        lat: cdp.lat,
        lng: cdp.lng,
        elevationM: cdp.elevationM,
        slopeDeg: 30.0,
        aspectDeg: 0.0,
        hours: cdp.hours,
        targetTimeUtc: springTime,
      ),
    );
    final south30 = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: cdp.id,
        lat: cdp.lat,
        lng: cdp.lng,
        elevationM: cdp.elevationM,
        slopeDeg: 30.0,
        aspectDeg: 180.0,
        hours: cdp.hours,
        targetTimeUtc: springTime,
      ),
    );
    final steep65 = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: cdp.id,
        lat: cdp.lat,
        lng: cdp.lng,
        elevationM: cdp.elevationM,
        slopeDeg: 65.0,
        aspectDeg: 0.0,
        hours: cdp.hours,
        targetTimeUtc: springTime,
      ),
    );

    expect(
      north30.finalProfile.depthCm,
      greaterThan(south30.finalProfile.depthCm),
      reason: 'Au printemps, la face Nord 30° doit conserver plus de neige que la face Sud 30°',
    );
    expect(
      south30.totalSolarMeltMm,
      greaterThan(north30.totalSolarMeltMm),
      reason: 'La face Sud doit cumuler davantage de fonte solaire que la face Nord',
    );
    expect(steep65.finalProfile.quality, SnowQuality.bare);

    // 2. Recalage PAVA sur ancre réelle (Weissfluhjoch 2011-2012, pic hivernal)
    final wfj = seasons.firstWhere((s) => s.id == 'wfj_2011_2012');
    final peakObs = wfj.dailyObs.reduce((a, b) => a.depthCm >= b.depthCm ? a : b);
    final rawReport = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: wfj.id,
        lat: wfj.lat,
        lng: wfj.lng,
        elevationM: wfj.elevationM,
        slopeDeg: 0.0,
        aspectDeg: 0.0,
        hours: wfj.hours,
        targetTimeUtc: peakObs.timeUtc,
      ),
    );
    final calReport = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: wfj.id,
        lat: wfj.lat,
        lng: wfj.lng,
        elevationM: wfj.elevationM,
        slopeDeg: 0.0,
        aspectDeg: 0.0,
        hours: wfj.hours,
        anchors: <SnowAnchorPoint>[
          SnowAnchorPoint(elevationM: wfj.elevationM, depthCm: peakObs.depthCm),
        ],
        targetTimeUtc: peakObs.timeUtc,
      ),
    );

    final rawErr = (rawReport.finalProfile.depthCm - peakObs.depthCm).abs();
    final calErr = (calReport.finalProfile.depthCm - peakObs.depthCm).abs();
    debugPrint(
      'WFJ pic ${peakObs.depthCm.round()} cm : '
      'brut=${rawReport.finalProfile.depthCm.round()} cm (err=${rawErr.toStringAsFixed(1)}), '
      'calibré PAVA=${calReport.finalProfile.depthCm.round()} cm (err=${calErr.toStringAsFixed(1)})',
    );
    expect(calErr, lessThanOrEqualTo(rawErr + 1.0));
    expect(calErr, lessThan(15.0));

    // 3. Dégradation solaire de la poudre (face Nord froide > face Sud ensoleillée)
    final midWinterSun = DateTime.utc(2012, 2, 18, 15, 0);
    final wfjNorth = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: wfj.id,
        lat: wfj.lat,
        lng: wfj.lng,
        elevationM: wfj.elevationM,
        slopeDeg: 30.0,
        aspectDeg: 0.0,
        hours: wfj.hours,
        targetTimeUtc: midWinterSun,
      ),
    );
    final wfjSouth = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: wfj.id,
        lat: wfj.lat,
        lng: wfj.lng,
        elevationM: wfj.elevationM,
        slopeDeg: 30.0,
        aspectDeg: 180.0,
        hours: wfj.hours,
        targetTimeUtc: midWinterSun,
      ),
    );
    expect(
      wfjNorth.finalProfile.recentSnowCm,
      greaterThanOrEqualTo(wfjSouth.finalProfile.recentSnowCm),
      reason: 'La poudre fraîche doit se conserver plus longtemps en face Nord qu\'en face Sud',
    );

    // 4. Indice topographique de vent (TPI MNT : crête exposée > combe abritée)
    const size = 64;
    final ridgeGrid = Float32List(size * size);
    final bowlGrid = Float32List(size * size);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final dist = ((x - 32) * (x - 32) + (y - 32) * (y - 32));
        ridgeGrid[y * size + x] = 2500.0 - dist * 0.25;
        bowlGrid[y * size + x] = 2400.0 + dist * 0.25;
      }
    }
    final ridgeHorizon = DemHorizonUtils.computeFromGrid(
      grid: ridgeGrid,
      gridSize: size,
      originPx: 32,
      originPy: 32,
      cellSizeM: 15.0,
    );
    final bowlHorizon = DemHorizonUtils.computeFromGrid(
      grid: bowlGrid,
      gridSize: size,
      originPx: 32,
      originPy: 32,
      cellSizeM: 15.0,
    );
    expect(ridgeHorizon.tpiM, greaterThan(20.0));
    expect(bowlHorizon.tpiM, lessThan(-20.0));
    expect(
      ridgeHorizon.windExposureFactor,
      greaterThan(bowlHorizon.windExposureFactor + 0.4),
    );
  });

  test('Priorité 3 : Assimilation Nivôse (T°, delta 24h) et croisement BERA', () {
    // 1. Parseur JSON DPObs v2 (hauteur, T° Kelvin -> °C, vent m/s -> km/h, delta 24h)
    const sampleJson = '['
        '{"ht_neige": 1.10, "t": 268.15, "ff": 4.0},'
        '{"ht_neige": 1.12, "t": 268.65, "ff": 4.5},'
        '{"ht_neige": 1.15, "t": 269.15, "ff": 5.0},'
        '{"ht_neige": 1.18, "t": 269.65, "ff": 5.5},'
        '{"ht_neige": 1.22, "t": 270.15, "ff": 6.0},'
        '{"ht_neige": 1.28, "t": 270.15, "ff": 5.0}'
        ']';
    final obs = MeteoFranceService.parseNivoseObservation(
      sampleJson,
      elevationM: 2200.0,
    );
    expect(obs, isNotNull);
    expect(obs!.depthCm, closeTo(128.0, 0.1));
    expect(obs.airTempC, closeTo(-3.0, 0.1));
    expect(obs.windSpeedKmh, closeTo(18.0, 0.1));
    expect(obs.depthDelta24hCm, closeTo(18.0, 0.1));

    // 2. Chute fraîche confirmée par Nivôse (+18 cm) mais ratée par le modèle météo
    final wfj = seasons.firstWhere((s) => s.id == 'wfj_2009_2010');
    final dryDate = DateTime.utc(2010, 2, 10, 12, 0);
    final withNivoseDump = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: wfj.id,
        lat: wfj.lat,
        lng: wfj.lng,
        elevationM: wfj.elevationM,
        slopeDeg: 25.0,
        aspectDeg: 0.0,
        hours: wfj.hours,
        anchors: <SnowAnchorPoint>[
          SnowAnchorPoint(
            elevationM: wfj.elevationM,
            depthCm: 160.0,
            airTempC: -8.0,
            depthDelta24hCm: 18.0,
          ),
        ],
        bera: BeraBulletin(
          massifId: 12,
          massifName: 'Vanoise',
          publishedAtUtc: dryDate,
          riskMax: 3,
          riskLow: 2,
          riskHigh: 3,
          snowpackSummary: 'Neige fraîche poudreuse froide au-dessus de 1800 m.',
        ),
        targetTimeUtc: dryDate,
      ),
    );
    expect(withNivoseDump.finalProfile.quality, SnowQuality.powder);
    expect(
      withNivoseDump.beraQualityCrossCheck,
      contains('Concordant avec le BERA'),
    );

    // 3. Parsing BERA XML <ENNEIGEMENT> (Nord/Sud) + <NEIGEFRAICHE>
    const sampleBeraXml = '''
<BULLETINS_NEIGE_AVALANCHE DATEBULLETIN="2026-02-15T16:00:00">
  <RISQUE RISQUEMAXI="3" RISQUE1="2" RISQUE2="3" ALTITUDE="2000" COMMENTAIRE="Risque marqué"/>
  <PENTE N="true" NE="true" E="false" SE="false" S="false" SW="false" W="false" NW="true"/>
  <QUALITE>Poudre fraîche en Nord, croûtée en Sud.</QUALITE>
  <ENNEIGEMENT>
    <NIVEAU ALTI="1500" N="65" S="20"/>
    <NIVEAU ALTI="2000" N="145" S="90"/>
    <NIVEAU ALTI="2500" N="220" S="155"/>
  </ENNEIGEMENT>
  <NEIGEFRAICHE>
    <NEIGE24H DATE="2026-02-15" SS241="16"/>
  </NEIGEFRAICHE>
</BULLETINS_NEIGE_AVALANCHE>
''';
    final parsedBera = BeraBulletin.parseXml(
      sampleBeraXml,
      massifId: 10,
      massifName: 'Vanoise',
    );
    expect(parsedBera, isNotNull);
    expect(parsedBera!.snowLevels.length, 3);
    expect(parsedBera.recentFreshSnow24hCm, closeTo(16.0, 0.1));
    final northAnchors = parsedBera.anchorsForAspect(0.0);
    final southAnchors = parsedBera.anchorsForAspect(180.0);
    expect(northAnchors[1].depthCm, closeTo(145.0, 0.1));
    expect(southAnchors[1].depthCm, closeTo(90.0, 0.1));
  });

  test('Chantier 2 : Nuages bas vs cirrus (regel nocturne) & niveaux 850/700/800 hPa', () {
    final t0 = DateTime.utc(2026, 3, 20, 0);
    WeatherHour mk(
      int h, {
      required double tempC,
      double precipMm = 0.0,
      double? cloudLow,
      double? cloudHigh,
      double? t850,
      double? t700,
      double? wind800,
    }) =>
        WeatherHour(
          timeUtc: t0.add(Duration(hours: h)),
          temperatureC: tempC,
          freezingLevelM: 2000.0 + tempC / 0.0065,
          precipitationMm: precipMm,
          rainMm: 0.0,
          snowfallCm: 0.0,
          directRadiationWm2: 0.0,
          diffuseRadiationWm2: 0.0,
          windSpeedKmh: 6.0,
          windDirectionDeg: 270.0,
          cloudCoverPct: 90.0,
          modelElevationM: 2000.0,
          relativeHumidityPct: 70.0,
          cloudCoverLowPct: cloudLow,
          cloudCoverMidPct: 0.0,
          cloudCoverHighPct: cloudHigh,
          temp850hPaC: t850,
          temp700hPaC: t700,
          windSpeed800hPaKmh: wind800,
        );

    // Vérifie la pondération IR : stratus bas (90 %) bloque, cirrus haut (90 %) laisse regeler.
    final stratusH = mk(0, tempC: 0.5, cloudLow: 90.0, cloudHigh: 0.0);
    final cirrusH = mk(0, tempC: 0.5, cloudLow: 0.0, cloudHigh: 90.0);
    expect(stratusH.effectiveIrCloudPct, closeTo(90.0, 0.1));
    expect(cirrusH.effectiveIrCloudPct, closeTo(22.5, 0.1));

    // Vérifie le gradient thermique 850/700 hPa en inversion (-2 °C à 1500 m, +2 °C à 3000 m).
    final invH = mk(0, tempC: -2.0, t850: -2.0, t700: 2.0);
    expect(invH.upperAirLapsePerM, isNotNull);
    expect(invH.upperAirLapsePerM!, lessThan(0.0));

    // Simulation : sous cirrus hauts la nuit à +0.4 °C, la surface regèle mieux que sous stratus bas.
    List<WeatherHour> buildNight({required bool isCirrus}) => <WeatherHour>[
          for (var i = 0; i < 12; i++) mk(i, tempC: -3.0, precipMm: 3.0),
          for (var i = 12; i < 18; i++)
            WeatherHour(
              timeUtc: t0.add(Duration(hours: i)),
              temperatureC: 6.0,
              freezingLevelM: 2900.0,
              precipitationMm: 0.0,
              rainMm: 0.0,
              snowfallCm: 0.0,
              directRadiationWm2: 550.0,
              diffuseRadiationWm2: 100.0,
              windSpeedKmh: 6.0,
              windDirectionDeg: 270.0,
              cloudCoverPct: 5.0,
              modelElevationM: 2000.0,
              relativeHumidityPct: 65.0,
              cloudCoverLowPct: 0.0,
              cloudCoverMidPct: 0.0,
              cloudCoverHighPct: 5.0,
            ),
          for (var i = 18; i < 30; i++)
            mk(
              i,
              tempC: 0.4,
              cloudLow: isCirrus ? 0.0 : 95.0,
              cloudHigh: isCirrus ? 95.0 : 0.0,
            ),
        ];

    final rCirrus = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: 'cirrus',
        lat: 45.3,
        lng: 6.1,
        elevationM: 2000.0,
        slopeDeg: 15.0,
        aspectDeg: 180.0,
        hours: buildNight(isCirrus: true),
        targetTimeUtc: t0.add(const Duration(hours: 29)),
      ),
    );
    final rStratus = SnowAlgorithm.analyzePoint(
      SnowPointAnalysisInput(
        sectorKey: 'stratus',
        lat: 45.3,
        lng: 6.1,
        elevationM: 2000.0,
        slopeDeg: 15.0,
        aspectDeg: 180.0,
        hours: buildNight(isCirrus: false),
        targetTimeUtc: t0.add(const Duration(hours: 29)),
      ),
    );
    expect(
      rCirrus.crustStrengthMm,
      greaterThan(rStratus.crustStrengthMm),
      reason: 'Sous cirrus hauts (regel IR actif), la croûte de regel doit être plus forte que sous stratus bas',
    );
  });
}
