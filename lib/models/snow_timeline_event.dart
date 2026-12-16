import 'package:cime/enums/snow_quality.dart';

/// Type d'événement marquant dans l'évolution temporelle du manteau neigeux.
enum SnowTimelineEventType {
  snowfall('Chute de neige'),
  windEvent('Épisode de vent'),
  meltCycle('Redoux / fonte'),
  refreezeCrust('Regel / croûte'),
  rainOnSnow('Pluie sur neige'),
  qualityShift('Transformation'),
  currentState('État actuel');

  const SnowTimelineEventType(this.label);
  final String label;
}

/// Étape chronologique de l'évolution de la neige en un point précis.
final class SnowTimelineEvent {
  const SnowTimelineEvent({
    required this.dateUtc,
    required this.type,
    required this.title,
    required this.reason,
    required this.depthBeforeCm,
    required this.depthAfterCm,
    required this.qualityAfter,
    required this.tempC,
    required this.windKmh,
  });

  final DateTime dateUtc;
  final SnowTimelineEventType type;
  final String title;
  final String reason;
  final double depthBeforeCm;
  final double depthAfterCm;
  final SnowQuality qualityAfter;
  final double tempC;
  final double windKmh;

  /// Jour de la semaine en 3 lettres (ex. `MAR`).
  String get weekdayShort {
    const days = <String>['LUN', 'MAR', 'MER', 'JEU', 'VEN', 'SAM', 'DIM'];
    return days[dateUtc.toLocal().weekday - 1];
  }

  /// Numéro du jour du mois (ex. `15`).
  String get dayNumber => '${dateUtc.toLocal().day}';

  /// Formate la date en français court (ex. `14 févr. 2026`).
  String get formattedDate {
    const months = <String>[
      'janv.',
      'févr.',
      'mars',
      'avr.',
      'mai',
      'juin',
      'juil.',
      'août',
      'sept.',
      'oct.',
      'nov.',
      'déc.',
    ];
    final local = dateUtc.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  /// Chemin de l'illustration alpine locale (100 % hors-ligne) associée à l'événement.
  String get assetPath => switch (type) {
        SnowTimelineEventType.snowfall => 'assets/images/snow/snow_snowfall.jpg',
        SnowTimelineEventType.windEvent => 'assets/images/snow/snow_wind.jpg',
        SnowTimelineEventType.meltCycle => 'assets/images/snow/snow_melt.jpg',
        SnowTimelineEventType.refreezeCrust =>
          'assets/images/snow/snow_refreeze.jpg',
        SnowTimelineEventType.rainOnSnow => 'assets/images/snow/snow_rain.jpg',
        SnowTimelineEventType.qualityShift =>
          'assets/images/snow/snow_current.jpg',
        SnowTimelineEventType.currentState =>
          'assets/images/snow/snow_current.jpg',
      };

  /// Libellé compact de l'évolution d'épaisseur (ex. `42 → 66 cm`).
  String get depthEvolutionLabel {
    final before = depthBeforeCm.round();
    final after = depthAfterCm.round();
    if (before == after) return '~$after cm';
    return '$before -> $after cm';
  }
}
