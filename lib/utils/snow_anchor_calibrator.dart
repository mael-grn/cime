import 'dart:math' as math;
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/weather_hour.dart';

/// Recale les hauteurs simulées sur les points d'ancrage opérationnels `snow_depth(z)`
/// tout en préservant intégralement la modulation micro-topographique (expo, pente)
/// et la qualité de surface calculées par le moteur physique.
abstract final class SnowAnchorCalibrator {
  static List<SnowProfile> calibrate({
    required List<SnowProfile> rawProfiles,
    required List<SnowAnchorPoint> anchors,
  }) {
    if (anchors.isEmpty || rawProfiles.length != SnowLookupTable.totalProfiles) {
      return rawProfiles;
    }

    final sorted = _monotonicSmooth(anchors);

    // Moyenne sur pente douce (slp = 0) par tranche d'altitude = référence horizontale.
    final gentleMeans = List<double>.filled(SnowLookupTable.altitudeCount, 0.0);
    for (var alt = 0; alt < SnowLookupTable.altitudeCount; alt++) {
      var sum = 0.0;
      for (var asp = 0; asp < SnowLookupTable.aspectCount; asp++) {
        sum += rawProfiles[SnowLookupTable.indexOf(alt, asp, 0)].depthCm;
      }
      gentleMeans[alt] = sum / SnowLookupTable.aspectCount;
    }

    final calibrated = List<SnowProfile>.of(rawProfiles, growable: false);

    for (var alt = 0; alt < SnowLookupTable.altitudeCount; alt++) {
      final altM = (SnowLookupTable.minAltitudeM +
              alt * SnowLookupTable.altitudeStepM)
          .toDouble();
      final anchorCm = _anchorDepthAt(
        sorted: sorted,
        altitudeM: altM,
        gentleMeans: gentleMeans,
        altIdx: alt,
      );
      if (anchorCm == null) continue;

      final meanSim = gentleMeans[alt];

      for (var asp = 0; asp < SnowLookupTable.aspectCount; asp++) {
        final aspectDeg = asp * 45.0;
        for (var slp = 0; slp < SnowLookupTable.slopeCount; slp++) {
          final idx = SnowLookupTable.indexOf(alt, asp, slp);
          final raw = rawProfiles[idx];

          final double nextDepth;
          if (meanSim > 1.0) {
            final mod = (raw.depthCm / meanSim).clamp(0.15, 2.2);
            nextDepth = anchorCm * mod;
          } else if (anchorCm > 2.0) {
            // Repli topographique doux si la physique pure est à 0 près de la limite neige.
            final aspectMod = 1.0 + 0.25 * math.cos(aspectDeg * math.pi / 180.0);
            final slopeMod = slp == 2 ? 0.65 : (slp == 1 ? 0.9 : 1.0);
            nextDepth = anchorCm * aspectMod * slopeMod;
          } else {
            nextDepth = 0.0;
          }

          final sweScale = raw.depthCm > 0.5 ? nextDepth / raw.depthCm : 1.0;
          final nextSwe = raw.depthCm > 0.5
              ? raw.sweMm * sweScale
              : nextDepth * 2.2;
          final nextQuality = nextDepth < 5.0
              ? SnowQuality.bare
              : (raw.quality == SnowQuality.bare
                  ? SnowQuality.crust
                  : raw.quality);

          calibrated[idx] = SnowProfile(
            depthCm: nextDepth,
            sweMm: nextSwe,
            quality: nextQuality,
            surfaceTempC: raw.surfaceTempC,
            liquidWaterMm: raw.liquidWaterMm,
            recentSnowCm: raw.recentSnowCm,
          );
        }
      }
    }

    return calibrated;
  }

  static double? _anchorDepthAt({
    required List<SnowAnchorPoint> sorted,
    required double altitudeM,
    required List<double> gentleMeans,
    required int altIdx,
  }) {
    final first = sorted.first;
    final last = sorted.last;

    if (altitudeM <= first.elevationM) {
      if (first.depthCm <= 1.0) return 0.0;
      final drop = (first.elevationM - altitudeM) * 0.12;
      return math.max(0.0, first.depthCm - drop);
    }

    if (altitudeM >= last.elevationM) {
      final lastAltIdx = ((last.elevationM - SnowLookupTable.minAltitudeM) /
              SnowLookupTable.altitudeStepM)
          .round()
          .clamp(0, SnowLookupTable.altitudeCount - 1);
      final refMean = gentleMeans[lastAltIdx];
      final curMean = gentleMeans[altIdx];

      // Si la plus haute ancre est basse (< 30 cm, proche de la limite pluie/neige),
      // on extrapole de façon additive avec la physique pour ne jamais brider les glaciers.
      if (last.depthCm < 30.0) {
        final deltaSim = math.max(0.0, curMean - refMean);
        return last.depthCm + deltaSim * 0.65;
      }

      if (refMean > 5.0 && curMean > 5.0) {
        final growth = (curMean / refMean).clamp(0.85, 5.0);
        return last.depthCm * growth;
      }
      return last.depthCm;
    }

    for (var i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (altitudeM >= a.elevationM && altitudeM <= b.elevationM) {
        final span = b.elevationM - a.elevationM;
        if (span < 1.0) return (a.depthCm + b.depthCm) * 0.5;
        final t = (altitudeM - a.elevationM) / span;
        return a.depthCm + (b.depthCm - a.depthCm) * t;
      }
    }
    return null;
  }

  /// Trie les ancres par altitude et garantit une enveloppe non décroissante lisse.
  static List<SnowAnchorPoint> _monotonicSmooth(List<SnowAnchorPoint> raw) {
    final sorted = List<SnowAnchorPoint>.of(raw)
      ..sort((a, b) => a.elevationM.compareTo(b.elevationM));
    if (sorted.length <= 1) return sorted;

    final result = <SnowAnchorPoint>[sorted.first];
    var runningMax = sorted.first.depthCm;
    for (var i = 1; i < sorted.length; i++) {
      final cur = sorted[i];
      final smoothed = cur.depthCm < runningMax
          ? (runningMax * 0.65 + cur.depthCm * 0.35)
          : cur.depthCm;
      if (smoothed > runningMax) runningMax = smoothed;
      result.add(SnowAnchorPoint(elevationM: cur.elevationM, depthCm: smoothed));
    }
    return result;
  }
}
