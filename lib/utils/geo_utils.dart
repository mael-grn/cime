// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:cime/enums/coordinate_format.dart';
import 'package:cime/enums/unit_system.dart';
import 'package:cime/models/elevation_point.dart';

/// Statistiques de distance et dénivelé cumulées d'une trace.
final class TrackStats {
  const TrackStats({
    required this.distanceMeters,
    required this.elevationGainMeters,
    required this.elevationLossMeters,
  });

  final double distanceMeters;
  final double elevationGainMeters;
  final double elevationLossMeters;
}

/// Coordonnées entières d'une tuile Web Mercator (PM).
final class TileCoord {
  const TileCoord(this.z, this.x, this.y);

  final int z;
  final int x;
  final int y;
}

/// Fonctions utilitaires géographiques pures (sans effet de bord).
abstract final class GeoUtils {
  static const double _earthRadiusMeters = 6371000.0;
  static const double _metersToFeet = 3.28084;
  static const double _metersPerMile = 1609.344;

  /// Préférences globales synchronisées par `SettingsController`.
  static UnitSystem unitSystem = UnitSystem.metric;
  static CoordinateFormat coordinateFormat = CoordinateFormat.decimalDegrees;

  static double distanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final sinLat = math.sin(dLat / 2);
    final sinLng = math.sin(dLng / 2);
    final a = sinLat * sinLat +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            sinLng *
            sinLng;
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusMeters * c;
  }

  static TrackStats computeStats(List<ElevationPoint> points) {
    if (points.length < 2) {
      return const TrackStats(
        distanceMeters: 0,
        elevationGainMeters: 0,
        elevationLossMeters: 0,
      );
    }

    var distance = 0.0;
    var gain = 0.0;
    var loss = 0.0;

    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      distance += distanceMeters(prev.lat, prev.lng, curr.lat, curr.lng);

      final prevEle = prev.elevationM;
      final currEle = curr.elevationM;
      if (prevEle != null && currEle != null) {
        final delta = currEle - prevEle;
        if (delta > 0) {
          gain += delta;
        } else {
          loss += -delta;
        }
      }
    }

    return TrackStats(
      distanceMeters: distance,
      elevationGainMeters: gain,
      elevationLossMeters: loss,
    );
  }

  static TileCoord latLngToTile(double lat, double lng, int zoom) {
    final n = math.pow(2.0, zoom);
    final clampedLat = lat.clamp(-85.0511, 85.0511);
    final latRad = _toRadians(clampedLat);
    final x = ((lng + 180.0) / 360.0 * n).floor();
    final y = ((1.0 -
                math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
            2.0 *
            n)
        .floor();
    return TileCoord(zoom, x, y);
  }

  static List<TileCoord> tilesInBounds({
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
    required int minZoom,
    required int maxZoom,
  }) {
    final result = <TileCoord>[];
    for (var z = minZoom; z <= maxZoom; z++) {
      final topLeft = latLngToTile(maxLat, minLng, z);
      final bottomRight = latLngToTile(minLat, maxLng, z);
      for (var x = topLeft.x; x <= bottomRight.x; x++) {
        for (var y = topLeft.y; y <= bottomRight.y; y++) {
          result.add(TileCoord(z, x, y));
        }
      }
    }
    return result;
  }

  static String formatDistance(double meters) {
    if (unitSystem == UnitSystem.imperial) {
      final miles = meters / _metersPerMile;
      if (miles < 0.2) {
        return '${(meters * _metersToFeet).round()} ft';
      }
      return '${miles.toStringAsFixed(2)} mi';
    }
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  static String formatElevation(double meters) {
    if (unitSystem == UnitSystem.imperial) {
      return '+${(meters * _metersToFeet).round()} ft';
    }
    return '+${meters.round()} m';
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} Ko';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
  }

  static String formatCoordinates(double lat, double lng) {
    final latDir = lat >= 0 ? 'N' : 'S';
    final lngDir = lng >= 0 ? 'E' : 'W';
    if (coordinateFormat == CoordinateFormat.dms) {
      return '${_toDms(lat.abs())}$latDir ${_toDms(lng.abs())}$lngDir';
    }
    return '${lat.abs().toStringAsFixed(4)}° $latDir, ${lng.abs().toStringAsFixed(4)}° $lngDir';
  }

  static String _toDms(double absDeg) {
    final d = absDeg.floor();
    final minFull = (absDeg - d) * 60.0;
    final m = minFull.floor();
    final s = ((minFull - m) * 60.0).round();
    if (s == 60) {
      return '$d°${(m + 1).toString().padLeft(2, '0')}\'00"';
    }
    return '$d°${m.toString().padLeft(2, '0')}\'${s.toString().padLeft(2, '0')}"';
  }

  static const List<String> _monthsShort = <String>[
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

  static String formatDateShort(DateTime date) {
    final month = _monthsShort[(date.month - 1).clamp(0, 11)];
    return '${date.day} $month ${date.year}';
  }

  static String formatDuration(Duration duration) {
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '${h}h$m' : '$m:$s';
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;

  static double _toDegrees(double radians) => radians * 180.0 / math.pi;

  /// Calcule les coordonnées d'arrivée à partir d'un point, d'un cap (degrés
  /// depuis le Nord vrai, sens horaire) et d'une distance en mètres.
  static ({double lat, double lng}) destinationPoint({
    required double lat,
    required double lng,
    required double bearingDeg,
    required double distanceMeters,
  }) {
    if (distanceMeters <= 0.0) return (lat: lat, lng: lng);
    final lat1 = _toRadians(lat);
    final lng1 = _toRadians(lng);
    final bearing = _toRadians(bearingDeg);
    final angularDist = distanceMeters / _earthRadiusMeters;

    final sinLat1 = math.sin(lat1);
    final cosLat1 = math.cos(lat1);
    final sinAd = math.sin(angularDist);
    final cosAd = math.cos(angularDist);

    final lat2 = math.asin(
      (sinLat1 * cosAd + cosLat1 * sinAd * math.cos(bearing)).clamp(-1.0, 1.0),
    );
    final lng2 = lng1 +
        math.atan2(
          math.sin(bearing) * sinAd * cosLat1,
          cosAd - sinLat1 * math.sin(lat2),
        );

    final normLng = ((_toDegrees(lng2) + 540.0) % 360.0) - 180.0;
    return (lat: _toDegrees(lat2), lng: normLng);
  }

  static const List<String> _cardinals = <String>[
    'N',
    'NE',
    'E',
    'SE',
    'S',
    'SO',
    'O',
    'NO',
  ];

  /// Retourne l'orientation cardinale française sur 8 secteurs (`N`, `NE`, ..., `NO`).
  static String cardinalLabel(double degrees) {
    final norm = ((degrees % 360.0) + 360.0) % 360.0;
    final idx = ((norm + 22.5) / 45.0).floor() % _cardinals.length;
    return _cardinals[idx];
  }
}
