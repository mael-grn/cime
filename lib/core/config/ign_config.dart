/// Configuration des flux cartographiques officiels IGN Géoplateforme
/// et des paramètres réseau hors-ligne.
abstract final class IgnConfig {
  static const String wmtsBaseUrl = 'https://data.geopf.fr/wmts';
  static const String wfsBaseUrl = 'https://data.geopf.fr/wfs/ows';

  static const String planIgnLayer = 'GEOGRAPHICALGRIDSYSTEMS.PLANIGNV2';
  static const String orthoLayer = 'ORTHOIMAGERY.ORTHOPHOTOS';
  static const String slopesLayer = 'GEOGRAPHICALGRIDSYSTEMS.SLOPES.MOUNTAIN';
  static const String winterRoutesLayer = 'TRACES.RANDO.HIVERNALE';

  static const String tileMatrixSet = 'PM';
  static const String attribution = '© IGN - Géoplateforme';
  static const String userAgent = 'dev.cime.app/0.1.0';

  static const double defaultLat = 45.9237;
  static const double defaultLng = 6.8694;
  static const double defaultZoom = 13.0;
  static const double minZoom = 6.0;
  static const double maxZoom = 17.0;

  static const int maxConcurrentDownloads = 4;
  static const Duration tileRequestTimeout = Duration(seconds: 8);
  static const int maxCacheSizeBytes = 500 * 1024 * 1024; // 500 Mo

  static String buildWmtsUrl({
    required String layer,
    required String format,
    required int z,
    required int x,
    required int y,
  }) {
    final encodedFormat = Uri.encodeComponent(format);
    return '$wmtsBaseUrl'
        '?SERVICE=WMTS'
        '&REQUEST=GetTile'
        '&VERSION=1.0.0'
        '&LAYER=$layer'
        '&STYLE=normal'
        '&FORMAT=$encodedFormat'
        '&TILEMATRIXSET=$tileMatrixSet'
        '&TILEMATRIX=$z'
        '&TILEROW=$y'
        '&TILECOL=$x';
  }
}
