import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_profile.dart';

/// Table de pentes virtuelles pré-calculée pour un secteur météo (lookup O(1)).
final class SnowLookupTable {
  const SnowLookupTable({
    required this.sectorKey,
    required this.centerLat,
    required this.centerLng,
    required this.computedAtUtc,
    required this.seasonStartUtc,
    required this.weatherHoursCount,
    required this.profiles,
  });

  static const int minAltitudeM = 800;
  static const int altitudeStepM = 200;
  static const int altitudeCount = 17; // 800 m -> 4000 m

  static const int aspectCount = 8; // N, NE, E, SE, S, SO, O, NO (pas 45°)
  static const List<double> slopeClassesDeg = <double>[10.0, 28.0, 42.0];
  static const int slopeCount = 3;
  static const int totalProfiles = altitudeCount * aspectCount * slopeCount;

  final String sectorKey;
  final double centerLat;
  final double centerLng;
  final DateTime computedAtUtc;
  final DateTime seasonStartUtc;
  final int weatherHoursCount;
  final List<SnowProfile> profiles;

  static int indexOf(int altIdx, int aspIdx, int slpIdx) {
    return (altIdx * aspectCount + aspIdx) * slopeCount + slpIdx;
  }

  /// Interpole la hauteur de neige et sélectionne la qualité pour un pixel donné.
  SnowProfile lookup({
    required double elevationM,
    required double slopeDeg,
    required double aspectDeg,
  }) {
    if (profiles.length != totalProfiles) return SnowProfile.bare;
    if (elevationM < 300.0) return SnowProfile.bare;

    // 1. Indice d'altitude continu + interpolation linéaire entre 2 tranches.
    final altPos = ((elevationM - minAltitudeM) / altitudeStepM)
        .clamp(0.0, (altitudeCount - 1).toDouble());
    final altLow = altPos.floor();
    final altHigh = (altLow + 1).clamp(0, altitudeCount - 1);
    final altT = altPos - altLow;

    // 2. Indice d'exposition circulaire (0..7).
    final normAspect = ((aspectDeg % 360.0) + 360.0) % 360.0;
    final aspPos = normAspect / 45.0;
    final aspLow = aspPos.floor() % aspectCount;
    final aspHigh = (aspLow + 1) % aspectCount;
    final aspT = aspPos - aspPos.floor();

    // 3. Classe de pente la plus proche (0: douce, 1: moyenne, 2: raide).
    final slpIdx = slopeDeg < 20.0 ? 0 : (slopeDeg < 35.0 ? 1 : 2);

    final p00 = profiles[indexOf(altLow, aspLow, slpIdx)];
    final p01 = profiles[indexOf(altLow, aspHigh, slpIdx)];
    final p10 = profiles[indexOf(altHigh, aspLow, slpIdx)];
    final p11 = profiles[indexOf(altHigh, aspHigh, slpIdx)];

    final d0 = p00.depthCm + (p01.depthCm - p00.depthCm) * aspT;
    final d1 = p10.depthCm + (p11.depthCm - p10.depthCm) * aspT;
    var depthCm = d0 + (d1 - d0) * altT;

    // Décroissance linéaire sous minAltitudeM (800 m -> 400 m).
    if (elevationM < minAltitudeM) {
      final lowFactor = ((elevationM - 400.0) / (minAltitudeM - 400.0)).clamp(0.0, 1.0);
      depthCm *= lowFactor;
    }

    // Délestage additionnel sur falaises > 50°.
    if (slopeDeg > 50.0) {
      depthCm *= (1.0 - (slopeDeg - 50.0) * 0.03).clamp(0.1, 1.0);
    }

    final swe0 = p00.sweMm + (p01.sweMm - p00.sweMm) * aspT;
    final swe1 = p10.sweMm + (p11.sweMm - p10.sweMm) * aspT;
    final sweMm = swe0 + (swe1 - swe0) * altT;

    final nearestAlt = altT < 0.5 ? altLow : altHigh;
    final nearestAsp = aspT < 0.5 ? aspLow : aspHigh;
    final nearest = profiles[indexOf(nearestAlt, nearestAsp, slpIdx)];

    return SnowProfile(
      depthCm: depthCm,
      sweMm: sweMm,
      quality: depthCm < 5.0 ? SnowQuality.bare : nearest.quality,
      surfaceTempC: nearest.surfaceTempC,
      liquidWaterMm: nearest.liquidWaterMm,
      recentSnowCm: nearest.recentSnowCm,
    );
  }

  /// Dégradé continu strictement fonction de la hauteur pure `depthCm`
  /// (indépendant de la qualité de la neige).
  static const List<(double cm, int r, int g, int b)> _depthStops =
      <(double, int, int, int)>[
    (5.0, 224, 242, 254),   // 5 cm  : #E0F2FE glacier très clair
    (30.0, 125, 211, 252),  // 30 cm : #7DD3FC bleu glace
    (70.0, 14, 165, 233),   // 70 cm : #0EA5E9 bleu azur
    (120.0, 37, 99, 235),   // 120 cm: #2563EB cobalt
    (180.0, 67, 56, 202),   // 180 cm: #4338CA indigo profond
    (250.0, 124, 58, 237),  // 250+cm: #7C3AED violet profond
  ];

  /// Convertit une hauteur de neige pure (cm) en couleur RGBA lisse et continue.
  static (int r, int g, int b, int a) depthToRgba(double depthCm) {
    if (depthCm < 5.0) return (0, 0, 0, 0);
    if (depthCm >= _depthStops.last.$1) {
      final last = _depthStops.last;
      return (last.$2, last.$3, last.$4, 245);
    }

    for (var i = 0; i < _depthStops.length - 1; i++) {
      final a = _depthStops[i];
      final b = _depthStops[i + 1];
      if (depthCm <= b.$1) {
        final t = ((depthCm - a.$1) / (b.$1 - a.$1)).clamp(0.0, 1.0);
        final r = (a.$2 + (b.$2 - a.$2) * t).round();
        final g = (a.$3 + (b.$3 - a.$3) * t).round();
        final bl = (a.$4 + (b.$4 - a.$4) * t).round();
        return (r, g, bl, 245);
      }
    }

    final first = _depthStops.first;
    return (first.$2, first.$3, first.$4, 245);
  }
}
