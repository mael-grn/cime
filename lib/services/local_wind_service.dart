// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/core/provider/cache_database.dart';

typedef LocalWindSample = ({double windKmh, double gustsKmh});

/// Service dédié au vent et aux rafales haute résolution (Open-Meteo maille ~2 km)
/// avec persistance SQLite hors-ligne et pré-téléchargement par lots pour les sorties.
final class LocalWindService {
  LocalWindService({
    required CacheDatabase database,
    required http.Client client,
  })  : _db = database,
        _client = client;

  static const int _maxBatchPoints = 25;
  static const double _offlineSearchRadiusDeg = 0.04;

  final CacheDatabase _db;
  final http.Client _client;
  final Map<String, Future<Map<int, LocalWindSample>>> _inFlight =
      <String, Future<Map<int, LocalWindSample>>>{};

  /// Récupère les valeurs horaires réelles `(windKmh, gustsKmh)` indexées par
  /// timestamp UTC (secondes) pour le point `(lat, lng)` sur la fenêtre J-7..J+7.
  Future<Map<int, LocalWindSample>> fetchLocalWindHours({
    required double lat,
    required double lng,
    bool offlineOnly = false,
    DateTime? nowUtc,
  }) async {
    final reference = (nowUtc ?? DateTime.now()).toUtc();
    final cell = OpenMeteoConfig.localWindCellFor(lat, lng);

    if (offlineOnly) {
      return _loadOfflineWind(cell.key, lat, lng);
    }

    final existing = _inFlight[cell.key];
    if (existing != null) return existing;

    final future = _fetchInternal(
      cellKey: cell.key,
      lat: cell.lat,
      lng: cell.lng,
      referenceUtc: reference,
    );
    _inFlight[cell.key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(cell.key);
    }
  }

  /// Pré-télécharge en lot (1 appel HTTP par tranche de 25 points) le vent et les
  /// rafales locaux pour tous les secteurs d'une sortie hors-ligne.
  Future<int> prefetchLocalWindBatch({
    required List<({double lat, double lng})> points,
    DateTime? nowUtc,
  }) async {
    if (points.isEmpty) return 0;
    final reference = (nowUtc ?? DateTime.now()).toUtc();
    final uniqueCells = <String, ({String key, double lat, double lng})>{};
    for (final pt in points) {
      final cell = OpenMeteoConfig.localWindCellFor(pt.lat, pt.lng);
      uniqueCells.putIfAbsent(cell.key, () => cell);
    }

    final cells = uniqueCells.values.toList(growable: false);
    var totalBytes = 0;

    for (var start = 0; start < cells.length; start += _maxBatchPoints) {
      final end = (start + _maxBatchPoints).clamp(0, cells.length);
      final chunk = cells.sublist(start, end);
      try {
        final uri = _buildUri(chunk);
        final response = await _client
            .get(
              uri,
              headers: const <String, String>{'User-Agent': IgnConfig.userAgent},
            )
            .timeout(OpenMeteoConfig.requestTimeout);
        if (response.statusCode != 200) continue;

        final parsedList = parseLocalWindBatchJson(response.body);
        final count = parsedList.length < chunk.length
            ? parsedList.length
            : chunk.length;
        for (var i = 0; i < count; i++) {
          final map = parsedList[i];
          if (map.isEmpty) continue;
          final c = chunk[i];
          await _saveCell(c.key, c.lat, c.lng, map, reference);
          totalBytes += map.length * 48;
        }
      } catch (e) {
        debugPrint('LocalWindService.prefetchLocalWindBatch error: $e');
      }
    }
    return totalBytes;
  }

  Future<Map<int, LocalWindSample>> _fetchInternal({
    required String cellKey,
    required double lat,
    required double lng,
    required DateTime referenceUtc,
  }) async {
    final cached = await _loadCell(cellKey);
    final updatedAtMs = cached.updatedAtMs;
    if (cached.samples.isNotEmpty && updatedAtMs != null) {
      final ageMs = (referenceUtc.millisecondsSinceEpoch - updatedAtMs).abs();
      if (ageMs < OpenMeteoConfig.cacheFreshness.inMilliseconds) {
        return cached.samples;
      }
    }

    try {
      final uri = _buildUri(<({String key, double lat, double lng})>[
        (key: cellKey, lat: lat, lng: lng),
      ]);
      final response = await _client
          .get(
            uri,
            headers: const <String, String>{'User-Agent': IgnConfig.userAgent},
          )
          .timeout(OpenMeteoConfig.anchorsTimeout);
      if (response.statusCode == 200) {
        final parsed = parseLocalWindBatchJson(response.body);
        if (parsed.isNotEmpty && parsed.first.isNotEmpty) {
          await _saveCell(cellKey, lat, lng, parsed.first, referenceUtc);
          return parsed.first;
        }
      }
      return cached.samples;
    } catch (e) {
      debugPrint('LocalWindService._fetchInternal[$cellKey] failed: $e');
      return cached.samples;
    }
  }

  static Uri _buildUri(List<({String key, double lat, double lng})> cells) {
    return Uri.parse(OpenMeteoConfig.forecastBaseUrl).replace(
      queryParameters: <String, String>{
        'latitude': cells.map((c) => c.lat.toStringAsFixed(4)).join(','),
        'longitude': cells.map((c) => c.lng.toStringAsFixed(4)).join(','),
        'past_days': '7',
        'forecast_days': '8',
        'hourly': OpenMeteoConfig.localWindHourlyFields,
        'timezone': 'GMT',
      },
    );
  }

  Future<Map<int, LocalWindSample>> _loadOfflineWind(
    String cellKey,
    double lat,
    double lng,
  ) async {
    final exact = await _loadCell(cellKey);
    if (exact.samples.isNotEmpty) return exact.samples;

    // Repli hors-ligne : cellule en cache la plus proche dans un rayon ~4 km.
    try {
      final db = await _db.database;
      final candidates = await db.rawQuery(
        'SELECT DISTINCT cell_key, lat, lng FROM local_wind_hours '
        'WHERE lat BETWEEN ? AND ? AND lng BETWEEN ? AND ?',
        <Object>[
          lat - _offlineSearchRadiusDeg,
          lat + _offlineSearchRadiusDeg,
          lng - _offlineSearchRadiusDeg,
          lng + _offlineSearchRadiusDeg,
        ],
      );
      if (candidates.isEmpty) return const <int, LocalWindSample>{};

      String? bestKey;
      var bestDistSq = double.infinity;
      for (final row in candidates) {
        final key = row['cell_key'];
        final cLat = (row['lat'] as num?)?.toDouble();
        final cLng = (row['lng'] as num?)?.toDouble();
        if (key is! String || cLat == null || cLng == null) continue;
        final dLat = cLat - lat;
        final dLng = cLng - lng;
        final dSq = dLat * dLat + dLng * dLng;
        if (dSq < bestDistSq) {
          bestDistSq = dSq;
          bestKey = key;
        }
      }
      if (bestKey == null) return const <int, LocalWindSample>{};
      return (await _loadCell(bestKey)).samples;
    } catch (_) {
      return const <int, LocalWindSample>{};
    }
  }

  Future<({Map<int, LocalWindSample> samples, int? updatedAtMs})> _loadCell(
    String cellKey,
  ) async {
    try {
      final db = await _db.database;
      final rows = await db.query(
        'local_wind_hours',
        where: 'cell_key = ?',
        whereArgs: <Object>[cellKey],
      );
      if (rows.isEmpty) {
        return (samples: const <int, LocalWindSample>{}, updatedAtMs: null);
      }
      int? latestUpdatedAt;
      final samples = <int, LocalWindSample>{};
      for (final r in rows) {
        final epoch = (r['time_epoch'] as num?)?.toInt();
        final wind = (r['wind_kmh'] as num?)?.toDouble();
        final gusts = (r['gusts_kmh'] as num?)?.toDouble();
        final updated = (r['updated_at'] as num?)?.toInt();
        if (updated != null &&
            (latestUpdatedAt == null || updated > latestUpdatedAt)) {
          latestUpdatedAt = updated;
        }
        if (epoch != null && wind != null && gusts != null) {
          samples[epoch] = (windKmh: wind, gustsKmh: gusts);
        }
      }
      return (samples: samples, updatedAtMs: latestUpdatedAt);
    } catch (_) {
      return (samples: const <int, LocalWindSample>{}, updatedAtMs: null);
    }
  }

  Future<void> _saveCell(
    String cellKey,
    double lat,
    double lng,
    Map<int, LocalWindSample> samples,
    DateTime referenceUtc,
  ) async {
    try {
      final db = await _db.database;
      final nowMs = referenceUtc.millisecondsSinceEpoch;
      final batch = db.batch();
      batch.delete(
        'local_wind_hours',
        where: 'cell_key = ?',
        whereArgs: <Object>[cellKey],
      );
      for (final entry in samples.entries) {
        batch.insert(
          'local_wind_hours',
          <String, Object?>{
            'cell_key': cellKey,
            'lat': lat,
            'lng': lng,
            'time_epoch': entry.key,
            'wind_kmh': entry.value.windKmh,
            'gusts_kmh': entry.value.gustsKmh,
            'updated_at': nowMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    } catch (_) {
      // Cache opportuniste : ne bloque jamais l'analyse.
    }
  }

  /// Parseur JSON pur (mono-point ou multi-points Open-Meteo).
  static List<Map<int, LocalWindSample>> parseLocalWindBatchJson(
    String jsonBody,
  ) {
    final Object? decoded = jsonDecode(jsonBody);
    final List<Object?> items;
    if (decoded is List<Object?>) {
      items = decoded;
    } else if (decoded is Map<String, Object?>) {
      items = <Object?>[decoded];
    } else {
      return const <Map<int, LocalWindSample>>[];
    }

    final out = <Map<int, LocalWindSample>>[];
    for (final item in items) {
      if (item is! Map<String, Object?>) {
        out.add(const <int, LocalWindSample>{});
        continue;
      }
      final hourly = item['hourly'];
      if (hourly is! Map<String, Object?>) {
        out.add(const <int, LocalWindSample>{});
        continue;
      }
      final rawTimes = hourly['time'];
      final rawWind = hourly['wind_speed_10m'];
      final rawGusts = hourly['wind_gusts_10m'];
      if (rawTimes is! List<Object?> || rawWind is! List<Object?>) {
        out.add(const <int, LocalWindSample>{});
        continue;
      }
      final gustsList = rawGusts is List<Object?> ? rawGusts : const <Object?>[];
      final map = <int, LocalWindSample>{};
      for (var i = 0; i < rawTimes.length; i++) {
        final tStr = rawTimes[i]?.toString() ?? '';
        final parsed = DateTime.tryParse('${tStr}Z');
        final w = i < rawWind.length && rawWind[i] is num
            ? (rawWind[i] as num).toDouble()
            : null;
        if (parsed == null || w == null || !w.isFinite) continue;
        final g = i < gustsList.length && gustsList[i] is num
            ? (gustsList[i] as num).toDouble()
            : w;
        final epoch = parsed.toUtc().millisecondsSinceEpoch ~/ 1000;
        map[epoch] = (windKmh: w, gustsKmh: g.isFinite ? g : w);
      }
      out.add(map);
    }
    return out;
  }
}
