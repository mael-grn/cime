// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/core/provider/cache_database.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/local_wind_service.dart';

/// Service de récupération et cache SQLite incrémental de l'historique météo Open-Meteo.
final class OpenMeteoService {
  OpenMeteoService({
    CacheDatabase? database,
    http.Client? client,
  })  : _db = database ?? CacheDatabase.instance,
        _client = client ?? http.Client();

  final CacheDatabase _db;
  final http.Client _client;
  late final LocalWindService _localWind = LocalWindService(
    database: _db,
    client: _client,
  );
  final Map<String, DateTime> _lastFetchUtc = <String, DateTime>{};
  final Map<String, Future<List<WeatherHour>>> _inFlightHours =
      <String, Future<List<WeatherHour>>>{};
  final Map<String, Future<List<SnowAnchorPoint>>> _inFlightAnchors =
      <String, Future<List<SnowAnchorPoint>>>{};

  /// Charge l'historique horaire depuis le début de saison pour un secteur.
  /// En cas d'échec réseau ou mode hors-ligne, retourne les données locales en cache.
  Future<List<WeatherHour>> fetchSeasonHours({
    required double lat,
    required double lng,
    bool offlineOnly = false,
    DateTime? nowUtc,
  }) async {
    final reference = (nowUtc ?? DateTime.now()).toUtc();
    final seasonStart = OpenMeteoConfig.seasonStartFor(reference);
    final sector = OpenMeteoConfig.sectorFor(lat, lng);

    if (offlineOnly) return _loadCachedHours(sector.key, seasonStart);

    final existing = _inFlightHours[sector.key];
    if (existing != null) return existing;

    final future = _fetchSeasonHoursInternal(
      sectorKey: sector.key,
      sectorLat: sector.lat,
      sectorLng: sector.lng,
      seasonStart: seasonStart,
      reference: reference,
    );
    _inFlightHours[sector.key] = future;
    try {
      return await future;
    } finally {
      _inFlightHours.remove(sector.key);
    }
  }

  Future<List<WeatherHour>> _fetchSeasonHoursInternal({
    required String sectorKey,
    required double sectorLat,
    required double sectorLng,
    required DateTime seasonStart,
    required DateTime reference,
  }) async {
    final cached = await _loadCachedHours(sectorKey, seasonStart);
    final lastFetched = _lastFetchUtc[sectorKey];
    final isFresh = cached.isNotEmpty &&
        lastFetched != null &&
        reference.difference(lastFetched).abs() < OpenMeteoConfig.cacheFreshness;
    if (isFresh) return cached;

    try {
      final fetched = await _fetchDeltaFromNetwork(
        lat: sectorLat,
        lng: sectorLng,
        seasonStart: seasonStart,
        lastCachedTime: cached.isEmpty ? null : cached.last.timeUtc,
        referenceUtc: reference,
      );
      if (fetched.isNotEmpty) {
        await _saveHours(sectorKey, fetched);
      }
      _lastFetchUtc[sectorKey] = reference;
      return _mergeSorted(cached, fetched);
    } catch (e) {
      debugPrint('OpenMeteoService.fetchSeasonHours[$sectorKey] failed: $e');
      if (cached.isNotEmpty) return cached;
      throw WeatherFetchException('Échec de récupération météo Open-Meteo', e);
    }
  }

  Future<List<WeatherHour>> _fetchDeltaFromNetwork({
    required double lat,
    required double lng,
    required DateTime seasonStart,
    required DateTime? lastCachedTime,
    required DateTime referenceUtc,
  }) async {
    final merged = <int, WeatherHour>{};
    // Consolide toujours au moins les 7 derniers jours depuis les données récentes.
    final consolidationFloor = referenceUtc.subtract(const Duration(days: 7));
    DateTime fetchStart;
    if (lastCachedTime == null || !lastCachedTime.isAfter(seasonStart)) {
      fetchStart = seasonStart;
    } else {
      final candidate = lastCachedTime.subtract(const Duration(hours: 24));
      fetchStart = candidate.isBefore(consolidationFloor)
          ? candidate
          : consolidationFloor;
      if (fetchStart.isBefore(seasonStart)) {
        fetchStart = seasonStart;
      }
    }

    final daysNeeded = referenceUtc.difference(fetchStart).inDays + 1;
    final fastPastDays = daysNeeded.clamp(2, 92);

    // 1. Fenêtre rapide jusqu'à 92 jours passés + 8 jours futurs (15 variables surface+nuages, ~0.15 s).
    final fastSeasonUri = Uri.parse(OpenMeteoConfig.forecastBaseUrl).replace(
      queryParameters: <String, String>{
        'latitude': lat.toStringAsFixed(4),
        'longitude': lng.toStringAsFixed(4),
        'past_days': '$fastPastDays',
        'forecast_days': '8',
        'hourly': OpenMeteoConfig.surfaceHourlyFields,
        'timezone': 'GMT',
      },
    );

    // 2. Fenêtre récente + J+7 enrichie avec niveaux pression 850/700/800 hPa (~0.35 s).
    final upperAirUri = Uri.parse(OpenMeteoConfig.forecastBaseUrl).replace(
      queryParameters: <String, String>{
        'latitude': lat.toStringAsFixed(4),
        'longitude': lng.toStringAsFixed(4),
        'past_days': '2',
        'forecast_days': '8',
        'hourly': OpenMeteoConfig.hourlyFields,
        'timezone': 'GMT',
      },
    );

    // 3. Queue saisonnière au-delà de 92 jours (si milieu/fin d'hiver) via ERA5 archive (non bloquant).
    Future<List<WeatherHour>>? olderArchiveFuture;
    final archiveCutoff = referenceUtc.subtract(const Duration(days: 91));
    if (fetchStart.isBefore(archiveCutoff)) {
      final archiveUri = Uri.parse(OpenMeteoConfig.archiveBaseUrl).replace(
        queryParameters: <String, String>{
          'latitude': lat.toStringAsFixed(4),
          'longitude': lng.toStringAsFixed(4),
          'start_date': OpenMeteoConfig.formatIsoDate(fetchStart),
          'end_date': OpenMeteoConfig.formatIsoDate(archiveCutoff),
          'hourly': OpenMeteoConfig.era5HourlyFields,
          'timezone': 'GMT',
        },
      );
      olderArchiveFuture = _getAndParse(
        archiveUri,
        maxAttempts: 1,
        timeout: const Duration(seconds: 4),
      ).catchError((Object e) {
        debugPrint('OpenMeteoService ERA5 tail skipped: $e');
        return const <WeatherHour>[];
      });
    }

    // Exécution 100 % parallèle (les requêtes ne s'attendent plus en cascade).
    final results = await Future.wait<List<WeatherHour>>(<Future<List<WeatherHour>>>[
      olderArchiveFuture ?? Future<List<WeatherHour>>.value(const <WeatherHour>[]),
      _getAndParse(fastSeasonUri),
      _getAndParse(
        upperAirUri,
        maxAttempts: 1,
        timeout: const Duration(seconds: 5),
      ).catchError((Object e) {
        debugPrint('OpenMeteoService upper-air enrichment skipped: $e');
        return const <WeatherHour>[];
      }),
    ]);

    // Ordre de fusion : archive ERA5 -> 92j haute résolution -> 10j enrichi 850/700/800 hPa.
    for (final batch in results) {
      for (final h in batch) {
        merged[h.timeUtc.millisecondsSinceEpoch] = h;
      }
    }

    final result = merged.values.toList(growable: false)
      ..sort((a, b) => a.timeUtc.compareTo(b.timeUtc));
    return result;
  }

  Future<List<WeatherHour>> _getAndParse(
    Uri uri, {
    int maxAttempts = 2,
    Duration timeout = OpenMeteoConfig.requestTimeout,
  }) async {
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final response = await _client
            .get(
              uri,
              headers: const <String, String>{'User-Agent': IgnConfig.userAgent},
            )
            .timeout(timeout);

        if (response.statusCode == 200) {
          // Déporte le parsing JSON lourd hors du thread UI principal.
          if (response.body.length > 32768) {
            return await compute(parseOpenMeteoJson, response.body);
          }
          return parseOpenMeteoJson(response.body);
        }
        final isTransient = response.statusCode == 429 ||
            response.statusCode == 502 ||
            response.statusCode == 503 ||
            response.statusCode == 504;
        if (isTransient && attempt < maxAttempts) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          continue;
        }
        throw WeatherFetchException(
          'Open-Meteo HTTP ${response.statusCode}',
        );
      } on TimeoutException {
        if (attempt < maxAttempts) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          continue;
        }
        rethrow;
      }
    }
    throw const WeatherFetchException('Échec de récupération météo Open-Meteo');
  }

  /// Récupère en un seul appel batch le profil vertical `snow_depth(z)` sur une grille 3×3
  /// autour du secteur (modèle opérationnel ICON-D2 / ECMWF) avec persistance SQLite hors-ligne,
  /// TTL de fraîcheur (`OpenMeteoConfig.anchorsFreshness`) et déduplication en vol.
  Future<List<SnowAnchorPoint>> fetchSnowAnchors({
    required double lat,
    required double lng,
    bool offlineOnly = false,
    DateTime? nowUtc,
  }) async {
    final reference = (nowUtc ?? DateTime.now()).toUtc();
    final sector = OpenMeteoConfig.sectorFor(lat, lng);
    if (offlineOnly) {
      return (await _loadCachedAnchors(sector.key)).anchors;
    }

    final existing = _inFlightAnchors[sector.key];
    if (existing != null) return existing;

    final future = _fetchSnowAnchorsInternal(
      sectorKey: sector.key,
      sectorLat: sector.lat,
      sectorLng: sector.lng,
      referenceUtc: reference,
    );
    _inFlightAnchors[sector.key] = future;
    try {
      return await future;
    } finally {
      _inFlightAnchors.remove(sector.key);
    }
  }

  Future<List<SnowAnchorPoint>> _fetchSnowAnchorsInternal({
    required String sectorKey,
    required double sectorLat,
    required double sectorLng,
    required DateTime referenceUtc,
  }) async {
    final cachedEntry = await _loadCachedAnchors(sectorKey);
    final cached = cachedEntry.anchors;
    final updatedAtMs = cachedEntry.updatedAtMs;
    if (cached.isNotEmpty && updatedAtMs != null) {
      final ageMs = (referenceUtc.millisecondsSinceEpoch - updatedAtMs).abs();
      if (ageMs < OpenMeteoConfig.anchorsFreshness.inMilliseconds) {
        return cached;
      }
    }

    const offsets = <double>[-0.09, 0.0, 0.09];
    final lats = <String>[];
    final lngs = <String>[];
    for (final dLat in offsets) {
      for (final dLng in offsets) {
        lats.add((sectorLat + dLat).toStringAsFixed(4));
        lngs.add((sectorLng + dLng).toStringAsFixed(4));
      }
    }

    try {
      final uri = Uri.parse(OpenMeteoConfig.forecastBaseUrl).replace(
        queryParameters: <String, String>{
          'latitude': lats.join(','),
          'longitude': lngs.join(','),
          'past_days': '0',
          'forecast_days': '1',
          'hourly': 'snow_depth',
          'timezone': 'GMT',
        },
      );
      final response = await _client
          .get(
            uri,
            headers: const <String, String>{'User-Agent': IgnConfig.userAgent},
          )
          .timeout(OpenMeteoConfig.anchorsTimeout);

      if (response.statusCode != 200) return cached;
      final fetched = parseSnowAnchorsJson(response.body, nowUtc: referenceUtc);
      if (fetched.isNotEmpty) {
        await _saveAnchors(sectorKey, fetched, referenceUtc);
        return fetched;
      }
      return cached;
    } catch (_) {
      return cached;
    }
  }

  Future<({List<SnowAnchorPoint> anchors, int? updatedAtMs})>
      _loadCachedAnchors(String sectorKey) async {
    try {
      final db = await _db.database;
      final rows = await db.query(
        'snow_anchors',
        where: 'sector_key = ?',
        whereArgs: <Object>[sectorKey],
        orderBy: 'elev_m ASC',
      );
      if (rows.isEmpty) {
        return (anchors: const <SnowAnchorPoint>[], updatedAtMs: null);
      }
      int? latestUpdatedAt;
      final anchors = <SnowAnchorPoint>[];
      for (final r in rows) {
        final updated = r['updated_at'];
        if (updated is num) {
          final ms = updated.toInt();
          if (latestUpdatedAt == null || ms > latestUpdatedAt) {
            latestUpdatedAt = ms;
          }
        }
        anchors.add(
          SnowAnchorPoint(
            elevationM: (r['elev_m'] as num).toDouble(),
            depthCm: (r['depth_cm'] as num).toDouble(),
          ),
        );
      }
      return (anchors: anchors, updatedAtMs: latestUpdatedAt);
    } catch (_) {
      return (anchors: const <SnowAnchorPoint>[], updatedAtMs: null);
    }
  }

  Future<void> _saveAnchors(
    String sectorKey,
    List<SnowAnchorPoint> anchors,
    DateTime referenceUtc,
  ) async {
    try {
      final db = await _db.database;
      final nowMs = referenceUtc.millisecondsSinceEpoch;
      final batch = db.batch();
      batch.delete(
        'snow_anchors',
        where: 'sector_key = ?',
        whereArgs: <Object>[sectorKey],
      );
      for (var i = 0; i < anchors.length; i++) {
        batch.insert(
          'snow_anchors',
          <String, Object?>{
            'sector_key': sectorKey,
            'point_idx': i,
            'elev_m': anchors[i].elevationM,
            'depth_cm': anchors[i].depthCm,
            'updated_at': nowMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    } catch (_) {
      // Cache opportuniste : ne bloque jamais la simulation.
    }
  }

  /// Parseur pur du profil multi-points `snow_depth` (testable sans réseau).
  /// Sélectionne l'heure la plus proche de [nowUtc] (et non la fin de prévision J+1).
  static List<SnowAnchorPoint> parseSnowAnchorsJson(
    String jsonBody, {
    DateTime? nowUtc,
  }) {
    final Object? decoded = jsonDecode(jsonBody);
    final List<Object?> items;
    if (decoded is List<Object?>) {
      items = decoded;
    } else if (decoded is Map<String, Object?>) {
      items = <Object?>[decoded];
    } else {
      return const <SnowAnchorPoint>[];
    }

    final anchors = <SnowAnchorPoint>[];
    for (final item in items) {
      if (item is! Map<String, Object?>) continue;
      final elev = (item['elevation'] as num?)?.toDouble();
      final hourly = item['hourly'];
      if (elev == null || hourly is! Map<String, Object?>) continue;
      final times = _stringList(hourly['time']);
      final depths = _doubleList(hourly['snow_depth']);
      final valueM = nowUtc != null && times.isNotEmpty
          ? _valueNearestTime(times, depths, nowUtc)
          : _lastNonNull(depths);
      if (valueM == null) continue;
      anchors.add(SnowAnchorPoint(elevationM: elev, depthCm: valueM * 100.0));
    }

    anchors.sort((a, b) => a.elevationM.compareTo(b.elevationM));
    return anchors;
  }

  static double? _valueNearestTime(
    List<String> times,
    List<double?> values,
    DateTime targetUtc,
  ) {
    double? bestValue;
    int? bestDiffMs;
    final targetMs = targetUtc.millisecondsSinceEpoch;
    final len = times.length < values.length ? times.length : values.length;
    for (var i = 0; i < len; i++) {
      final v = values[i];
      if (v == null || !v.isFinite) continue;
      final parsed = DateTime.tryParse('${times[i]}Z');
      if (parsed == null) continue;
      final diff = (parsed.toUtc().millisecondsSinceEpoch - targetMs).abs();
      if (bestDiffMs == null || diff < bestDiffMs) {
        bestDiffMs = diff;
        bestValue = v;
      }
    }
    return bestValue ?? _lastNonNull(values);
  }

  /// Parseur JSON pur (testable unitairement sans réseau).
  static List<WeatherHour> parseOpenMeteoJson(String jsonBody) {
    final Object? decoded = jsonDecode(jsonBody);
    if (decoded is! Map<String, Object?>) return const <WeatherHour>[];

    final modelElev = (decoded['elevation'] as num?)?.toDouble() ?? 1500.0;
    final Object? hourlyObj = decoded['hourly'];
    if (hourlyObj is! Map<String, Object?>) return const <WeatherHour>[];

    final times = _stringList(hourlyObj['time']);
    if (times.isEmpty) return const <WeatherHour>[];

    final temps = _doubleList(hourlyObj['temperature_2m']);
    final humidity = _doubleList(hourlyObj['relative_humidity_2m']);
    final freezing = _doubleList(hourlyObj['freezing_level_height']);
    final precip = _doubleList(hourlyObj['precipitation']);
    final rain = _doubleList(hourlyObj['rain']);
    final snowfall = _doubleList(hourlyObj['snowfall']);
    final snowDepthM = _doubleList(hourlyObj['snow_depth']);
    final directRad = _doubleList(hourlyObj['direct_radiation']);
    final diffuseRad = _doubleList(hourlyObj['diffuse_radiation']);
    final windSpeed = _doubleList(hourlyObj['wind_speed_10m']);
    final windGusts = _doubleList(hourlyObj['wind_gusts_10m']);
    final windDir = _doubleList(hourlyObj['wind_direction_10m']);
    final cloud = _doubleList(hourlyObj['cloud_cover']);
    final cloudLow = _doubleList(hourlyObj['cloud_cover_low']);
    final cloudMid = _doubleList(hourlyObj['cloud_cover_mid']);
    final cloudHigh = _doubleList(hourlyObj['cloud_cover_high']);
    final temp850 = _doubleList(hourlyObj['temperature_850hPa']);
    final temp700 = _doubleList(hourlyObj['temperature_700hPa']);
    final wind800 = _doubleList(hourlyObj['wind_speed_800hPa']);
    final windDir800 = _doubleList(hourlyObj['wind_direction_800hPa']);

    final hours = <WeatherHour>[];
    for (var i = 0; i < times.length; i++) {
      final parsedTime = DateTime.tryParse('${times[i]}Z');
      if (parsedTime == null) continue;
      final rawDepthM = i < snowDepthM.length ? snowDepthM[i] : null;
      hours.add(
        WeatherHour(
          timeUtc: parsedTime.toUtc(),
          temperatureC: _at(temps, i, 0.0),
          freezingLevelM: _at(freezing, i, modelElev),
          precipitationMm: _at(precip, i, 0.0),
          rainMm: _at(rain, i, 0.0),
          snowfallCm: _at(snowfall, i, 0.0),
          directRadiationWm2: _at(directRad, i, 0.0),
          diffuseRadiationWm2: _at(diffuseRad, i, 0.0),
          windSpeedKmh: _at(windSpeed, i, 0.0),
          windGustsKmh: i < windGusts.length ? windGusts[i] : null,
          windDirectionDeg: _at(windDir, i, 0.0),
          cloudCoverPct: _at(cloud, i, 50.0),
          modelElevationM: modelElev,
          relativeHumidityPct: _at(humidity, i, 75.0),
          modelSnowDepthCm: rawDepthM != null ? rawDepthM * 100.0 : null,
          cloudCoverLowPct: i < cloudLow.length ? cloudLow[i] : null,
          cloudCoverMidPct: i < cloudMid.length ? cloudMid[i] : null,
          cloudCoverHighPct: i < cloudHigh.length ? cloudHigh[i] : null,
          temp850hPaC: i < temp850.length ? temp850[i] : null,
          temp700hPaC: i < temp700.length ? temp700[i] : null,
          windSpeed800hPaKmh: i < wind800.length ? wind800[i] : null,
          windDir800hPaDeg: i < windDir800.length ? windDir800[i] : null,
        ),
      );
    }
    return hours;
  }

  Future<List<WeatherHour>> _loadCachedHours(
    String sectorKey,
    DateTime seasonStart,
  ) async {
    final db = await _db.database;
    final startEpoch = seasonStart.millisecondsSinceEpoch ~/ 1000;
    final rows = await db.query(
      'weather_hours',
      where: 'sector_key = ? AND time_epoch >= ?',
      whereArgs: <Object>[sectorKey, startEpoch],
      orderBy: 'time_epoch ASC',
    );
    return rows.map(WeatherHour.fromDbRow).toList(growable: false);
  }

  Future<void> _saveHours(String sectorKey, List<WeatherHour> hours) async {
    final db = await _db.database;
    final batch = db.batch();
    for (final hour in hours) {
      batch.insert(
        'weather_hours',
        hour.toDbRow(sectorKey),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  static List<WeatherHour> _mergeSorted(
    List<WeatherHour> base,
    List<WeatherHour> incoming,
  ) {
    final map = <int, WeatherHour>{};
    for (final h in base) {
      map[h.timeUtc.millisecondsSinceEpoch] = h;
    }
    for (final h in incoming) {
      map[h.timeUtc.millisecondsSinceEpoch] = h;
    }
    final list = map.values.toList(growable: false)
      ..sort((a, b) => a.timeUtc.compareTo(b.timeUtc));
    return list;
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List<Object?>) return const <String>[];
    return raw.map((e) => e?.toString() ?? '').toList(growable: false);
  }

  static List<double?> _doubleList(Object? raw) {
    if (raw is! List<Object?>) return const <double?>[];
    return raw
        .map((e) => e is num ? e.toDouble() : null)
        .toList(growable: false);
  }

  static double _at(List<double?> list, int index, double fallback) {
    if (index >= list.length) return fallback;
    return list[index] ?? fallback;
  }

  static double? _lastNonNull(List<double?> list) {
    for (var i = list.length - 1; i >= 0; i--) {
      final v = list[i];
      if (v != null && v.isFinite) return v;
    }
    return null;
  }

  void clearMemoryCache() {
    _lastFetchUtc.clear();
  }

  /// Récupère les prévisions/observations locales réelles `(windKmh, gustsKmh)`
  /// sur maille fine (~2 km) avec cache SQLite hors-ligne.
  Future<Map<int, LocalWindSample>> fetchLocalWindHours({
    required double lat,
    required double lng,
    bool offlineOnly = false,
    DateTime? nowUtc,
  }) =>
      _localWind.fetchLocalWindHours(
        lat: lat,
        lng: lng,
        offlineOnly: offlineOnly,
        nowUtc: nowUtc,
      );

  /// Pré-télécharge en lot le vent et les rafales locaux pour une sortie hors-ligne.
  Future<int> prefetchLocalWindBatch({
    required List<({double lat, double lng})> points,
    DateTime? nowUtc,
  }) =>
      _localWind.prefetchLocalWindBatch(points: points, nowUtc: nowUtc);

  Future<void> clearAllCache() async {
    _lastFetchUtc.clear();
    try {
      final db = await _db.database;
      await db.delete('weather_hours');
      await db.delete('snow_anchors');
      await db.delete('local_wind_hours');
    } catch (e) {
      debugPrint('OpenMeteoService.clearAllCache error: $e');
    }
  }

  void dispose() => _client.close();
}
