import 'dart:typed_data';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_timeline_event.dart';

/// Table 4D compacte (`altitude × exposition × pente × encaissement/SVF` × 48 h)
/// stockée en binaire dans SQLite pour obtenir instantanément hors-ligne la
/// qualité de neige et la météo heure par heure (Aujourd'hui + Demain).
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

  static int _slotOffset(int profileIdx, int hourIdx) {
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
    final off = _slotOffset(profileIdx, hourIdx);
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

  /// Retourne l'instantané horaire (`hourIdx` dans `0..47`) pour un point terrain.
  SnowHourSnapshot lookupHour({
    required double elevationM,
    required double slopeDeg,
    required double aspectDeg,
    required double svf,
    required int hourIdx,
  }) {
    if (bytes.length != expectedByteLength || hourIdx < 0 || hourIdx >= hoursCount) {
      return SnowHourSnapshot(
        hour: hourIdx % 24,
        depthCm: 0.0,
        quality: SnowQuality.bare,
        tempC: 0.0,
        windKmh: 0.0,
        weather: SnowHourWeather.sunny,
      );
    }

    final altPos = ((elevationM - minAltitudeM) / altitudeStepM)
        .clamp(0.0, (altitudeCount - 1).toDouble());
    final altLow = altPos.floor();
    final altHigh = (altLow + 1).clamp(0, altitudeCount - 1);
    final altT = altPos - altLow;
    final normAspect = ((aspectDeg % 360.0) + 360.0) % 360.0;
    final aspIdx = (normAspect / 45.0).round() % aspectCount;

    var slpIdx = 0;
    var bestSlopeDiff = double.infinity;
    for (var i = 0; i < slopeCount; i++) {
      final d = (slopeDeg - slopeClassesDeg[i]).abs();
      if (d < bestSlopeDiff) {
        bestSlopeDiff = d;
        slpIdx = i;
      }
    }

    var svfIdx = 0;
    var bestSvfDiff = double.infinity;
    for (var i = 0; i < svfCount; i++) {
      final d = (svf - svfClasses[i]).abs();
      if (d < bestSvfDiff) {
        bestSvfDiff = d;
        svfIdx = i;
      }
    }

    final data = ByteData.sublistView(bytes);
    final pLow = profileIndexOf(altLow, aspIdx, slpIdx, svfIdx);
    final pHigh = profileIndexOf(altHigh, aspIdx, slpIdx, svfIdx);
    final offLow = _slotOffset(pLow, hourIdx);
    final offHigh = _slotOffset(pHigh, hourIdx);

    final depthLow = data.getUint16(offLow + 1) / 10.0;
    final depthHigh = data.getUint16(offHigh + 1) / 10.0;
    final depthCm = depthLow + (depthHigh - depthLow) * altT;

    final tempLow = data.getInt8(offLow + 3).toDouble();
    final tempHigh = data.getInt8(offHigh + 3).toDouble();
    final tempC = tempLow + (tempHigh - tempLow) * altT;

    final windLow = data.getUint8(offLow + 4).toDouble();
    final windHigh = data.getUint8(offHigh + 4).toDouble();
    final windKmh = windLow + (windHigh - windLow) * altT;

    final domOff = altT >= 0.5 ? offHigh : offLow;
    final qIdx = data.getUint8(domOff).clamp(0, SnowQuality.values.length - 1);
    final wIdx =
        data.getUint8(domOff + 5).clamp(0, SnowHourWeather.values.length - 1);

    return SnowHourSnapshot(
      hour: hourIdx % 24,
      depthCm: depthCm,
      quality: SnowQuality.values[qIdx],
      tempC: tempC,
      windKmh: windKmh,
      weather: SnowHourWeather.values[wIdx],
    );
  }
}
