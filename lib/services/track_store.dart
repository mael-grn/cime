// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/provider/user_database.dart';
import 'package:cime/models/carnet_folder.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/models/waypoint.dart';

/// Persistance SQLite de la Bibliothèque (`tracks`, `folders`, `pinned_items`)
/// dans `cime_user.db`.
final class TrackStore {
  TrackStore({UserDatabase? database})
      : _db = database ?? UserDatabase.instance;

  final UserDatabase _db;

  Future<({List<Track> tracks, List<CarnetFolder> folders, List<String> pinnedIds})>
      loadAll() async {
    try {
      final db = await _db.database;
      final trackRows = await db.query('tracks', orderBy: 'created_at DESC');
      final folderRows = await db.query('folders', orderBy: 'created_at ASC');
      final pinnedRows = await db.query('pinned_items', orderBy: 'position ASC');

      return (
        tracks: <Track>[for (final r in trackRows) ?_trackFromRow(r)],
        folders: <CarnetFolder>[for (final r in folderRows) ?_folderFromRow(r)],
        pinnedIds: <String>[
          for (final r in pinnedRows)
            if (r['item_id'] is String) r['item_id'] as String,
        ],
      );
    } catch (e) {
      debugPrint('TrackStore.loadAll error: $e');
      return (
        tracks: const <Track>[],
        folders: const <CarnetFolder>[],
        pinnedIds: const <String>[],
      );
    }
  }

  Future<void> upsertTrack(Track track) async {
    try {
      final db = await _db.database;
      await db.insert(
        'tracks',
        _trackToRow(track),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('TrackStore.upsertTrack(${track.id}) error: $e');
    }
  }

  Future<void> upsertTracks(Iterable<Track> tracks) async {
    try {
      final db = await _db.database;
      final batch = db.batch();
      for (final track in tracks) {
        batch.insert(
          'tracks',
          _trackToRow(track),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('TrackStore.upsertTracks error: $e');
    }
  }

  Future<void> deleteTracks(Iterable<String> ids) async {
    final list = ids.toList(growable: false);
    if (list.isEmpty) return;
    try {
      final db = await _db.database;
      final batch = db.batch();
      for (final id in list) {
        batch.delete('tracks', where: 'id = ?', whereArgs: <Object>[id]);
        batch.delete(
          'pinned_items',
          where: 'item_id = ?',
          whereArgs: <Object>[id],
        );
      }
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('TrackStore.deleteTracks error: $e');
    }
  }

  Future<void> upsertFolder(CarnetFolder folder) async {
    try {
      final db = await _db.database;
      await db.insert(
        'folders',
        <String, Object>{
          'id': folder.id,
          'name': folder.name,
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('TrackStore.upsertFolder(${folder.id}) error: $e');
    }
  }

  Future<void> deleteFolders(Iterable<String> folderIds) async {
    final list = folderIds.toList(growable: false);
    if (list.isEmpty) return;
    try {
      final db = await _db.database;
      final batch = db.batch();
      for (final id in list) {
        batch.delete('folders', where: 'id = ?', whereArgs: <Object>[id]);
        batch.delete(
          'pinned_items',
          where: 'item_id = ?',
          whereArgs: <Object>[id],
        );
      }
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('TrackStore.deleteFolders error: $e');
    }
  }

  Future<void> savePinnedIds(List<String> pinnedIds) async {
    try {
      final db = await _db.database;
      final batch = db.batch();
      batch.delete('pinned_items');
      for (var i = 0; i < pinnedIds.length; i++) {
        batch.insert(
          'pinned_items',
          <String, Object>{'item_id': pinnedIds[i], 'position': i},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('TrackStore.savePinnedIds error: $e');
    }
  }

  Future<void> clearAll() async {
    try {
      final db = await _db.database;
      final batch = db.batch();
      batch.delete('tracks');
      batch.delete('folders');
      batch.delete('pinned_items');
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('TrackStore.clearAll error: $e');
    }
  }

  static Map<String, Object?> _trackToRow(Track t) {
    final pointsJson = jsonEncode(<Map<String, Object?>>[
      for (final p in t.points)
        <String, Object?>{
          'lat': p.lat,
          'lng': p.lng,
          if (p.elevationM != null) 'ele': p.elevationM,
          if (p.timestamp != null) 'ts': p.timestamp?.toIso8601String(),
        },
    ]);
    final waypointsJson = jsonEncode(<Map<String, Object?>>[
      for (final w in t.waypoints)
        <String, Object?>{
          'id': w.id,
          'name': w.name,
          'lat': w.lat,
          'lng': w.lng,
          if (w.elevationM != null) 'ele': w.elevationM,
          if (w.note != null) 'note': w.note,
        },
    ]);
    return <String, Object?>{
      'id': t.id,
      'name': t.name,
      'massif': t.massif,
      'folder_id': t.folderName,
      'is_activity': t.isActivity ? 1 : 0,
      'is_point': t.isPoint ? 1 : 0,
      'place_type': t.placeType,
      'duration_ms': t.duration?.inMilliseconds,
      'max_speed_kmh': t.maxSpeedKmh,
      'distance_m': t.distanceMeters,
      'gain_m': t.elevationGainMeters,
      'loss_m': t.elevationLossMeters,
      'points_json': pointsJson,
      'waypoints_json': waypointsJson,
      'created_at': t.createdAt.toIso8601String(),
    };
  }

  static Track? _trackFromRow(Map<String, Object?> row) {
    final id = row['id'];
    final name = row['name'];
    final massif = row['massif'];
    final createdStr = row['created_at'];
    final pointsRaw = row['points_json'];
    if (id is! String ||
        name is! String ||
        massif is! String ||
        createdStr is! String ||
        pointsRaw is! String) {
      return null;
    }
    final createdAt = DateTime.tryParse(createdStr) ?? DateTime.now();

    final points = <ElevationPoint>[];
    try {
      final decoded = jsonDecode(pointsRaw);
      if (decoded is List<Object?>) {
        for (final item in decoded) {
          if (item is Map<Object?, Object?> &&
              item['lat'] is num &&
              item['lng'] is num) {
            final ts = item['ts'];
            points.add(
              ElevationPoint(
                lat: (item['lat'] as num).toDouble(),
                lng: (item['lng'] as num).toDouble(),
                elevationM: item['ele'] is num
                    ? (item['ele'] as num).toDouble()
                    : null,
                timestamp: ts is String ? DateTime.tryParse(ts) : null,
              ),
            );
          }
        }
      }
    } catch (_) {}

    final waypoints = <Waypoint>[];
    final wptsRaw = row['waypoints_json'];
    if (wptsRaw is String && wptsRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(wptsRaw);
        if (decoded is List<Object?>) {
          for (final item in decoded) {
            if (item is Map<Object?, Object?> &&
                item['id'] is String &&
                item['name'] is String &&
                item['lat'] is num &&
                item['lng'] is num) {
              waypoints.add(
                Waypoint(
                  id: item['id'] as String,
                  name: item['name'] as String,
                  lat: (item['lat'] as num).toDouble(),
                  lng: (item['lng'] as num).toDouble(),
                  elevationM: item['ele'] is num
                      ? (item['ele'] as num).toDouble()
                      : null,
                  note: item['note'] is String ? item['note'] as String : null,
                ),
              );
            }
          }
        }
      } catch (_) {}
    }

    final durMs = row['duration_ms'];
    return Track(
      id: id,
      name: name,
      massif: massif,
      folderName: row['folder_id'] is String ? row['folder_id'] as String : null,
      isActivity: ((row['is_activity'] as num?)?.toInt() ?? 0) == 1,
      isPoint: ((row['is_point'] as num?)?.toInt() ?? 0) == 1,
      placeType: row['place_type'] is String ? row['place_type'] as String : null,
      duration: durMs is num ? Duration(milliseconds: durMs.toInt()) : null,
      maxSpeedKmh: row['max_speed_kmh'] is num
          ? (row['max_speed_kmh'] as num).toDouble()
          : null,
      distanceMeters: (row['distance_m'] as num?)?.toDouble() ?? 0.0,
      elevationGainMeters: (row['gain_m'] as num?)?.toDouble() ?? 0.0,
      elevationLossMeters: (row['loss_m'] as num?)?.toDouble() ?? 0.0,
      points: points,
      waypoints: waypoints,
      createdAt: createdAt,
    );
  }

  static CarnetFolder? _folderFromRow(Map<String, Object?> row) {
    final id = row['id'];
    final name = row['name'];
    if (id is! String || name is! String) return null;
    return CarnetFolder(id: id, name: name);
  }
}
