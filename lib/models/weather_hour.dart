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
    required this.windDirectionDeg,
    required this.cloudCoverPct,
    required this.modelElevationM,
    this.relativeHumidityPct = 75.0,
    this.modelSnowDepthCm,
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
  final double windDirectionDeg;
  final double cloudCoverPct;
  final double modelElevationM;
  final double relativeHumidityPct;
  final double? modelSnowDepthCm;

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
      'wind_dir': windDirectionDeg,
      'cloud_pct': cloudCoverPct,
      'model_elev_m': modelElevationM,
      'rel_humidity': relativeHumidityPct,
      'snow_depth_cm': modelSnowDepthCm,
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
      windDirectionDeg: (row['wind_dir'] as num?)?.toDouble() ?? 0.0,
      cloudCoverPct: (row['cloud_pct'] as num?)?.toDouble() ?? 0.0,
      modelElevationM: (row['model_elev_m'] as num?)?.toDouble() ?? 1500.0,
      relativeHumidityPct: (row['rel_humidity'] as num?)?.toDouble() ?? 75.0,
      modelSnowDepthCm: (row['snow_depth_cm'] as num?)?.toDouble(),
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
