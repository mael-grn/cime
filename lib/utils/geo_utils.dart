import 'dart:math' as math;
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
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  static String formatElevation(double meters) => '+${meters.round()} m';

  static String formatBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} Ko';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
  }

  static String formatCoordinates(double lat, double lng) {
    return '${lat.toStringAsFixed(4)}° N, ${lng.toStringAsFixed(4)}° E';
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;
}
