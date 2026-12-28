// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'snow_benchmark_harness.dart';

const List<String> _recentFixtures = <String>[
  'test/fixtures/snow_benchmark/om2025_alpe_huez_1860.json.gz',
  'test/fixtures/snow_benchmark/om2025_deux_alpes_2550.json.gz',
  'test/fixtures/snow_benchmark/om2025_la_rosiere_1867.json.gz',
  'test/fixtures/snow_benchmark/om2025_val_thorens_2283.json.gz',
];

final class _RecentObs {
  const _RecentObs({
    required this.timeUtc,
    required this.depthCm,
    this.tsurfC,
    this.tairC,
    this.windKmh,
    this.esneige,
  });

  final DateTime timeUtc;
  final double depthCm;
  final double? tsurfC;
  final double? tairC;
  final double? windKmh;
  final String? esneige;
}

final class _RecentStation {
  const _RecentStation({
    required this.id,
    required this.siteName,
    required this.lat,
    required this.lng,
    required this.elevationM,
    required this.modelElevationM,
    required this.fullHours,
    required this.legacyHours,
    required this.obs,
  });

  final String id;
  final String siteName;
  final double lat;
  final double lng;
  final double elevationM;
  final double modelElevationM;
  final List<WeatherHour> fullHours;
  final List<WeatherHour> legacyHours;
  final List<_RecentObs> obs;

  static _RecentStation load(String path) {
    final gzBytes = File(path).readAsBytesSync();
    final map = jsonDecode(utf8.decode(gzip.decode(gzBytes)))
        as Map<String, dynamic>;
    final modelElev = (map['modelElevationM'] as num).toDouble();
    final rawHours = map['hours'] as List<dynamic>;

    final fullHours = <WeatherHour>[];
    final legacyHours = <WeatherHour>[];

    for (final raw in rawHours) {
      final r = raw as List<dynamic>;
      final t = DateTime.fromMillisecondsSinceEpoch(
        (r[0] as num).toInt() * 1000,
        isUtc: true,
      );
      final tempC = (r[1] as num).toDouble();
      final rh = (r[2] as num).toDouble();
      final precip = (r[3] as num).toDouble();
      final direct = (r[4] as num).toDouble();
      final diffuse = (r[5] as num).toDouble();
      final wind = (r[6] as num).toDouble();
      final windDir = (r[7] as num).toDouble();
      final cloud = (r[8] as num).toDouble();
      final freeze = (r[9] as num).toDouble();
      final clLow = (r[10] as num?)?.toDouble();
      final clMid = (r[11] as num?)?.toDouble();
      final clHigh = (r[12] as num?)?.toDouble();
      final t850 = (r[13] as num?)?.toDouble();
      final t700 = (r[14] as num?)?.toDouble();
      final w800 = (r[15] as num?)?.toDouble();
      final wd800 = (r[16] as num?)?.toDouble();
      final modelDepth = (r[17] as num?)?.toDouble();

      legacyHours.add(
        WeatherHour(
          timeUtc: t,
          temperatureC: tempC,
          freezingLevelM: freeze,
          precipitationMm: precip,
          rainMm: 0.0,
          snowfallCm: 0.0,
          directRadiationWm2: direct,
          diffuseRadiationWm2: diffuse,
          windSpeedKmh: wind,
          windDirectionDeg: windDir,
          cloudCoverPct: cloud,
          modelElevationM: modelElev,
          relativeHumidityPct: rh,
        ),
      );
      fullHours.add(
        WeatherHour(
          timeUtc: t,
          temperatureC: tempC,
          freezingLevelM: freeze,
          precipitationMm: precip,
          rainMm: 0.0,
          snowfallCm: 0.0,
          directRadiationWm2: direct,
          diffuseRadiationWm2: diffuse,
          windSpeedKmh: wind,
          windDirectionDeg: windDir,
          cloudCoverPct: cloud,
          modelElevationM: modelElev,
          relativeHumidityPct: rh,
          modelSnowDepthCm: modelDepth,
          cloudCoverLowPct: clLow,
          cloudCoverMidPct: clMid,
          cloudCoverHighPct: clHigh,
          temp850hPaC: t850,
          temp700hPaC: t700,
          windSpeed800hPaKmh: w800,
          windDir800hPaDeg: wd800,
        ),
      );
    }

    final rawObs = map['obs'] as List<dynamic>;
    final obs = rawObs.map((e) {
      final m = e as Map<String, dynamic>;
      return _RecentObs(
        timeUtc: DateTime.fromMillisecondsSinceEpoch(
          (m['t'] as num).toInt() * 1000,
          isUtc: true,
        ),
        depthCm: (m['hs'] as num).toDouble(),
        tsurfC: (m['tsurf'] as num?)?.toDouble(),
        tairC: (m['tair'] as num?)?.toDouble(),
        windKmh: (m['wind'] as num?)?.toDouble(),
        esneige: m['esneige'] as String?,
      );
    }).toList(growable: false);

    return _RecentStation(
      id: map['id'] as String,
      siteName: map['siteName'] as String,
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      elevationM: (map['elevationM'] as num).toDouble(),
      modelElevationM: modelElev,
      fullHours: fullHours,
      legacyHours: legacyHours,
      obs: obs,
    );
  }
}

/// Benchmark A/B sur hiver réel 2025-2026 (Open-Meteo + Météo-France Open Data) :
/// mesure l'impact réel des nouvelles variables (cloud_cover_low/mid/high,
/// 850/700/800 hPa et recalage PAVA) sur 4 stations alpines françaises.
void main() {
  test('Benchmark A/B 2025-2026 : Ancien vs Nouveau Open-Meteo + PAVA (4 stations Alpes FR)', () {
    final stations = _recentFixtures.map(_RecentStation.load).toList(growable: false);

    final depthLegacy = RegressionMetrics();
    final depthNewPure = RegressionMetrics();
    final depthNewCal = RegressionMetrics();
    final tairLegacy = RegressionMetrics();
    final tairNew = RegressionMetrics();
    final tsurfLegacy = RegressionMetrics();
    final tsurfNew = RegressionMetrics();
    var qTotal = 0;
    var qLegacyOk = 0;
    var qNewOk = 0;

    List<SnowQuality>? mapEsneige(String? code, double depthCm) {
      if (code == null || code.isEmpty) return null;
      if (depthCm < 5.0) return const <SnowQuality>[SnowQuality.bare];
      return switch (code) {
        '0' => const <SnowQuality>[SnowQuality.powder, SnowQuality.settled],
        '1' => const <SnowQuality>[SnowQuality.wet, SnowQuality.powder],
        '2' => const <SnowQuality>[SnowQuality.wet],
        '3' => const <SnowQuality>[
            SnowQuality.settled,
            SnowQuality.windPacked,
            SnowQuality.hardFrozen,
          ],
        '4' => const <SnowQuality>[SnowQuality.settled, SnowQuality.powder],
        '5' => const <SnowQuality>[SnowQuality.wet, SnowQuality.springCorn],
        '6' => const <SnowQuality>[SnowQuality.wet],
        '7' => const <SnowQuality>[SnowQuality.crust, SnowQuality.hardFrozen],
        '8' => const <SnowQuality>[SnowQuality.hardFrozen, SnowQuality.crust],
        _ => null,
      };
    }

    const pureCfg = SnowAlgorithmConfig(enableAnchorCalibration: false);
    const calCfg = SnowAlgorithmConfig.defaults;

    debugPrint('\n=== CIME — Benchmark A/B Réel 2025-2026 (Open-Meteo + Météo-France) ===');
    debugPrint(
      '${'Station'.padRight(26)} | ${'Ancien RMSE'.padRight(11)} | '
      '${'Nouveau Pur'.padRight(11)} | ${'Nouveau+Cal'.padRight(11)} | '
      '${'Tair MAE A→B'.padRight(14)} | Tsurf MAE A→B',
    );
    debugPrint('-' * 98);

    for (final st in stations) {
      final stLeg = RegressionMetrics();
      final stNew = RegressionMetrics();
      final stCal = RegressionMetrics();
      final stTairA = RegressionMetrics();
      final stTairB = RegressionMetrics();
      final stTsA = RegressionMetrics();
      final stTsB = RegressionMetrics();

      // Échantillonnage régulier (~25 points par station sur tout l'hiver 2025-2026)
      final step = (st.obs.length / 25).ceil().clamp(1, 12);
      for (var i = 0; i < st.obs.length; i += step) {
        final o = st.obs[i];

        final rLegacy = SnowAlgorithm.analyzePoint(
          SnowPointAnalysisInput(
            sectorKey: st.id,
            lat: st.lat,
            lng: st.lng,
            elevationM: st.elevationM,
            slopeDeg: 0.0,
            aspectDeg: 0.0,
            hours: st.legacyHours,
            targetTimeUtc: o.timeUtc,
            config: pureCfg,
          ),
        );
        final rNewPure = SnowAlgorithm.analyzePoint(
          SnowPointAnalysisInput(
            sectorKey: st.id,
            lat: st.lat,
            lng: st.lng,
            elevationM: st.elevationM,
            slopeDeg: 0.0,
            aspectDeg: 0.0,
            hours: st.fullHours,
            targetTimeUtc: o.timeUtc,
            config: pureCfg,
          ),
        );
        final rNewCal = SnowAlgorithm.analyzePoint(
          SnowPointAnalysisInput(
            sectorKey: st.id,
            lat: st.lat,
            lng: st.lng,
            elevationM: st.elevationM,
            slopeDeg: 0.0,
            aspectDeg: 0.0,
            hours: st.fullHours,
            targetTimeUtc: o.timeUtc,
            config: calCfg,
          ),
        );

        stLeg.add(o.depthCm, rLegacy.finalProfile.depthCm);
        stNew.add(o.depthCm, rNewPure.finalProfile.depthCm);
        stCal.add(o.depthCm, rNewCal.finalProfile.depthCm);
        depthLegacy.add(o.depthCm, rLegacy.finalProfile.depthCm);
        depthNewPure.add(o.depthCm, rNewPure.finalProfile.depthCm);
        depthNewCal.add(o.depthCm, rNewCal.finalProfile.depthCm);

        if (o.tairC != null) {
          stTairA.add(o.tairC!, rLegacy.lastAirTempC);
          stTairB.add(o.tairC!, rNewPure.lastAirTempC);
          tairLegacy.add(o.tairC!, rLegacy.lastAirTempC);
          tairNew.add(o.tairC!, rNewPure.lastAirTempC);
        }
        if (o.tsurfC != null && o.depthCm >= 5.0) {
          stTsA.add(o.tsurfC!, rLegacy.finalProfile.surfaceTempC);
          stTsB.add(o.tsurfC!, rNewPure.finalProfile.surfaceTempC);
          tsurfLegacy.add(o.tsurfC!, rLegacy.finalProfile.surfaceTempC);
          tsurfNew.add(o.tsurfC!, rNewPure.finalProfile.surfaceTempC);
        }
        final expectedQ = mapEsneige(o.esneige, o.depthCm);
        if (expectedQ != null) {
          qTotal++;
          if (expectedQ.contains(rLegacy.finalProfile.quality)) qLegacyOk++;
          if (expectedQ.contains(rNewPure.finalProfile.quality)) qNewOk++;
        }
      }

      final tairStr = stTairA.count > 0
          ? '${stTairA.mae.toStringAsFixed(1)}→${stTairB.mae.toStringAsFixed(1)} °C'
          : 'n/a';
      final tsStr = stTsA.count > 0
          ? '${stTsA.mae.toStringAsFixed(1)}→${stTsB.mae.toStringAsFixed(1)} °C'
          : 'n/a';

      debugPrint(
        '${st.id.replaceFirst('om2025_', '').padRight(26)} | '
        '${'${stLeg.rmse.toStringAsFixed(1)} cm'.padRight(11)} | '
        '${'${stNew.rmse.toStringAsFixed(1)} cm'.padRight(11)} | '
        '${'${stCal.rmse.toStringAsFixed(1)} cm'.padRight(11)} | '
        '${tairStr.padRight(14)} | $tsStr',
      );
    }

    debugPrint('-' * 98);
    debugPrint(
      'GLOBAL (${depthLegacy.count} pts) | '
      'Ancien=${depthLegacy.rmse.toStringAsFixed(1)} cm (MAE=${depthLegacy.mae.toStringAsFixed(1)}) | '
      'Nouveau Pur=${depthNewPure.rmse.toStringAsFixed(1)} cm (MAE=${depthNewPure.mae.toStringAsFixed(1)}) | '
      'Nouveau+Cal=${depthNewCal.rmse.toStringAsFixed(1)} cm (MAE=${depthNewCal.mae.toStringAsFixed(1)})',
    );
    if (tairLegacy.count > 0) {
      debugPrint(
        'Température air (${tairLegacy.count} pts) : '
        'Ancien MAE=${tairLegacy.mae.toStringAsFixed(2)} °C → '
        'Nouveau (850/700 hPa) MAE=${tairNew.mae.toStringAsFixed(2)} °C',
      );
    }
    if (tsurfLegacy.count > 0) {
      debugPrint(
        'Température surface neige (${tsurfLegacy.count} pts) : '
        'Ancien MAE=${tsurfLegacy.mae.toStringAsFixed(2)} °C → '
        'Nouveau (nuages L/M/H) MAE=${tsurfNew.mae.toStringAsFixed(2)} °C',
      );
    }
    if (qTotal > 0) {
      debugPrint(
        'Qualité de surface Météo-France ESNEIGE ($qTotal obs réelles 2025-2026) : '
        'Ancien=$qLegacyOk/$qTotal (${(100.0 * qLegacyOk / qTotal).toStringAsFixed(1)} %) → '
        'Nouveau=$qNewOk/$qTotal (${(100.0 * qNewOk / qTotal).toStringAsFixed(1)} %)\n',
      );
    }

    expect(depthLegacy.count, greaterThanOrEqualTo(80));
    // Vérifie que le Nouveau Open-Meteo (Chantier 2) améliore ou égale l'Ancien
    expect(depthNewPure.rmse, lessThanOrEqualTo(depthLegacy.rmse));
    expect(tsurfNew.mae, lessThanOrEqualTo(tsurfLegacy.mae + 0.05));
    expect(qNewOk, greaterThanOrEqualTo(qLegacyOk));
    expect(100.0 * qNewOk / qTotal, greaterThanOrEqualTo(60.0));
  });
}
