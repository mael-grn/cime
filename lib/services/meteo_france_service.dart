// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/provider/cache_database.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/weather_hour.dart';

/// Service Météo-France (BERA officiel DPBRA v1 + balises Nivôse DPObs v2)
/// avec cache SQLite 100 % hors-ligne.
final class MeteoFranceService {
  MeteoFranceService({
    CacheDatabase? database,
    http.Client? client,
  })  : _db = database ?? CacheDatabase.instance,
        _client = client ?? http.Client();

  final CacheDatabase _db;
  final http.Client _client;
  final Map<int, Future<BeraBulletin?>> _inFlightBera =
      <int, Future<BeraBulletin?>>{};
  final Map<String, Future<SnowAnchorPoint?>> _inFlightNivose =
      <String, Future<SnowAnchorPoint?>>{};
  int _rateLimitedUntilMs = 0;

  static const int _rateLimitCooldownMs = 60 * 1000;

  /// `true` pendant 1 minute après un HTTP 429 / 503 de Météo-France.
  bool get isRateLimited =>
      DateTime.now().toUtc().millisecondsSinceEpoch < _rateLimitedUntilMs;

  /// Récupère le BERA officiel du massif le plus proche (cache SQLite 6 h / offline-first).
  Future<BeraBulletin?> fetchBera({
    required double lat,
    required double lng,
    bool offlineOnly = false,
  }) async {
    final massif = MeteoFranceConfig.nearestMassif(lat, lng);
    if (massif == null) return null;

    final existing = _inFlightBera[massif.id];
    if (existing != null) return existing;

    final future = _fetchBeraInternal(massif, offlineOnly: offlineOnly);
    _inFlightBera[massif.id] = future;
    try {
      return await future;
    } finally {
      _inFlightBera.remove(massif.id);
    }
  }

  Future<BeraBulletin?> _fetchBeraInternal(
    BeraMassif massif, {
    required bool offlineOnly,
  }) async {
    final cached = await _loadCachedBera(massif);
    if (offlineOnly || !MeteoFranceConfig.hasDpbraKey) return cached?.bulletin;

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    if (cached != null &&
        nowMs - cached.updatedAtMs < MeteoFranceConfig.beraFreshness.inMilliseconds) {
      return cached.bulletin;
    }
    if (nowMs < _rateLimitedUntilMs) {
      return cached?.bulletin;
    }

    try {
      final uri = Uri.parse('${MeteoFranceConfig.dpbraBaseUrl}/massif/BRA').replace(
        queryParameters: <String, String>{
          'id-massif': '${massif.id}',
          'format': 'xml',
        },
      );
      final response = await _client
          .get(
            uri,
            headers: <String, String>{
              'User-Agent': IgnConfig.userAgent,
              if (!MeteoFranceConfig.useProxy &&
                  MeteoFranceConfig.dpbraApiKey.isNotEmpty)
                'apikey': MeteoFranceConfig.dpbraApiKey,
              'accept': 'application/xml',
            },
          )
          .timeout(MeteoFranceConfig.requestTimeout);

      if (response.statusCode == 429 || response.statusCode == 503) {
        _rateLimitedUntilMs = nowMs + _rateLimitCooldownMs;
        return cached?.bulletin;
      }
      if (response.statusCode != 200) return cached?.bulletin;
      final parsed = BeraBulletin.parseXml(
        response.body,
        massifId: massif.id,
        massifName: massif.name,
      );
      if (parsed != null) {
        await _saveCachedBera(massif.id, response.body, nowMs);
        return parsed;
      }
      return cached?.bulletin;
    } catch (_) {
      return cached?.bulletin;
    }
  }

  /// Récupère les vraies hauteurs de neige des balises Nivôse proches (DPObs v2)
  /// pour ancrer le recalage PAVA sur des observations terrain réelles, avec
  /// déduplication en vol par station.
  Future<List<SnowAnchorPoint>> fetchNivoseAnchors({
    required double lat,
    required double lng,
    bool offlineOnly = false,
  }) async {
    final stations = MeteoFranceConfig.nearestNivoses(lat, lng);
    if (stations.isEmpty) return const <SnowAnchorPoint>[];

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final results = await Future.wait<SnowAnchorPoint?>(
      stations.map(
        (st) => _fetchSingleNivose(st, offlineOnly: offlineOnly, nowMs: nowMs),
      ),
    );
    final anchors = results.whereType<SnowAnchorPoint>().toList();
    anchors.sort((a, b) => a.elevationM.compareTo(b.elevationM));
    return anchors;
  }

  Future<SnowAnchorPoint?> _fetchSingleNivose(
    NivoseStation st, {
    required bool offlineOnly,
    required int nowMs,
  }) async {
    if (offlineOnly || !MeteoFranceConfig.hasDpobsKey) {
      final cached = await _loadCachedNivose(st.id, st.elevationM);
      return cached?.anchor;
    }

    final existing = _inFlightNivose[st.id];
    if (existing != null) return existing;

    final future = _fetchSingleNivoseInternal(st, nowMs: nowMs);
    _inFlightNivose[st.id] = future;
    try {
      return await future;
    } finally {
      _inFlightNivose.remove(st.id);
    }
  }

  Future<SnowAnchorPoint?> _fetchSingleNivoseInternal(
    NivoseStation st, {
    required int nowMs,
  }) async {
    final cached = await _loadCachedNivose(st.id, st.elevationM);
    if (cached != null &&
        nowMs - cached.updatedAtMs <
            MeteoFranceConfig.nivoseFreshness.inMilliseconds) {
      return cached.anchor;
    }

    try {
      final uri = Uri.parse('${MeteoFranceConfig.dpobsBaseUrl}/station/horaire')
          .replace(
        queryParameters: <String, String>{
          'id_station': st.id,
          'format': 'json',
        },
      );
      final response = await _client
          .get(
            uri,
            headers: <String, String>{
              'User-Agent': IgnConfig.userAgent,
              if (!MeteoFranceConfig.useProxy &&
                  MeteoFranceConfig.dpobsApiKey.isNotEmpty)
                'apikey': MeteoFranceConfig.dpobsApiKey,
              'accept': 'application/json',
            },
          )
          .timeout(MeteoFranceConfig.requestTimeout);

      if (response.statusCode == 200) {
        final obs = parseNivoseObservation(
          response.body,
          elevationM: st.elevationM,
        );
        if (obs != null) {
          await _saveCachedNivose(st.id, obs, nowMs);
          return obs;
        }
      }
      return cached?.anchor;
    } catch (_) {
      return cached?.anchor;
    }
  }

  /// Parseur JSON pur d'une réponse DPObs v2 (`ht_neige` en mètres -> cm).
  static double? parseNivoseDepthCm(String jsonBody) =>
      parseNivoseObservation(jsonBody, elevationM: 0.0)?.depthCm;

  /// Parseur JSON complet DPObs v2 : hauteur de neige, T° air, vent et delta 24h.
  static SnowAnchorPoint? parseNivoseObservation(
    String jsonBody, {
    required double elevationM,
  }) {
    try {
      final Object? decoded = jsonDecode(jsonBody);
      final List<Object?> items;
      if (decoded is List<Object?>) {
        items = decoded;
      } else if (decoded is Map<String, Object?>) {
        items = <Object?>[decoded];
      } else {
        return null;
      }

      double? latestDepthCm;
      double? earliestDepthCm;
      double? latestTempC;
      double? latestWindKmh;

      for (var i = items.length - 1; i >= 0; i--) {
        final item = items[i];
        if (item is! Map<String, Object?>) continue;

        final rawDepth = item['ht_neige'] ?? item['sss'];
        if (rawDepth is num && rawDepth.isFinite && rawDepth >= 0.0) {
          final cm = rawDepth.toDouble() * 100.0;
          latestDepthCm ??= cm;
          earliestDepthCm = cm;
        }

        if (latestTempC == null) {
          final rawT = item['t'] ?? item['td'];
          if (rawT is num && rawT.isFinite) {
            final v = rawT.toDouble();
            latestTempC = v > 150.0 ? v - 273.15 : v;
          }
        }

        if (latestWindKmh == null) {
          final rawWind = item['ff'];
          if (rawWind is num && rawWind.isFinite && rawWind >= 0.0) {
            latestWindKmh = rawWind.toDouble() * 3.6;
          }
        }
      }

      if (latestDepthCm == null) return null;
      final delta24h = (earliestDepthCm != null && items.length >= 6)
          ? latestDepthCm - earliestDepthCm
          : null;
      return SnowAnchorPoint(
        elevationM: elevationM,
        depthCm: latestDepthCm,
        airTempC: latestTempC,
        windSpeedKmh: latestWindKmh,
        depthDelta24hCm: delta24h,
      );
    } catch (_) {
      return null;
    }
  }

  Future<({BeraBulletin bulletin, int updatedAtMs})?> _loadCachedBera(
    BeraMassif massif,
  ) async {
    try {
      final db = await _db.database;
      final rows = await db.query(
        'bera_cache',
        where: 'massif_id = ?',
        whereArgs: <Object>[massif.id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final xml = rows.first['xml_body'] as String;
      final updatedAt = (rows.first['updated_at'] as num).toInt();
      final parsed = BeraBulletin.parseXml(
        xml,
        massifId: massif.id,
        massifName: massif.name,
      );
      if (parsed == null) return null;
      return (bulletin: parsed, updatedAtMs: updatedAt);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCachedBera(int massifId, String xml, int updatedAtMs) async {
    try {
      final db = await _db.database;
      await db.insert(
        'bera_cache',
        <String, Object?>{
          'massif_id': massifId,
          'xml_body': xml,
          'updated_at': updatedAtMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  Future<({SnowAnchorPoint anchor, int updatedAtMs})?> _loadCachedNivose(
    String stationId,
    double fallbackElevationM,
  ) async {
    try {
      final db = await _db.database;
      final rows = await db.query(
        'nivose_cache',
        where: 'station_id = ?',
        whereArgs: <Object>[stationId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final r = rows.first;
      return (
        anchor: SnowAnchorPoint(
          elevationM: (r['elev_m'] as num?)?.toDouble() ?? fallbackElevationM,
          depthCm: (r['depth_cm'] as num).toDouble(),
          airTempC: (r['air_temp_c'] as num?)?.toDouble(),
          windSpeedKmh: (r['wind_kmh'] as num?)?.toDouble(),
          depthDelta24hCm: (r['depth_delta_24h'] as num?)?.toDouble(),
        ),
        updatedAtMs: (r['updated_at'] as num).toInt(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCachedNivose(
    String stationId,
    SnowAnchorPoint obs,
    int updatedAtMs,
  ) async {
    try {
      final db = await _db.database;
      await db.insert(
        'nivose_cache',
        <String, Object?>{
          'station_id': stationId,
          'elev_m': obs.elevationM,
          'depth_cm': obs.depthCm,
          'air_temp_c': obs.airTempC,
          'wind_kmh': obs.windSpeedKmh,
          'depth_delta_24h': obs.depthDelta24hCm,
          'updated_at': updatedAtMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  Future<void> clearAllCache() async {
    try {
      final db = await _db.database;
      await db.delete('bera_cache');
      await db.delete('nivose_cache');
    } catch (_) {}
  }
}
