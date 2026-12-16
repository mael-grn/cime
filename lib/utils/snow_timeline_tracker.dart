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
  double _dayMaxTempC = -99.0;
  double _dayMinTempC = 99.0;
  int _dayStartCycles = 0;
  SnowQuality _dayStartQuality = SnowQuality.bare;

  double _lastDepthCm = 0.0;
  int _lastCycles = 0;
  SnowQuality _lastQuality = SnowQuality.bare;
  double _lastTempC = 0.0;
  double _lastWindKmh = 0.0;
  DateTime? _lastTimeUtc;

  void recordHour({
    required DateTime timeUtc,
    required double depthCm,
    required double freshSnowCm,
    required double rainMm,
    required double localTempC,
    required double localWindKmh,
    required int meltFreezeCycles,
    required SnowQuality quality,
    required SnowAlgorithmConfig cfg,
  }) {
    final dayKey = timeUtc.year * 10000 + timeUtc.month * 100 + timeUtc.day;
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
      _dayMaxTempC = localTempC;
      _dayMinTempC = localTempC;
      _dayStartCycles = _lastCycles;
      _dayStartQuality = _lastQuality;
    }

    _daySnowfallCm += freshSnowCm;
    _dayRainMm += rainMm;
    if (localWindKmh > _dayMaxWindKmh) _dayMaxWindKmh = localWindKmh;
    if (localTempC > _dayMaxTempC) _dayMaxTempC = localTempC;
    if (localTempC < _dayMinTempC) _dayMinTempC = localTempC;

    _lastDepthCm = depthCm;
    _lastCycles = meltFreezeCycles;
    _lastQuality = quality;
    _lastTempC = localTempC;
    _lastWindKmh = localWindKmh;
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
  }) {
    if (_curDayKey != null) {
      _flushDay(cfg);
    }

    final chrono = <SnowTimelineEvent>[];
    var runningDepthCm = 0.0;
    for (final e in _events) {
      final scaledAfter = math.max(0.0, e.depthAfterCm * depthScale);
      final before = chrono.isEmpty
          ? math.max(0.0, e.depthBeforeCm * depthScale)
          : runningDepthCm;
      chrono.add(
        SnowTimelineEvent(
          dateUtc: e.dateUtc,
          type: e.type,
          title: e.title,
          reason: e.reason,
          depthBeforeCm: before,
          depthAfterCm: scaledAfter,
          qualityAfter: e.qualityAfter,
          tempC: e.tempC,
          windKmh: e.windKmh,
        ),
      );
      runningDepthCm = scaledAfter;
    }

    final prevDepth = chrono.isNotEmpty ? chrono.last.depthAfterCm : finalDepthCm;
    chrono.add(
      SnowTimelineEvent(
        dateUtc: _lastTimeUtc ?? finalTimeUtc,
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
        windKmh: _lastWindKmh,
      ),
    );

    // Ordre chronologique inversé : plus récent en haut, plus ancien en bas.
    return chrono.reversed.toList(growable: false);
  }

  void _flushDay(SnowAlgorithmConfig cfg) {
    final date = _dayDateUtc;
    if (date == null) return;
    final deltaDepth = _lastDepthCm - _dayStartDepthCm;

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
          qualityAfter: _lastQuality,
          tempC: _dayMinTempC,
          windKmh: _dayMaxWindKmh,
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
          qualityAfter: _lastQuality,
          tempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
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
          qualityAfter: _lastQuality,
          tempC: _dayMinTempC,
          windKmh: _dayMaxWindKmh,
        ),
      );
      return;
    }

    // 4. Fonte ou tassement significatif (dès -1,5 cm)
    if (deltaDepth <= -1.5 && _dayStartDepthCm >= 1.0) {
      final isWarm = _dayMaxTempC > 0.0;
      _events.add(
        SnowTimelineEvent(
          dateUtc: date,
          type: SnowTimelineEventType.meltCycle,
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
          qualityAfter: _lastQuality,
          tempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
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
          qualityAfter: _lastQuality,
          tempC: _dayMinTempC,
          windKmh: _dayMaxWindKmh,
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
          qualityAfter: _lastQuality,
          tempC: _dayMaxTempC,
          windKmh: _dayMaxWindKmh,
        ),
      );
    }
  }
}
