// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_timeline_event.dart';

/// Enregistre exhaustivement au fil de la simulation horaire **chaque changement réel**
/// du manteau neigeux (chutes, fonte/tassement, vent, pluie, cycles gel/dégel,
/// changements de qualité), en garantissant une continuité parfaite des hauteurs
/// et un ordre chronologique du plus récent (haut) au plus ancien (bas).
final class SnowTimelineTracker {
  final List<SnowTimelineEvent> _events = <SnowTimelineEvent>[];

  int? _curDayKey;
  DateTime? _dayDateUtc;
  double _dayStartDepthCm = 0.0;
  double _daySnowfallCm = 0.0;
  double _dayRainMm = 0.0;
  double _dayMaxWindKmh = 0.0;
  double? _dayMaxGustKmh;
  double _dayMaxTempC = -99.0;
  double _dayMinTempC = 99.0;
  int _dayStartCycles = 0;
  SnowQuality _dayStartQuality = SnowQuality.bare;
  SnowQuality? _dayMiddayQuality;
  Map<int, SnowHourSnapshot> _dayHourly = <int, SnowHourSnapshot>{};

  double _lastDepthCm = 0.0;
  int _lastCycles = 0;
  SnowQuality _lastQuality = SnowQuality.bare;
  double _lastTempC = 0.0;
  double _lastWindKmh = 0.0;
  double? _lastGustKmh;
  DateTime? _lastTimeUtc;

  void recordHour({
    required DateTime timeUtc,
    required double depthCm,
    required double freshSnowCm,
    required double rainMm,
    required double localTempC,
    required double localWindKmh,
    double? localGustKmh,
    required double cloudCoverPct,
    required int meltFreezeCycles,
    required SnowQuality quality,
    required SnowAlgorithmConfig cfg,
  }) {
    final local = timeUtc.toLocal();
    final dayKey = local.year * 10000 + local.month * 100 + local.day;
    if (_curDayKey != null && _curDayKey != dayKey) {
      _flushDay(cfg);
    }

    if (_curDayKey != dayKey) {
      _curDayKey = dayKey;
      _dayDateUtc = timeUtc;
      _dayStartDepthCm = _lastDepthCm;
      _daySnowfallCm = 0.0;
      _dayRainMm = 0.0;
      _dayMaxWindKmh = localWindKmh;
      _dayMaxGustKmh = localGustKmh;
      _dayMaxTempC = localTempC;
      _dayMinTempC = localTempC;
      _dayStartCycles = _lastCycles;
      _dayStartQuality = _lastQuality;
      _dayMiddayQuality = null;
      _dayHourly = <int, SnowHourSnapshot>{};
    }

    final localHour = local.hour;
    if (localHour == 12 || (localHour == 13 && _dayMiddayQuality == null)) {
      _dayMiddayQuality = quality;
    }
    _dayHourly[localHour] = SnowHourSnapshot(
      hour: localHour,
      depthCm: depthCm,
      quality: quality,
      tempC: localTempC,
      windKmh: localWindKmh,
      windGustsKmh: localGustKmh,
      weather: SnowHourWeather.resolve(
        localHour: localHour,
        freshSnowCm: freshSnowCm,
        rainMm: rainMm,
        windKmh: localWindKmh,
        cloudCoverPct: cloudCoverPct,
      ),
    );

    _daySnowfallCm += freshSnowCm;
    _dayRainMm += rainMm;
    if (localWindKmh > _dayMaxWindKmh) _dayMaxWindKmh = localWindKmh;
    if (localGustKmh != null &&
        (_dayMaxGustKmh == null || localGustKmh > (_dayMaxGustKmh ?? 0.0))) {
      _dayMaxGustKmh = localGustKmh;
    }
    if (localTempC > _dayMaxTempC) _dayMaxTempC = localTempC;
    if (localTempC < _dayMinTempC) _dayMinTempC = localTempC;

    _lastDepthCm = depthCm;
    _lastCycles = meltFreezeCycles;
    _lastQuality = quality;
    _lastTempC = localTempC;
    _lastWindKmh = localWindKmh;
    _lastGustKmh = localGustKmh;
    _lastTimeUtc = timeUtc;
  }

  /// Finalise la frise complète :
  /// 1. Chaîne les hauteurs pour une cohérence continue (`depthBefore` == précédent `depthAfter`)
  /// 2. Ajoute l'état actuel recalé
  /// 3. Trie du **plus récent en haut** au **plus ancien en bas**.
  List<SnowTimelineEvent> build({
    required DateTime finalTimeUtc,
    required double finalDepthCm,
    required SnowQuality finalQuality,
    required SnowAlgorithmConfig cfg,
    double depthScale = 1.0,
    double depthOffset = 0.0,
  }) {
    if (_curDayKey != null) {
      _flushDay(cfg);
    }

    final chrono = <SnowTimelineEvent>[];
    var runningDepthCm = 0.0;
    for (final e in _events) {
      final scaledAfter =
          math.max(0.0, e.depthAfterCm * depthScale + depthOffset);
      final before = chrono.isEmpty
          ? math.max(0.0, e.depthBeforeCm * depthScale + depthOffset)
          : runningDepthCm;
      SnowQuality reconciledQuality;
      if (scaledAfter < cfg.bareSnowThresholdCm) {
        reconciledQuality = SnowQuality.bare;
      } else if (e.qualityAfter == SnowQuality.bare) {
        final maxT = e.maxTempC ?? e.tempC;
        reconciledQuality =
            maxT > 2.0 ? SnowQuality.wet : SnowQuality.settled;
      } else {
        reconciledQuality = e.qualityAfter;
      }
      if ((e.type == SnowTimelineEventType.meltCycle ||
              e.type == SnowTimelineEventType.rainOnSnow) &&
          reconciledQuality == SnowQuality.powder) {
        final minT = e.minTempC ?? e.tempC;
        reconciledQuality =
            minT < -1.0 ? SnowQuality.crust : SnowQuality.wet;
      }
      final scaledHourly = <int, SnowHourSnapshot>{
        for (final entry in e.hourlySnapshots.entries)
          entry.key: SnowHourSnapshot(
            hour: entry.value.hour,
            depthCm: math.max(
              0.0,
              entry.value.depthCm * depthScale + depthOffset,
            ),
            quality: _reconcileHourlyQuality(
              math.max(0.0, entry.value.depthCm * depthScale + depthOffset),
              entry.value.quality,
              entry.value.tempC,
              cfg,
            ),
            tempC: entry.value.tempC,
            windKmh: entry.value.windKmh,
            windGustsKmh: entry.value.windGustsKmh,
            weather: entry.value.weather,
          ),
      };
      chrono.add(
        SnowTimelineEvent(
          dateUtc: e.dateUtc,
          type: e.type,
          title: e.title,
          reason: e.reason,
          depthBeforeCm: before,
          depthAfterCm: scaledAfter,
          qualityAfter: reconciledQuality,
          tempC: e.tempC,
          minTempC: e.minTempC,
          maxTempC: e.maxTempC,
          windKmh: e.windKmh,
          windGustsKmh: e.windGustsKmh,
          hourlySnapshots: scaledHourly,
        ),
      );
      runningDepthCm = scaledAfter;
    }

    final currentDateUtc = _lastTimeUtc ?? finalTimeUtc;
    final currentLocal = currentDateUtc.toLocal();
    // Si la dernière entrée correspond déjà au jour d'aujourd'hui, on la fusionne
    // avec `currentState` en conservant `depthBeforeCm` (= fin de journée d'hier)
    // pour éviter tout doublon et toute discontinuité de hauteur.
    double prevDepth;
    var todayHourly = const <int, SnowHourSnapshot>{};
    if (chrono.isNotEmpty) {
      final lastLocal = chrono.last.dateUtc.toLocal();
      final sameDay = lastLocal.year == currentLocal.year &&
          lastLocal.month == currentLocal.month &&
          lastLocal.day == currentLocal.day;
      if (sameDay) {
        final removed = chrono.removeLast();
        prevDepth = removed.depthBeforeCm;
        todayHourly = removed.hourlySnapshots;
      } else {
        prevDepth = chrono.last.depthAfterCm;
      }
    } else {
      prevDepth = finalDepthCm;
    }
    chrono.add(
      SnowTimelineEvent(
        dateUtc: currentDateUtc,
        type: SnowTimelineEventType.currentState,
        title: 'État actuel : ${finalQuality.label}',
        reason: finalDepthCm < cfg.bareSnowThresholdCm
            ? 'Enneigement insuffisant (< ${cfg.bareSnowThresholdCm.round()} cm) à ce point.'
            : 'Manteau estimé à ~${finalDepthCm.round()} cm (${finalQuality.label.toLowerCase()}), '
                'T° air ${_lastTempC.toStringAsFixed(1)} °C, vent ${_lastWindKmh.round()} km/h.',
        depthBeforeCm: prevDepth,
        depthAfterCm: finalDepthCm,
        qualityAfter: finalQuality,
        tempC: _lastTempC,
        minTempC: _dayMinTempC.isFinite ? _dayMinTempC : null,
        maxTempC: _dayMaxTempC.isFinite ? _dayMaxTempC : null,
        windKmh: _lastWindKmh,
        windGustsKmh: _lastGustKmh,
        hourlySnapshots: todayHourly,
      ),
    );

    // Ordre chronologique inversé : plus récent en haut, plus ancien en bas.
    return chrono.reversed.toList(growable: false);
  }

  static SnowQuality _reconcileHourlyQuality(
    double depthCm,
    SnowQuality raw,
    double tempC,
    SnowAlgorithmConfig cfg,
  ) {
    if (depthCm < cfg.bareSnowThresholdCm) return SnowQuality.bare;
    if (raw == SnowQuality.bare) {
      return tempC > 2.0 ? SnowQuality.wet : SnowQuality.settled;
    }
    return raw;
  }

  void _flushDay(SnowAlgorithmConfig cfg) {
    final date = _dayDateUtc;
    if (date == null) return;
    final deltaDepth = _lastDepthCm - _dayStartDepthCm;
    final dayQuality = _dayMiddayQuality ?? _lastQuality;

    // 1. Chute de neige (dès 1,5 cm)
    if (_daySnowfallCm >= 1.5) {
      _events.add(
        SnowTimelineEvent(
          dateUtc: date,
          type: SnowTimelineEventType.snowfall,
          title: 'Chute de neige (+${_daySnowfallCm.round()} cm)',
          reason:
              'Apport neigeux de ${_daySnowfallCm.toStringAsFixed(1)} cm sous '
              '${_dayMinTempC.toStringAsFixed(0)} à ${_dayMaxTempC.toStringAsFixed(0)} °C '
              '(surface → ${_lastQuality.label.toLowerCase()}).',
          depthBeforeCm: _dayStartDepthCm,
          depthAfterCm: _lastDepthCm,
          qualityAfter: dayQuality,
          tempC: _dayMinTempC,
          minTempC: _dayMinTempC,
          maxTempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
          windGustsKmh: _dayMaxGustKmh,
          hourlySnapshots: Map<int, SnowHourSnapshot>.of(_dayHourly),
        ),
      );
      return;
    }

    // 2. Pluie sur neige (dès 0,5 mm)
    if (_dayRainMm >= 0.5 && _dayStartDepthCm >= 1.0) {
      _events.add(
        SnowTimelineEvent(
          dateUtc: date,
          type: SnowTimelineEventType.rainOnSnow,
          title: 'Pluie sur neige (${_dayRainMm.toStringAsFixed(1)} mm)',
          reason:
              'Épisode pluvieux (${_dayMaxTempC.toStringAsFixed(1)} °C) humidifiant et '
              'alourdissant la couche de surface (→ ${_lastQuality.label.toLowerCase()}).',
          depthBeforeCm: _dayStartDepthCm,
          depthAfterCm: _lastDepthCm,
          qualityAfter: dayQuality,
          tempC: _dayMaxTempC,
          minTempC: _dayMinTempC,
          maxTempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
          windGustsKmh: _dayMaxGustKmh,
          hourlySnapshots: Map<int, SnowHourSnapshot>.of(_dayHourly),
        ),
      );
      return;
    }

    // 3. Cycle gel / dégel (croûte ou consolidation)
    if (_lastCycles > _dayStartCycles && _lastDepthCm >= 1.0) {
      _events.add(
        SnowTimelineEvent(
          dateUtc: date,
          type: SnowTimelineEventType.refreezeCrust,
          title: 'Regel nocturne / croûte',
          reason:
              'Regel jusqu\'à ${_dayMinTempC.toStringAsFixed(1)} °C après réchauffement diurne '
              '(${_dayMaxTempC.toStringAsFixed(1)} °C) : évolution vers ${_lastQuality.label.toLowerCase()}.',
          depthBeforeCm: _dayStartDepthCm,
          depthAfterCm: _lastDepthCm,
          qualityAfter: dayQuality,
          tempC: _dayMinTempC,
          minTempC: _dayMinTempC,
          maxTempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
          windGustsKmh: _dayMaxGustKmh,
          hourlySnapshots: Map<int, SnowHourSnapshot>.of(_dayHourly),
        ),
      );
      return;
    }

    // 4. Fonte ou tassement significatif (dès -1,5 cm)
    if (deltaDepth <= -1.5 && _dayStartDepthCm >= 1.0) {
      final isWarm = _dayMaxTempC > 0.5;
      _events.add(
        SnowTimelineEvent(
          dateUtc: date,
          type: isWarm
              ? SnowTimelineEventType.meltCycle
              : SnowTimelineEventType.qualityShift,
          title: isWarm
              ? 'Fonte / redoux (${deltaDepth.round()} cm)'
              : 'Tassement du manteau (${deltaDepth.round()} cm)',
          reason: isWarm
              ? 'Bilan thermique et solaire positif (jusqu\'à ${_dayMaxTempC.toStringAsFixed(1)} °C) '
                  'réduisant l\'épaisseur (→ ${_lastQuality.label.toLowerCase()}).'
              : 'Tassement métamorphique naturel sous air froid (${_dayMinTempC.toStringAsFixed(0)} à '
                  '${_dayMaxTempC.toStringAsFixed(0)} °C), densifiant le manteau.',
          depthBeforeCm: _dayStartDepthCm,
          depthAfterCm: _lastDepthCm,
          qualityAfter: dayQuality,
          tempC: _dayMaxTempC,
          minTempC: _dayMinTempC,
          maxTempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
          windGustsKmh: _dayMaxGustKmh,
          hourlySnapshots: Map<int, SnowHourSnapshot>.of(_dayHourly),
        ),
      );
      return;
    }

    // 5. Épisode de vent (au-delà du seuil configuré)
    if (_dayMaxWindKmh >= cfg.windThresholdKmh && _lastDepthCm >= 1.0) {
      _events.add(
        SnowTimelineEvent(
          dateUtc: date,
          type: SnowTimelineEventType.windEvent,
          title: 'Travail du vent (${_dayMaxWindKmh.round()} km/h)',
          reason:
              'Vent soutenu frittant et déplaçant la neige de surface '
              '(manteau → ${_lastQuality.label.toLowerCase()}).',
          depthBeforeCm: _dayStartDepthCm,
          depthAfterCm: _lastDepthCm,
          qualityAfter: dayQuality,
          tempC: _dayMinTempC,
          minTempC: _dayMinTempC,
          maxTempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
          windGustsKmh: _dayMaxGustKmh,
          hourlySnapshots: Map<int, SnowHourSnapshot>.of(_dayHourly),
        ),
      );
      return;
    }

    // 6. Tout changement de qualité de neige (même sans gros delta d'épaisseur)
    if (_lastQuality != _dayStartQuality &&
        (_lastDepthCm >= 1.0 || _dayStartDepthCm >= 1.0)) {
      _events.add(
        SnowTimelineEvent(
          dateUtc: date,
          type: SnowTimelineEventType.qualityShift,
          title: 'Passage en ${_lastQuality.label}',
          reason:
              'Transformation de la surface de ${_dayStartQuality.label.toLowerCase()} '
              'vers ${_lastQuality.label.toLowerCase()} (${_dayMinTempC.toStringAsFixed(0)} à '
              '${_dayMaxTempC.toStringAsFixed(0)} °C).',
          depthBeforeCm: _dayStartDepthCm,
          depthAfterCm: _lastDepthCm,
          qualityAfter: dayQuality,
          tempC: _dayMaxTempC,
          minTempC: _dayMinTempC,
          maxTempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
          windGustsKmh: _dayMaxGustKmh,
          hourlySnapshots: Map<int, SnowHourSnapshot>.of(_dayHourly),
        ),
      );
      return;
    }

    // 7. Journée calme : enregistre tout de même un point quotidien pour garantir
    // une frise continue sans trou sur les 7 derniers jours.
    _events.add(
      SnowTimelineEvent(
        dateUtc: date,
        type: SnowTimelineEventType.qualityShift,
        title: 'Conditions stables',
        reason: '',
        depthBeforeCm: _dayStartDepthCm,
        depthAfterCm: _lastDepthCm,
        qualityAfter: _lastQuality,
        tempC: _dayMaxTempC.isFinite ? _dayMaxTempC : _lastTempC,
        minTempC: _dayMinTempC.isFinite ? _dayMinTempC : null,
        maxTempC: _dayMaxTempC.isFinite ? _dayMaxTempC : null,
        windKmh: _dayMaxWindKmh,
        windGustsKmh: _dayMaxGustKmh,
        hourlySnapshots: Map<int, SnowHourSnapshot>.of(_dayHourly),
      ),
    );
  }
}
