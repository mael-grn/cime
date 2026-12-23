import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_timeline_event.dart';

/// Table 4D compacte (`altitude × exposition × pente × encaissement/SVF` × 48 h)
/// stockée en binaire dans SQLite pour obtenir instantanément hors-ligne la
/// qualité de neige et la météo heure par heure (Aujourd'hui + Demain),
/// avec exactement les mêmes règles d'interpolation et de rétention que
/// [SnowLookupTable].
final class SnowTable4D {
  SnowTable4D({
    required this.sectorKey,
    required this.startDayUtc,
    required this.includeTomorrow,
    required this.computedAtUtc,
    required this.bytes,
  });

  static const int minAltitudeM = SnowLookupTable.minAltitudeM;
  static const int altitudeStepM = SnowLookupTable.altitudeStepM;
  static const int altitudeCount = SnowLookupTable.altitudeCount; // 17
  static const int aspectCount = SnowLookupTable.aspectCount; // 8
  static const List<double> slopeClassesDeg = SnowLookupTable.slopeClassesDeg;
  static const int slopeCount = SnowLookupTable.slopeCount; // 4

  /// 3 classes d'encaissement / facteur de vue du ciel (SVF) :
  /// dégagé (1.0), semi-encaissé (0.78), encaissé / ombragé (0.56).
  static const List<double> svfClasses = <double>[1.0, 0.78, 0.56];
  static const int svfCount = 3;

  static const int totalProfiles =
      altitudeCount * aspectCount * slopeCount * svfCount; // 1 632
  static const int hoursCount = 48; // J0 (0..23h) + J1 (0..23h)
  static const int bytesPerSlot = 8;
  static const int expectedByteLength =
      totalProfiles * hoursCount * bytesPerSlot; // 626 688 octets (~612 Ko)

  final String sectorKey;
  final DateTime startDayUtc;
  final bool includeTomorrow;
  final DateTime computedAtUtc;
  final Uint8List bytes;

  static int profileIndexOf(int altIdx, int aspIdx, int slpIdx, int svfIdx) {
    return (((altIdx * aspectCount + aspIdx) * slopeCount + slpIdx) * svfCount) +
        svfIdx;
  }

  static int slotOffset(int profileIdx, int hourIdx) {
    return (profileIdx * hoursCount + hourIdx) * bytesPerSlot;
  }

  static void encodeSlot(
    ByteData data, {
    required int profileIdx,
    required int hourIdx,
    required SnowQuality quality,
    required double depthCm,
    required double tempC,
    required double windKmh,
    required SnowHourWeather weather,
    required double precipMm,
    required double cloudPct,
  }) {
    final off = slotOffset(profileIdx, hourIdx);
    final depthMm = (depthCm * 10.0).round().clamp(0, 65535);
    final tempI = tempC.round().clamp(-60, 60);
    final windU = windKmh.round().clamp(0, 255);
    final precipU = (precipMm * 10.0).round().clamp(0, 255);
    final cloudU = cloudPct.round().clamp(0, 100);
    data.setUint8(off, quality.index);
    data.setUint16(off + 1, depthMm);
    data.setInt8(off + 3, tempI);
    data.setUint8(off + 4, windU);
    data.setUint8(off + 5, weather.index);
    data.setUint8(off + 6, precipU);
    data.setUint8(off + 7, cloudU);
  }

  /// Retourne l'instantané horaire (`hourIdx` dans `0..47`) pour un point terrain,
  /// avec interpolation trilinéaire altitude × exposition × pente, atténuation
  /// basse altitude, rétention gravitationnelle des pentes raides (> 50°) et
  /// réconciliation stricte du seuil d'enneigement.
  SnowHourSnapshot lookupHour({
    required double elevationM,
    required double slopeDeg,
    required double aspectDeg,
    required double svf,
    required int hourIdx,
    double bareSnowThresholdCm = 5.0,
    bool enableSlopeHolding = true,
    double slopeHoldingStartDeg = 35.0,
    double slopeHoldingZeroDeg = 65.0,
  }) {
    if (bytes.length != expectedByteLength ||
        hourIdx < 0 ||
        hourIdx >= hoursCount) {
      return SnowHourSnapshot(
        hour: hourIdx.clamp(0, 47) % 24,
        depthCm: 0.0,
        quality: SnowQuality.bare,
        tempC: 0.0,
        windKmh: 0.0,
        weather: SnowHourWeather.sunny,
      );
    }

    // 1. Indice d'altitude continu.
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

    // 3. Indice de pente continu sur [0°, 20°, 35°, 50°].
    var slpLow = 0;
    var slpHigh = 0;
    var slpT = 0.0;
    final clampedSlope = slopeDeg.clamp(0.0, slopeClassesDeg.last);
    for (var i = 0; i < slopeCount - 1; i++) {
      final a = slopeClassesDeg[i];
      final b = slopeClassesDeg[i + 1];
      if (clampedSlope <= b || i == slopeCount - 2) {
        slpLow = i;
        slpHigh = i + 1;
        slpT = ((clampedSlope - a) / (b - a)).clamp(0.0, 1.0);
        break;
      }
    }

    // 4. Bucket SVF le plus proche.
    var svfIdx = 0;
    var bestSvfDiff = double.infinity;
    for (var i = 0; i < svfCount; i++) {
      final d = (svf - svfClasses[i]).abs();
      if (d < bestSvfDiff) {
        bestSvfDiff = d;
        svfIdx = i;
      }
    }

    // 5. Interpolation trilinéaire des 8 sommets + vote pondéré par qualité.
    final data = ByteData.sublistView(bytes);
    var depthCm = 0.0;
    var tempC = 0.0;
    var windKmh = 0.0;
    var snowWeightSum = 0.0;
    final qualityWeights = List<double>.filled(SnowQuality.values.length, 0.0);
    var domWeather = SnowHourWeather.sunny;
    var domWeatherWeight = -1.0;

    for (var ia = 0; ia <= 1; ia++) {
      final aIdx = ia == 0 ? altLow : altHigh;
      final wa = ia == 0 ? (1.0 - altT) : altT;
      for (var io = 0; io <= 1; io++) {
        final oIdx = io == 0 ? aspLow : aspHigh;
        final wo = io == 0 ? (1.0 - aspT) : aspT;
        for (var islp = 0; islp <= 1; islp++) {
          final sIdx = islp == 0 ? slpLow : slpHigh;
          final ws = islp == 0 ? (1.0 - slpT) : slpT;
          final w = wa * wo * ws;
          if (w <= 0.0) continue;

          final off = slotOffset(
            profileIndexOf(aIdx, oIdx, sIdx, svfIdx),
            hourIdx,
          );
          final d = data.getUint16(off + 1) / 10.0;
          final t = data.getInt8(off + 3).toDouble();
          final wd = data.getUint8(off + 4).toDouble();
          final qIdx = data.getUint8(off).clamp(0, SnowQuality.values.length - 1);
          final q = SnowQuality.values[qIdx];

          depthCm += d * w;
          tempC += t * w;
          windKmh += wd * w;
          if (q != SnowQuality.bare) {
            snowWeightSum += w;
            qualityWeights[qIdx] += w;
          }
          if (w > domWeatherWeight) {
            domWeatherWeight = w;
            final wIdx = data
                .getUint8(off + 5)
                .clamp(0, SnowHourWeather.values.length - 1);
            domWeather = SnowHourWeather.values[wIdx];
          }
        }
      }
    }

    // 6. Facteurs post-interpolation identiques à SnowLookupTable.lookup().
    if (elevationM < 300.0) {
      depthCm = 0.0;
    } else {
      var scale = 1.0;
      if (elevationM < minAltitudeM) {
        scale *= ((elevationM - 400.0) / (minAltitudeM - 400.0)).clamp(0.0, 1.0);
      }
      if (enableSlopeHolding && slopeDeg > slopeClassesDeg.last) {
        final hRef = _holdingAt(
          slopeClassesDeg.last,
          enableSlopeHolding,
          slopeHoldingStartDeg,
          slopeHoldingZeroDeg,
        );
        final hCur = _holdingAt(
          slopeDeg,
          enableSlopeHolding,
          slopeHoldingStartDeg,
          slopeHoldingZeroDeg,
        );
        scale *= hRef > 1e-4 ? (hCur / hRef).clamp(0.0, 1.0) : 0.0;
      }
      depthCm *= scale;
    }

    var bestQuality = SnowQuality.bare;
    var bestQualityWeight = 0.0;
    for (var i = 0; i < qualityWeights.length; i++) {
      if (qualityWeights[i] > bestQualityWeight) {
        bestQualityWeight = qualityWeights[i];
        bestQuality = SnowQuality.values[i];
      }
    }

    final SnowQuality finalQuality;
    if (depthCm < bareSnowThresholdCm || snowWeightSum <= 0.0) {
      depthCm = 0.0;
      finalQuality = SnowQuality.bare;
    } else {
      finalQuality = bestQuality;
    }

    return SnowHourSnapshot(
      hour: hourIdx % 24,
      depthCm: depthCm,
      quality: finalQuality,
      tempC: tempC,
      windKmh: windKmh,
      weather: domWeather,
    );
  }

  static double _holdingAt(
    double slopeDeg,
    bool enableSlopeHolding,
    double startDeg,
    double zeroDegRaw,
  ) {
    if (!enableSlopeHolding || slopeDeg <= startDeg) return 1.0;
    final zeroDeg = math.max(startDeg + 5.0, zeroDegRaw);
    if (slopeDeg >= zeroDeg) return 0.0;
    final u = (slopeDeg - startDeg) / (zeroDeg - startDeg);
    final c = math.cos(u * math.pi * 0.5);
    return (c * c).clamp(0.0, 1.0);
  }
}
