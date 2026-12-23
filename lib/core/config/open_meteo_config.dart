/// Configuration des endpoints publics Open-Meteo (sans clé API).
abstract final class OpenMeteoConfig {
  static const String historicalForecastBaseUrl =
      'https://historical-forecast-api.open-meteo.com/v1/forecast';
  static const String forecastBaseUrl =
      'https://api.open-meteo.com/v1/forecast';
  /// Modèle haute résolution Météo-France (AROME 1,3 km + repli ARPEGE) sur la fenêtre récente.
  static const String forecastModel = 'meteofrance_seamless';

  static const String hourlyFields = 'temperature_2m,'
      'relative_humidity_2m,'
      'freezing_level_height,'
      'precipitation,'
      'rain,'
      'snowfall,'
      'snow_depth,'
      'direct_radiation,'
      'diffuse_radiation,'
      'wind_speed_10m,'
      'wind_direction_10m,'
      'cloud_cover,'
      'cloud_cover_low,'
      'cloud_cover_mid,'
      'cloud_cover_high,'
      'temperature_850hPa,'
      'temperature_700hPa,'
      'wind_speed_800hPa,'
      'wind_direction_800hPa';

  static const Duration requestTimeout = Duration(seconds: 25);
  static const Duration cacheFreshness = Duration(hours: 3);
  static const Duration anchorsFreshness = Duration(hours: 2);

  /// Taille de maille d'un secteur météo (~25 km : cohérence sur tout un massif, zéro coupure).
  static const double sectorGridStepDeg = 0.25;

  /// Calcule la date de début de saison hivernale (1er octobre).
  static DateTime seasonStartFor(DateTime referenceUtc) {
    final year =
        referenceUtc.month >= 10 ? referenceUtc.year : referenceUtc.year - 1;
    return DateTime.utc(year, 10, 1);
  }

  /// Quantifie une coordonnée sur un secteur massif stable (~25 km).
  static ({String key, double lat, double lng}) sectorFor(
    double lat,
    double lng,
  ) {
    final qLat = (lat / sectorGridStepDeg).round() * sectorGridStepDeg;
    final qLng = (lng / sectorGridStepDeg).round() * sectorGridStepDeg;
    final key = '${qLat.toStringAsFixed(2)}_${qLng.toStringAsFixed(2)}';
    return (key: key, lat: qLat, lng: qLng);
  }

  static String formatIsoDate(DateTime utc) {
    final y = utc.year.toString().padLeft(4, '0');
    final m = utc.month.toString().padLeft(2, '0');
    final d = utc.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
