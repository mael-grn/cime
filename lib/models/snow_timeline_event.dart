// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/enums/snow_quality.dart';

/// Météo réelle d'un créneau horaire (issue d'Open-Meteo).
enum SnowHourWeather {
  snow('Neige', Icons.ac_unit_rounded),
  rain('Pluie', Icons.water_drop_rounded),
  windy('Vent fort', Icons.air_rounded),
  sunny('Ensoleillé', Icons.wb_sunny_rounded),
  clearNight('Ciel dégagé', Icons.bedtime_rounded),
  partlyCloudy('Éclaircies', Icons.cloud_queue_rounded),
  cloudy('Nuageux', Icons.cloud_rounded);

  const SnowHourWeather(this.label, this.icon);
  final String label;
  final IconData icon;

  /// Détermine la météo horaire réelle à partir des données Open-Meteo.
  static SnowHourWeather resolve({
    required int localHour,
    required double freshSnowCm,
    required double rainMm,
    required double windKmh,
    required double cloudCoverPct,
  }) {
    if (freshSnowCm >= 0.08) return SnowHourWeather.snow;
    if (rainMm >= 0.15) return SnowHourWeather.rain;
    if (windKmh >= 42.0) return SnowHourWeather.windy;
    final isDay = localHour >= 7 && localHour <= 19;
    if (cloudCoverPct < 30.0) {
      return isDay ? SnowHourWeather.sunny : SnowHourWeather.clearNight;
    }
    if (cloudCoverPct < 70.0) return SnowHourWeather.partlyCloudy;
    return SnowHourWeather.cloudy;
  }
}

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

/// Instantané horaire du manteau neigeux pour une heure locale (0..23).
final class SnowHourSnapshot {
  const SnowHourSnapshot({
    required this.hour,
    required this.depthCm,
    required this.quality,
    required this.tempC,
    required this.windKmh,
    this.windGustsKmh,
    this.weather = SnowHourWeather.cloudy,
  });

  final int hour;
  final double depthCm;
  final SnowQuality quality;
  final double tempC;
  final double windKmh;
  final double? windGustsKmh;
  final SnowHourWeather weather;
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
    this.minTempC,
    this.maxTempC,
    required this.windKmh,
    this.windGustsKmh,
    this.isForecast = false,
    this.hourlySnapshots = const <int, SnowHourSnapshot>{},
  });

  final DateTime dateUtc;
  final SnowTimelineEventType type;
  final String title;
  final String reason;
  final double depthBeforeCm;
  final double depthAfterCm;
  final SnowQuality qualityAfter;
  final double tempC;
  final double? minTempC;
  final double? maxTempC;
  final double windKmh;
  final double? windGustsKmh;
  final bool isForecast;
  final Map<int, SnowHourSnapshot> hourlySnapshots;

  /// Retourne l'instantané horaire le plus proche de [hour] (0..23), ou null.
  SnowHourSnapshot? snapshotForHour(int hour) {
    if (hourlySnapshots.isEmpty) return null;
    final exact = hourlySnapshots[hour];
    if (exact != null) return exact;
    SnowHourSnapshot? best;
    var bestDist = 999;
    for (final s in hourlySnapshots.values) {
      final d = (s.hour - hour).abs();
      if (d < bestDist) {
        bestDist = d;
        best = s;
      }
    }
    return best;
  }

  /// Libellé compact de température min / max (ex. `-8° / -1°`).
  String get tempRangeLabel {
    final lo = minTempC;
    final hi = maxTempC;
    if (lo != null && hi != null && lo.isFinite && hi.isFinite) {
      final loR = lo.round();
      final hiR = hi.round();
      if (loR != hiR) return '$loR° / $hiR°';
      return '$loR°C';
    }
    return '${tempC.round()}°C';
  }

  /// Jour de la semaine en 3 lettres (ex. `MAR`).
  String get weekdayShort {
    const days = <String>['LUN', 'MAR', 'MER', 'JEU', 'VEN', 'SAM', 'DIM'];
    return days[dateUtc.toLocal().weekday - 1];
  }

  /// Nom complet du jour de la semaine (ex. `Mardi`).
  String get weekdayFull {
    const days = <String>[
      'Lundi',
      'Mardi',
      'Mercredi',
      'Jeudi',
      'Vendredi',
      'Samedi',
      'Dimanche',
    ];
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
