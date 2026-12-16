import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/models/weather_hour.dart';

/// Service de récupération et cache SQLite incrémental de l'historique météo Open-Meteo.
final class OpenMeteoService {
  OpenMeteoService({
    LocalDatabase? database,
    http.Client? client,
  })  : _db = database ?? LocalDatabase.instance,
        _client = client ?? http.Client();

  final LocalDatabase _db;
  final http.Client _client;
  final Map<String, DateTime> _lastFetchUtc = <String, DateTime>{};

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

    final cached = await _loadCachedHours(sector.key, seasonStart);
    if (offlineOnly) return cached;

    final lastFetched = _lastFetchUtc[sector.key];
    final isFresh = cached.isNotEmpty &&
        lastFetched != null &&
        reference.difference(lastFetched).abs() < OpenMeteoConfig.cacheFreshness;
    if (isFresh) return cached;

    try {
      final fetched = await _fetchDeltaFromNetwork(
        lat: sector.lat,
        lng: sector.lng,
        seasonStart: seasonStart,
        lastCachedTime: cached.isEmpty ? null : cached.last.timeUtc,
        referenceUtc: reference,
      );
      if (fetched.isNotEmpty) {
        await _saveHours(sector.key, fetched);
      }
      _lastFetchUtc[sector.key] = reference;
      return _mergeSorted(cached, fetched);
    } catch (e) {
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
    final yesterday = referenceUtc.subtract(const Duration(days: 1));
    final fetchStart = lastCachedTime != null && lastCachedTime.isAfter(seasonStart)
        ? lastCachedTime.subtract(const Duration(hours: 24))
        : seasonStart;

    // 1. Historique saisonnier (si plus ancien que 2 jours).
    if (fetchStart.isBefore(referenceUtc.subtract(const Duration(days: 2)))) {
      final archiveUri = Uri.parse(OpenMeteoConfig.historicalForecastBaseUrl)
          .replace(
        queryParameters: <String, String>{
          'latitude': lat.toStringAsFixed(4),
          'longitude': lng.toStringAsFixed(4),
          'start_date': OpenMeteoConfig.formatIsoDate(fetchStart),
          'end_date': OpenMeteoConfig.formatIsoDate(yesterday),
          'hourly': OpenMeteoConfig.hourlyFields,
          'timezone': 'GMT',
        },
      );
      for (final h in await _getAndParse(archiveUri)) {
        merged[h.timeUtc.millisecondsSinceEpoch] = h;
      }
    }

    // 2. Fenêtre récente + prévisions court terme (best_match : AROME en France + repli snow_depth).
    final forecastUri = Uri.parse(OpenMeteoConfig.forecastBaseUrl).replace(
      queryParameters: <String, String>{
        'latitude': lat.toStringAsFixed(4),
        'longitude': lng.toStringAsFixed(4),
        'past_days': '2',
        'forecast_days': '2',
        'hourly': OpenMeteoConfig.hourlyFields,
        'timezone': 'GMT',
      },
    );
    for (final h in await _getAndParse(forecastUri)) {
      merged[h.timeUtc.millisecondsSinceEpoch] = h;
    }

    final result = merged.values.toList(growable: false)
      ..sort((a, b) => a.timeUtc.compareTo(b.timeUtc));
    return result;
  }

  Future<List<WeatherHour>> _getAndParse(Uri uri) async {
    final response = await _client
        .get(uri, headers: const <String, String>{'User-Agent': IgnConfig.userAgent})
        .timeout(OpenMeteoConfig.requestTimeout);

    if (response.statusCode != 200) {
      throw WeatherFetchException(
        'Open-Meteo HTTP ${response.statusCode}',
      );
    }

    return parseOpenMeteoJson(response.body);
  }

  /// Récupère en un seul appel batch le profil vertical `snow_depth(z)` sur une grille 3×3
  /// autour du secteur (modèle opérationnel ICON-D2 / ECMWF) avec persistance SQLite hors-ligne.
  Future<List<SnowAnchorPoint>> fetchSnowAnchors({
    required double lat,
    required double lng,
    bool offlineOnly = false,
  }) async {
    final sector = OpenMeteoConfig.sectorFor(lat, lng);
    final cached = await _loadCachedAnchors(sector.key);
    if (offlineOnly) return cached;

    const offsets = <double>[-0.09, 0.0, 0.09];
    final lats = <String>[];
    final lngs = <String>[];
    for (final dLat in offsets) {
      for (final dLng in offsets) {
        lats.add((sector.lat + dLat).toStringAsFixed(4));
        lngs.add((sector.lng + dLng).toStringAsFixed(4));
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
          .timeout(OpenMeteoConfig.requestTimeout);

      if (response.statusCode != 200) return cached;
      final fetched =
          parseSnowAnchorsJson(response.body, nowUtc: DateTime.now().toUtc());
      if (fetched.isNotEmpty) {
        await _saveAnchors(sector.key, fetched);
        return fetched;
      }
      return cached;
    } catch (_) {
      return cached;
    }
  }

  Future<List<SnowAnchorPoint>> _loadCachedAnchors(String sectorKey) async {
    try {
      final db = await _db.database;
      final rows = await db.query(
        'snow_anchors',
        where: 'sector_key = ?',
        whereArgs: <Object>[sectorKey],
        orderBy: 'elev_m ASC',
      );
      return rows
          .map(
            (r) => SnowAnchorPoint(
              elevationM: (r['elev_m'] as num).toDouble(),
              depthCm: (r['depth_cm'] as num).toDouble(),
            ),
          )
          .toList(growable: false);
    } catch (_) {
      return const <SnowAnchorPoint>[];
    }
  }

  Future<void> _saveAnchors(
    String sectorKey,
    List<SnowAnchorPoint> anchors,
  ) async {
    try {
      final db = await _db.database;
      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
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
    final windDir = _doubleList(hourlyObj['wind_direction_10m']);
    final cloud = _doubleList(hourlyObj['cloud_cover']);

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
          windDirectionDeg: _at(windDir, i, 0.0),
          cloudCoverPct: _at(cloud, i, 50.0),
          modelElevationM: modelElev,
          relativeHumidityPct: _at(humidity, i, 75.0),
          modelSnowDepthCm: rawDepthM != null ? rawDepthM * 100.0 : null,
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

  void dispose() => _client.close();
}
