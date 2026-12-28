// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Configuration des flux cartographiques officiels IGN Géoplateforme
/// et des paramètres réseau hors-ligne.
abstract final class IgnConfig {
  static const String wmtsBaseUrl = 'https://data.geopf.fr/wmts';
  static const String wfsBaseUrl = 'https://data.geopf.fr/wfs/ows';

  static const String planIgnLayer = 'GEOGRAPHICALGRIDSYSTEMS.PLANIGNV2';
  static const String orthoLayer = 'ORTHOIMAGERY.ORTHOPHOTOS';
  static const String slopesLayer = 'GEOGRAPHICALGRIDSYSTEMS.SLOPES.MOUNTAIN';
  static const String winterRoutesLayer = 'TRACES.RANDO.HIVERNALE';
  static const String openSnowMapLayer = 'OPENSNOWMAP.PISTES';
  static const String openSnowMapBaseUrl =
      'https://tiles.opensnowmap.org/pistes';

  static String buildOpenSnowMapUrl({
    required int z,
    required int x,
    required int y,
  }) {
    return '$openSnowMapBaseUrl/$z/$x/$y.png';
  }
  static const String elevationLayer =
      'ELEVATION.ELEVATIONGRIDCOVERAGE.HIGHRES';
  static const String elevationFormat = 'image/x-bil;bits=32';
  static const String terrariumDemLayer = 'DEM.TERRARIUM';
  static const String terrariumBaseUrl =
      'https://s3.amazonaws.com/elevation-tiles-prod/terrarium';

  static String buildTerrariumUrl({
    required int z,
    required int x,
    required int y,
  }) {
    return '$terrariumBaseUrl/$z/$x/$y.png';
  }

  static const String tileMatrixSet = 'PM';
  static const String attribution = '© IGN - Géoplateforme';
  static const String userAgent = 'dev.cime.app/0.1.0';

  static const double defaultLat = 45.9237;
  static const double defaultLng = 6.8694;
  static const double defaultZoom = 13.0;
  static const double minZoom = 6.0;
  static const double maxZoom = 17.0;

  /// Emprise géographique de la France métropolitaine et de la Corse
  /// (avec marge frontalière pour les massifs alpins et pyrénéens).
  static const double franceMinLat = 41.20;
  static const double franceMaxLat = 51.25;
  static const double franceMinLng = -5.35;
  static const double franceMaxLng = 9.75;

  static bool isInFrance(double lat, double lng) {
    return lat >= franceMinLat &&
        lat <= franceMaxLat &&
        lng >= franceMinLng &&
        lng <= franceMaxLng;
  }

  static const int maxConcurrentDownloads = 8;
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
