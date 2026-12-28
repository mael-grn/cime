// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_route_sample.dart';
import 'package:cime/models/snow_timeline_event.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/snow_algorithm.dart';

/// Benchmark complet de cohérence pour l'historique (J-7..J-1), Aujourd'hui (J0),
/// les prévisions (J+1..J+7) et les profils 3 points (Bas / Milieu / Sommet).
void main() {
  final nowUtc = DateTime.utc(2026, 2, 15, 14, 0);
  const cfg = SnowAlgorithmConfig.defaults;

  /// Reproduit exactement le filtrage/déduplication de `SnowAnalysisPage`.
  List<SnowTimelineEvent> extractUiWindow(SnowAnalysisReport r) {
    final todayLocal = r.computedAtUtc.toLocal();
    final todayDate =
        DateTime(todayLocal.year, todayLocal.month, todayLocal.day);
    final seenDays = <String>{};
    final uniqueWindow = <SnowTimelineEvent>[];
    for (final e in r.timelineEvents) {
      final local = e.dateUtc.toLocal();
      final eventDate = DateTime(local.year, local.month, local.day);
      final dayDiff = eventDate.difference(todayDate).inDays;
      if (dayDiff < -7 || dayDiff > 7) continue;
      final key = '${local.year}-${local.month}-${local.day}';
      if (seenDays.add(key)) {
        uniqueWindow.add(e);
      }
    }
    return uniqueWindow.reversed.toList(growable: false);
  }

  /// Génère une série horaire réaliste de `nowUtc - pastDays` à `nowUtc + futureDays`.
  List<WeatherHour> buildSyntheticSeries({
    int pastDays = 20,
    int futureDays = 8,
    double modelElevM = 1800.0,
    required double Function(int dayOffset, int hourOfDay) tempAtModel,
    required double Function(int dayOffset, int hourOfDay) precipMmAt,
    double Function(int dayOffset, int hourOfDay)? windKmhAt,
    double Function(int dayOffset, int hourOfDay)? directRadAt,
  }) {
    final start = DateTime.utc(
      nowUtc.year,
      nowUtc.month,
      nowUtc.day,
    ).subtract(Duration(days: pastDays));
    final totalHours = (pastDays + futureDays + 1) * 24;
    final hours = <WeatherHour>[];
    final todayUtcMidnight = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);

    for (var i = 0; i < totalHours; i++) {
      final t = start.add(Duration(hours: i));
      final dayOffset = t.difference(todayUtcMidnight).inDays;
      final h = t.hour;
      final temp = tempAtModel(dayOffset, h);
      final precip = precipMmAt(dayOffset, h);
      final isSnow = temp <= 0.5;
      final wind = windKmhAt?.call(dayOffset, h) ?? 12.0;
      final sun = directRadAt?.call(dayOffset, h) ??
          ((h >= 9 && h <= 16)
              ? 420.0 * math.sin(((h - 8) / 9.0) * math.pi)
              : 0.0);

      hours.add(
        WeatherHour(
          timeUtc: t,
          temperatureC: temp,
          freezingLevelM: modelElevM + temp / 0.0065,
          precipitationMm: precip,
          rainMm: isSnow ? 0.0 : precip,
          snowfallCm: isSnow ? precip * 1.0 : 0.0,
          directRadiationWm2: sun,
          diffuseRadiationWm2: sun * 0.25,
          windSpeedKmh: wind,
          windDirectionDeg: 270.0,
          cloudCoverPct: precip > 0.1 ? 90.0 : 20.0,
          modelElevationM: modelElevM,
          relativeHumidityPct: precip > 0.1 ? 92.0 : 60.0,
        ),
      );
    }
    return hours;
  }

  /// Vérifie tous les invariants physiques et UI sur la fenêtre J-7..J+7.
  void assertWindowInvariants(
    String scenarioName,
    SnowAnalysisReport report,
    List<SnowTimelineEvent> window, {
    bool requireFull15Days = true,
  }) {
    final todayLocal = report.computedAtUtc.toLocal();
    final todayDate =
        DateTime(todayLocal.year, todayLocal.month, todayLocal.day);

    if (requireFull15Days) {
      expect(
        window.length,
        15,
        reason: '[$scenarioName] Fenêtre J-7..J+7 doit contenir exactement 15 jours, '
            'reçu ${window.length}',
      );
    }

    for (var i = 0; i < window.length; i++) {
      final e = window[i];
      final local = e.dateUtc.toLocal();
      final d = DateTime(local.year, local.month, local.day);
      final diff = d.difference(todayDate).inDays;

      expect(
        diff,
        inInclusiveRange(-7, 7),
        reason: '[$scenarioName] Jour hors fenêtre [-7..+7]: diff=$diff',
      );

      // 1. Cohérence hauteur <-> Sol nu
      if (e.depthAfterCm >= cfg.bareSnowThresholdCm) {
        expect(
          e.qualityAfter,
          isNot(SnowQuality.bare),
          reason:
              '[$scenarioName] J$diff: ${e.depthAfterCm.toStringAsFixed(1)} cm '
              'ne peut pas être Sol nu !',
        );
      } else {
        expect(
          e.qualityAfter,
          SnowQuality.bare,
          reason:
              '[$scenarioName] J$diff: ${e.depthAfterCm.toStringAsFixed(1)} cm '
              '(< ${cfg.bareSnowThresholdCm}) doit être Sol nu, pas ${e.qualityAfter}',
        );
      }

      // 2. Cohérence Redoux/Pluie <-> Poudre fraîche
      if (e.type == SnowTimelineEventType.meltCycle) {
        expect(
          e.maxTempC ?? e.tempC,
          greaterThan(0.0),
          reason: '[$scenarioName] J$diff: Redoux/fonte à Tmax <= 0°C !',
        );
        expect(
          e.qualityAfter,
          isNot(SnowQuality.powder),
          reason: '[$scenarioName] J$diff: Redoux/fonte + Poudre fraîche !',
        );
      }
      if (e.type == SnowTimelineEventType.rainOnSnow) {
        expect(
          e.qualityAfter,
          isNot(SnowQuality.powder),
          reason: '[$scenarioName] J$diff: Pluie sur neige + Poudre fraîche !',
        );
      }

      // 3. Cohérence Min / Max températures
      expect(
        e.minTempC,
        isNotNull,
        reason: '[$scenarioName] J$diff: minTempC manquant',
      );
      expect(
        e.maxTempC,
        isNotNull,
        reason: '[$scenarioName] J$diff: maxTempC manquant',
      );
      if (e.minTempC != null && e.maxTempC != null) {
        expect(
          e.minTempC!,
          lessThanOrEqualTo(e.maxTempC! + 0.01),
          reason: '[$scenarioName] J$diff: minTempC > maxTempC',
        );
      }

      // 4. Continuité d'un jour au suivant (pas de saut fantôme)
      if (i > 0) {
        final prev = window[i - 1];
        expect(
          (e.depthBeforeCm - prev.depthAfterCm).abs(),
          lessThanOrEqualTo(2.5),
          reason:
              '[$scenarioName] J$diff: discontinuité depthBefore=${e.depthBeforeCm.toStringAsFixed(1)} '
              'vs prev.depthAfter=${prev.depthAfterCm.toStringAsFixed(1)}',
        );
      }

      // 5. Aucune valeur négative ou NaN
      expect(e.depthAfterCm.isFinite && e.depthAfterCm >= 0.0, isTrue);
      expect(e.depthBeforeCm.isFinite && e.depthBeforeCm >= 0.0, isTrue);
      expect(e.windKmh.isFinite && e.windKmh >= 0.0, isTrue);
    }
  }

  group('Benchmark Historique (J-7) + Prévision (J+7) + 3 points', () {
    test('Cas 1 — Basse altitude calibrée à 65 cm puis canicule +10°C (J+1..J+7)', () {
      // Passé très doux (modèle physique brut fond à 0 cm) + futur à +10°C
      final hours = buildSyntheticSeries(
        modelElevM: 1400.0,
        tempAtModel: (day, h) {
          final diurnal = -3.0 * math.cos((h - 14) * math.pi / 12.0);
          return (day <= 0 ? 5.0 : 9.0) + diurnal;
        },
        precipMmAt: (day, h) => 0.0,
      );

      final report = SnowAlgorithm.analyzePoint(
        SnowPointAnalysisInput(
          sectorKey: 'bench_low_warm',
          lat: 45.09,
          lng: 6.07,
          elevationM: 1400.0,
          slopeDeg: 18.0,
          aspectDeg: 180.0,
          hours: hours,
          anchors: const <SnowAnchorPoint>[
            SnowAnchorPoint(elevationM: 1400.0, depthCm: 65.0),
          ],
          targetTimeUtc: nowUtc,
          config: cfg,
        ),
      );

      final window = extractUiWindow(report);
      assertWindowInvariants('Cas 1 Basse alt +10°C', report, window);

      // À +10°C ensoleillé pendant 7 jours, les 65 cm doivent réellement fondre !
      final todayEv = window[7];
      final j7Ev = window[14];
      expect(
        j7Ev.depthAfterCm,
        lessThan(todayEv.depthAfterCm - 15.0),
        reason:
            'Avec +10°C sur 7 jours, 65 cm doit fondre significativement '
            '(aujourd\'hui=${todayEv.depthAfterCm.toStringAsFixed(1)}, '
            'J+7=${j7Ev.depthAfterCm.toStringAsFixed(1)})',
      );
    });

    test('Cas 2 — Haute montagne froide : grosse chute (+35 cm) puis vent fort', () {
      final hours = buildSyntheticSeries(
        modelElevM: 2500.0,
        tempAtModel: (day, h) => -8.0 - 3.0 * math.cos((h - 14) * math.pi / 12.0),
        precipMmAt: (day, h) {
          if (day == -10 || day == -9) return 2.5; // sous-couche
          if (day == 2 || day == 3) return 2.0; // chute J+2 / J+3
          return 0.0;
        },
        windKmhAt: (day, h) => day == 5 ? 55.0 : 12.0,
      );

      final report = SnowAlgorithm.analyzePoint(
        SnowPointAnalysisInput(
          sectorKey: 'bench_high_cold',
          lat: 45.92,
          lng: 6.92,
          elevationM: 2600.0,
          slopeDeg: 28.0,
          aspectDeg: 0.0,
          hours: hours,
          anchors: const <SnowAnchorPoint>[],
          targetTimeUtc: nowUtc,
          config: cfg,
        ),
      );

      final window = extractUiWindow(report);
      assertWindowInvariants('Cas 2 Haute montagne froide', report, window);

      // La chute de J+2/J+3 doit augmenter la hauteur et produire de la poudre
      expect(window[10].depthAfterCm, greaterThan(window[7].depthAfterCm + 15.0));
      expect(window[10].qualityAfter, SnowQuality.powder);
    });

    test('Cas 3 — Pluie sur neige (+4°C, 20 mm) suivie de regel brutal (-10°C)', () {
      final hours = buildSyntheticSeries(
        modelElevM: 1900.0,
        tempAtModel: (day, h) {
          if (day < -2) return -6.0;
          if (day == 1) return 4.5; // pluie sur neige
          if (day >= 2) return -10.0; // regel brutal
          return -3.0;
        },
        precipMmAt: (day, h) {
          if (day == -12 || day == -11) return 3.0; // sous-couche 100+ cm
          if (day == 1 && h >= 8 && h <= 18) return 2.0; // 22 mm de pluie
          return 0.0;
        },
      );

      final report = SnowAlgorithm.analyzePoint(
        SnowPointAnalysisInput(
          sectorKey: 'bench_rain_refreeze',
          lat: 45.10,
          lng: 6.08,
          elevationM: 1900.0,
          slopeDeg: 22.0,
          aspectDeg: 90.0,
          hours: hours,
          anchors: const <SnowAnchorPoint>[],
          targetTimeUtc: nowUtc,
          config: cfg,
        ),
      );

      final window = extractUiWindow(report);
      assertWindowInvariants('Cas 3 Pluie + Regel', report, window);
      expect(window[8].type, SnowTimelineEventType.rainOnSnow);
      expect(window[8].qualityAfter, isNot(SnowQuality.powder));
    });

    test('Cas 4 — Sol nu qui reçoit 25 cm de neige à J+2', () {
      final hours = buildSyntheticSeries(
        modelElevM: 1600.0,
        tempAtModel: (day, h) => day >= 2 ? -5.0 : 4.0,
        precipMmAt: (day, h) => day == 2 ? 1.4 : 0.0,
      );

      final report = SnowAlgorithm.analyzePoint(
        SnowPointAnalysisInput(
          sectorKey: 'bench_bare_to_snow',
          lat: 45.10,
          lng: 6.08,
          elevationM: 1600.0,
          slopeDeg: 15.0,
          aspectDeg: 45.0,
          hours: hours,
          anchors: const <SnowAnchorPoint>[],
          targetTimeUtc: nowUtc,
          config: cfg,
        ),
      );

      final window = extractUiWindow(report);
      assertWindowInvariants('Cas 4 Sol nu -> Neige J+2', report, window);
      expect(window[7].qualityAfter, SnowQuality.bare);
      expect(window[9].depthAfterCm, greaterThan(15.0));
      expect(window[9].qualityAfter, SnowQuality.powder);
    });

    test('Cas 5 — Anticyclone sec 15 jours (aucun trou, aucun bug)', () {
      final hours = buildSyntheticSeries(
        modelElevM: 2200.0,
        tempAtModel: (day, h) => -5.0 - 2.0 * math.cos((h - 14) * math.pi / 12.0),
        precipMmAt: (day, h) => day == -15 ? 3.5 : 0.0,
      );

      final report = SnowAlgorithm.analyzePoint(
        SnowPointAnalysisInput(
          sectorKey: 'bench_quiet',
          lat: 45.10,
          lng: 6.08,
          elevationM: 2200.0,
          slopeDeg: 20.0,
          aspectDeg: 315.0,
          hours: hours,
          anchors: const <SnowAnchorPoint>[],
          targetTimeUtc: nowUtc,
          config: cfg,
        ),
      );

      final window = extractUiWindow(report);
      assertWindowInvariants('Cas 5 Anticyclone sec', report, window);
    });

    test('Cas 6 — Rando 3 points (Bas 1400m / Milieu 2100m / Sommet 2950m) avec Nivoses', () {
      final hours = buildSyntheticSeries(
        modelElevM: 2000.0,
        tempAtModel: (day, h) {
          final diurnal = -3.5 * math.cos((h - 14) * math.pi / 12.0);
          // Redoux progressif de J+1 à J+5 puis chute à J+6
          final trend = day <= 0
              ? -2.0
              : (day <= 5 ? 2.5 : -6.0);
          return trend + diurnal;
        },
        precipMmAt: (day, h) {
          if (day == -14 || day == -13) return 2.8;
          if (day == -4) return 1.5;
          if (day == 6) return 1.8;
          return 0.0;
        },
      );

      const anchors = <SnowAnchorPoint>[
        SnowAnchorPoint(elevationM: 1400.0, depthCm: 55.0),
        SnowAnchorPoint(elevationM: 2100.0, depthCm: 120.0),
        SnowAnchorPoint(elevationM: 2950.0, depthCm: 210.0),
      ];

      final bands = <(String, double, double, double)>[
        ('Bas', 1400.0, 15.0, 180.0),
        ('Milieu', 2100.0, 26.0, 270.0),
        ('Sommet', 2950.0, 32.0, 0.0),
      ];

      final reports = <SnowAnalysisReport>[];
      final windows = <List<SnowTimelineEvent>>[];

      for (final (label, elev, slope, aspect) in bands) {
        final r = SnowAlgorithm.analyzePoint(
          SnowPointAnalysisInput(
            sectorKey: 'bench_3pts',
            lat: 45.09,
            lng: 6.07,
            elevationM: elev,
            slopeDeg: slope,
            aspectDeg: aspect,
            hours: hours,
            anchors: anchors,
            targetTimeUtc: nowUtc,
            config: cfg,
          ),
        );
        final w = extractUiWindow(r);
        assertWindowInvariants('Cas 6 Rando 3pts [$label]', r, w);
        reports.add(r);
        windows.add(w);
      }

      // Cohérence altitudinale : Sommet plus froid que Milieu, plus froid que Bas
      for (var dayIdx = 0; dayIdx < 15; dayIdx++) {
        final lowT = windows[0][dayIdx].maxTempC!;
        final midT = windows[1][dayIdx].maxTempC!;
        final topT = windows[2][dayIdx].maxTempC!;
        expect(
          topT,
          lessThan(midT),
          reason: 'Jour $dayIdx: Sommet ($topT°C) doit être plus froid que Milieu ($midT°C)',
        );
        expect(
          midT,
          lessThan(lowT),
          reason: 'Jour $dayIdx: Milieu ($midT°C) doit être plus froid que Bas ($lowT°C)',
        );
      }

      // Cohérence neige : à Aujourd'hui et J+7, Sommet >= Bas
      expect(
        windows[2][7].depthAfterCm,
        greaterThan(windows[0][7].depthAfterCm),
      );
      expect(
        windows[2][14].depthAfterCm,
        greaterThan(windows[0][14].depthAfterCm),
      );

      // Vérifie SnowRouteSample.fromElevationPoints
      final samples = SnowRouteSample.fromElevationPoints(const []);
      expect(samples, isEmpty);
    });

    test('Cas 7 — Fort recalage (physique ~5 cm vs ancre 120 cm) : zéro saut Aujourd\'hui → Demain', () {
      final hours = buildSyntheticSeries(
        modelElevM: 2000.0,
        tempAtModel: (day, h) => day <= 0 ? 1.0 : -5.0,
        precipMmAt: (day, h) => day == -1 ? 0.4 : 0.0,
      );

      final report = SnowAlgorithm.analyzePoint(
        SnowPointAnalysisInput(
          sectorKey: 'bench_strong_recal',
          lat: 45.9711,
          lng: 6.9556,
          elevationM: 2050.0,
          slopeDeg: 20.0,
          aspectDeg: 0.0,
          hours: hours,
          anchors: const <SnowAnchorPoint>[
            SnowAnchorPoint(elevationM: 2050.0, depthCm: 120.0),
          ],
          targetTimeUtc: nowUtc,
          config: cfg,
        ),
      );

      final window = extractUiWindow(report);
      assertWindowInvariants('Cas 7 Fort recalage continu', report, window);

      final todayEv = window[7];
      final tomorrowEv = window[8];
      final today12 = todayEv.snapshotForHour(12)?.depthCm ?? todayEv.depthAfterCm;
      final tomorrow12 =
          tomorrowEv.snapshotForHour(12)?.depthCm ?? tomorrowEv.depthAfterCm;
      expect(
        (tomorrow12 - today12).abs(),
        lessThan(10.0),
        reason:
            'Sans chute de neige, aucun saut entre Aujourd\'hui 12h ($today12 cm) '
            'et Demain 12h ($tomorrow12 cm)',
      );
      expect(
        report.finalProfile.depthCm,
        lessThanOrEqualTo(120.0 * 1.40),
        reason: 'Une face Nord recalée sur 120 cm ne doit pas exploser à 2.2x',
      );
    });
  });
}
