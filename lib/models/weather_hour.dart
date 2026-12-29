// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;

/// Observation ou prévision horaire brute issue d'Open-Meteo (ICON / ECMWF / AROME).
final class WeatherHour {
  const WeatherHour({
    required this.timeUtc,
    required this.temperatureC,
    required this.freezingLevelM,
    required this.precipitationMm,
    required this.rainMm,
    required this.snowfallCm,
    required this.directRadiationWm2,
    required this.diffuseRadiationWm2,
    required this.windSpeedKmh,
    this.windGustsKmh,
    required this.windDirectionDeg,
    required this.cloudCoverPct,
    required this.modelElevationM,
    this.relativeHumidityPct = 75.0,
    this.modelSnowDepthCm,
    this.cloudCoverLowPct,
    this.cloudCoverMidPct,
    this.cloudCoverHighPct,
    this.temp850hPaC,
    this.temp700hPaC,
    this.windSpeed800hPaKmh,
    this.windDir800hPaDeg,
  });

  final DateTime timeUtc;
  final double temperatureC;
  final double freezingLevelM;
  final double precipitationMm;
  final double rainMm;
  final double snowfallCm;
  final double directRadiationWm2;
  final double diffuseRadiationWm2;
  final double windSpeedKmh;
  final double? windGustsKmh;
  final double windDirectionDeg;
  final double cloudCoverPct;
  final double modelElevationM;
  final double relativeHumidityPct;
  final double? modelSnowDepthCm;
  final double? cloudCoverLowPct;
  final double? cloudCoverMidPct;
  final double? cloudCoverHighPct;
  final double? temp850hPaC;
  final double? temp700hPaC;
  final double? windSpeed800hPaKmh;
  final double? windDir800hPaDeg;

  /// Nébulosité infrarouge effective (0..100 %) pondérée par l'étage nuageux :
  /// stratus bas = 100 % bloquant, nuages moyens = 65 %, cirrus hauts = 25 %.
  double get effectiveIrCloudPct {
    final low = cloudCoverLowPct;
    final mid = cloudCoverMidPct;
    final high = cloudCoverHighPct;
    if (low == null && mid == null && high == null) return cloudCoverPct;
    final eff = math.max(
      low ?? 0.0,
      math.max((mid ?? 0.0) * 0.65, (high ?? 0.0) * 0.25),
    );
    return eff.clamp(0.0, 100.0);
  }

  /// Gradient thermique vertical réel (°C/m) mesuré entre 850 hPa (~1500 m)
  /// et 700 hPa (~3000 m), négatif en cas d'inversion thermique.
  double? get upperAirLapsePerM {
    final t850 = temp850hPaC;
    final t700 = temp700hPaC;
    if (t850 == null || t700 == null) return null;
    return ((t850 - t700) / 1500.0).clamp(-0.004, 0.0098);
  }

  Map<String, Object?> toDbRow(String sectorKey) {
    return <String, Object?>{
      'sector_key': sectorKey,
      'time_epoch': timeUtc.millisecondsSinceEpoch ~/ 1000,
      'temp_c': temperatureC,
      'freezing_m': freezingLevelM,
      'precip_mm': precipitationMm,
      'rain_mm': rainMm,
      'snowfall_cm': snowfallCm,
      'direct_rad': directRadiationWm2,
      'diffuse_rad': diffuseRadiationWm2,
      'wind_kmh': windSpeedKmh,
      'wind_gusts_kmh': windGustsKmh,
      'wind_dir': windDirectionDeg,
      'cloud_pct': cloudCoverPct,
      'model_elev_m': modelElevationM,
      'rel_humidity': relativeHumidityPct,
      'snow_depth_cm': modelSnowDepthCm,
      'cloud_low_pct': cloudCoverLowPct,
      'cloud_mid_pct': cloudCoverMidPct,
      'cloud_high_pct': cloudCoverHighPct,
      'temp_850_c': temp850hPaC,
      'temp_700_c': temp700hPaC,
      'wind_800_kmh': windSpeed800hPaKmh,
      'wind_800_dir': windDir800hPaDeg,
    };
  }

  factory WeatherHour.fromDbRow(Map<String, Object?> row) {
    final epoch = (row['time_epoch'] as num?)?.toInt() ?? 0;
    return WeatherHour(
      timeUtc: DateTime.fromMillisecondsSinceEpoch(epoch * 1000, isUtc: true),
      temperatureC: (row['temp_c'] as num?)?.toDouble() ?? 0.0,
      freezingLevelM: (row['freezing_m'] as num?)?.toDouble() ?? 1500.0,
      precipitationMm: (row['precip_mm'] as num?)?.toDouble() ?? 0.0,
      rainMm: (row['rain_mm'] as num?)?.toDouble() ?? 0.0,
      snowfallCm: (row['snowfall_cm'] as num?)?.toDouble() ?? 0.0,
      directRadiationWm2: (row['direct_rad'] as num?)?.toDouble() ?? 0.0,
      diffuseRadiationWm2: (row['diffuse_rad'] as num?)?.toDouble() ?? 0.0,
      windSpeedKmh: (row['wind_kmh'] as num?)?.toDouble() ?? 0.0,
      windGustsKmh: (row['wind_gusts_kmh'] as num?)?.toDouble(),
      windDirectionDeg: (row['wind_dir'] as num?)?.toDouble() ?? 0.0,
      cloudCoverPct: (row['cloud_pct'] as num?)?.toDouble() ?? 0.0,
      modelElevationM: (row['model_elev_m'] as num?)?.toDouble() ?? 1500.0,
      relativeHumidityPct: (row['rel_humidity'] as num?)?.toDouble() ?? 75.0,
      modelSnowDepthCm: (row['snow_depth_cm'] as num?)?.toDouble(),
      cloudCoverLowPct: (row['cloud_low_pct'] as num?)?.toDouble(),
      cloudCoverMidPct: (row['cloud_mid_pct'] as num?)?.toDouble(),
      cloudCoverHighPct: (row['cloud_high_pct'] as num?)?.toDouble(),
      temp850hPaC: (row['temp_850_c'] as num?)?.toDouble(),
      temp700hPaC: (row['temp_700_c'] as num?)?.toDouble(),
      windSpeed800hPaKmh: (row['wind_800_kmh'] as num?)?.toDouble(),
      windDir800hPaDeg: (row['wind_800_dir'] as num?)?.toDouble(),
    );
  }
}

/// Point d'ancrage réel `(altitude, hauteur de neige)` issu du modèle opérationnel
/// ou d'une balise Nivôse Météo-France (avec observations temps réel optionnelles).
final class SnowAnchorPoint {
  const SnowAnchorPoint({
    required this.elevationM,
    required this.depthCm,
    this.airTempC,
    this.windSpeedKmh,
    this.depthDelta24hCm,
  });

  final double elevationM;
  final double depthCm;
  final double? airTempC;
  final double? windSpeedKmh;
  final double? depthDelta24hCm;
}
