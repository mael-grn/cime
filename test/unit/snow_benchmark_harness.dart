// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/weather_hour.dart';

/// Observation journalière réelle (hauteur de neige, SWE, T° surface, albédo).
final class ObservedSnowDay {
  const ObservedSnowDay({
    required this.timeUtc,
    required this.depthCm,
    this.sweMm,
    this.surfaceTempC,
    this.albedo,
  });

  final DateTime timeUtc;
  final double depthCm;
  final double? sweMm;
  final double? surfaceTempC;
  final double? albedo;
}

/// Profil manuel ICSSG réel (sondage nivologique de référence).
final class ObservedSnowPit {
  const ObservedSnowPit({
    required this.timeUtc,
    required this.depthCm,
    required this.grain,
    required this.hasMeltFreezeCrust,
    required this.wetness,
    required this.hardness,
    this.densityKgM3,
    this.surfaceTempC,
    required this.primaryQuality,
    required this.acceptedQualities,
  });

  final DateTime timeUtc;
  final double depthCm;
  final String grain;
  final bool hasMeltFreezeCrust;
  final int wetness;
  final int hardness;
  final double? densityKgM3;
  final double? surfaceTempC;
  final SnowQuality primaryQuality;
  final List<SnowQuality> acceptedQualities;
}

/// Saison hivernale complète chargée depuis une fixture `.json.gz`.
final class SnowBenchmarkSeason {
  const SnowBenchmarkSeason({
    required this.id,
    required this.siteName,
    required this.source,
    required this.lat,
    required this.lng,
    required this.elevationM,
    required this.slopeDeg,
    required this.aspectDeg,
    required this.season,
    required this.hours,
    required this.dailyObs,
    required this.profiles,
  });

  final String id;
  final String siteName;
  final String source;
  final double lat;
  final double lng;
  final double elevationM;
  final double slopeDeg;
  final double aspectDeg;
  final String season;
  final List<WeatherHour> hours;
  final List<ObservedSnowDay> dailyObs;
  final List<ObservedSnowPit> profiles;

  static SnowBenchmarkSeason loadFromFile(String path) {
    final gzBytes = File(path).readAsBytesSync();
    final jsonStr = utf8.decode(gzip.decode(gzBytes));
    final map = jsonDecode(jsonStr) as Map<String, dynamic>;

    final elev = (map['elevationM'] as num).toDouble();
    final rawHours = map['hours'] as List<dynamic>;
    final hours = List<WeatherHour>.generate(rawHours.length, (i) {
      final row = rawHours[i] as List<dynamic>;
      final ts = (row[0] as num).toInt();
      final tempC = (row[1] as num).toDouble();
      final rh = (row[2] as num).toDouble();
      final precip = (row[3] as num).toDouble();
      final direct = (row[4] as num).toDouble();
      final diffuse = (row[5] as num).toDouble();
      final wind = (row[6] as num).toDouble();
      final windDir = (row[7] as num).toDouble();
      final cloud = (row[8] as num).toDouble();
      return WeatherHour(
        timeUtc: DateTime.fromMillisecondsSinceEpoch(ts * 1000, isUtc: true),
        temperatureC: tempC,
        freezingLevelM: elev + tempC / 0.0065,
        precipitationMm: precip,
        rainMm: 0.0,
        snowfallCm: 0.0,
        directRadiationWm2: direct,
        diffuseRadiationWm2: diffuse,
        windSpeedKmh: wind,
        windDirectionDeg: windDir,
        cloudCoverPct: cloud,
        modelElevationM: elev,
        relativeHumidityPct: rh,
      );
    }, growable: false);

    final rawDaily = map['dailyObs'] as List<dynamic>;
    final dailyObs = rawDaily.map((e) {
      final m = e as Map<String, dynamic>;
      return ObservedSnowDay(
        timeUtc: DateTime.fromMillisecondsSinceEpoch(
          (m['t'] as num).toInt() * 1000,
          isUtc: true,
        ),
        depthCm: (m['hs'] as num).toDouble(),
        sweMm: (m['swe'] as num?)?.toDouble(),
        surfaceTempC: (m['tsurf'] as num?)?.toDouble(),
        albedo: (m['alb'] as num?)?.toDouble(),
      );
    }).toList(growable: false);

    final rawProfs = map['profiles'] as List<dynamic>;
    final profiles = rawProfs.map((e) {
      final m = e as Map<String, dynamic>;
      final accepted = (m['acceptedQualities'] as List<dynamic>)
          .map((q) => _parseQuality(q as String))
          .toList(growable: false);
      return ObservedSnowPit(
        timeUtc: DateTime.fromMillisecondsSinceEpoch(
          (m['t'] as num).toInt() * 1000,
          isUtc: true,
        ),
        depthCm: (m['hs'] as num).toDouble(),
        grain: m['grain'] as String,
        hasMeltFreezeCrust: m['mfcr'] as bool,
        wetness: (m['wetness'] as num).toInt(),
        hardness: (m['hardness'] as num).toInt(),
        densityKgM3: (m['density'] as num?)?.toDouble(),
        surfaceTempC: (m['tsurf'] as num?)?.toDouble(),
        primaryQuality: _parseQuality(m['primaryQuality'] as String),
        acceptedQualities: accepted,
      );
    }).toList(growable: false);

    return SnowBenchmarkSeason(
      id: map['id'] as String,
      siteName: map['siteName'] as String,
      source: map['source'] as String,
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      elevationM: elev,
      slopeDeg: (map['slopeDeg'] as num).toDouble(),
      aspectDeg: (map['aspectDeg'] as num).toDouble(),
      season: map['season'] as String,
      hours: hours,
      dailyObs: dailyObs,
      profiles: profiles,
    );
  }

  static SnowQuality _parseQuality(String name) {
    return SnowQuality.values.firstWhere(
      (q) => q.name == name,
      orElse: () => SnowQuality.settled,
    );
  }
}

/// Accumulateur de métriques de régression (RMSE, MAE, biais, R²).
final class RegressionMetrics {
  final List<double> _obs = <double>[];
  final List<double> _pred = <double>[];

  void add(double observed, double predicted) {
    if (!observed.isFinite || !predicted.isFinite) return;
    _obs.add(observed);
    _pred.add(predicted);
  }

  int get count => _obs.length;

  double get bias {
    if (_obs.isEmpty) return 0.0;
    var sum = 0.0;
    for (var i = 0; i < _obs.length; i++) {
      sum += _pred[i] - _obs[i];
    }
    return sum / _obs.length;
  }

  double get mae {
    if (_obs.isEmpty) return 0.0;
    var sum = 0.0;
    for (var i = 0; i < _obs.length; i++) {
      sum += (_pred[i] - _obs[i]).abs();
    }
    return sum / _obs.length;
  }

  double get rmse {
    if (_obs.isEmpty) return 0.0;
    var sum = 0.0;
    for (var i = 0; i < _obs.length; i++) {
      final d = _pred[i] - _obs[i];
      sum += d * d;
    }
    return math.sqrt(sum / _obs.length);
  }

  double get rSquared {
    if (_obs.length < 2) return 0.0;
    final meanObs = _obs.reduce((a, b) => a + b) / _obs.length;
    final meanPred = _pred.reduce((a, b) => a + b) / _pred.length;
    var num = 0.0;
    var denObs = 0.0;
    var denPred = 0.0;
    for (var i = 0; i < _obs.length; i++) {
      final dobs = _obs[i] - meanObs;
      final dpred = _pred[i] - meanPred;
      num += dobs * dpred;
      denObs += dobs * dobs;
      denPred += dpred * dpred;
    }
    if (denObs <= 1e-9 || denPred <= 1e-9) return 0.0;
    final r = num / math.sqrt(denObs * denPred);
    return r * r;
  }
}
