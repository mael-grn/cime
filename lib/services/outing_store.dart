// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/provider/user_database.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/offline_outing.dart';

/// Persistance SQLite structurée des sorties hors-ligne (`cime_user.db` → `offline_outings`).
final class OutingStore {
  OutingStore({UserDatabase? database})
      : _db = database ?? UserDatabase.instance;

  final UserDatabase _db;

  Future<List<OfflineOuting>> loadAll() async {
    try {
      final db = await _db.database;
      final rows = await db.query(
        'offline_outings',
        orderBy: 'outing_date DESC',
      );
      return <OfflineOuting>[
        for (final row in rows) ?_fromRow(row),
      ];
    } catch (e) {
      debugPrint('OutingStore.loadAll error: $e');
      return const <OfflineOuting>[];
    }
  }

  Future<void> upsert(OfflineOuting outing) async {
    try {
      final db = await _db.database;
      final sectorsJson = jsonEncode(<Map<String, int>>[
        for (final s in outing.sectors)
          <String, int>{'x': s.x, 'y': s.y, 'z': s.zoom},
      ]);
      await db.insert(
        'offline_outings',
        <String, Object?>{
          'id': outing.id,
          'track_id': outing.trackId,
          'track_name': outing.trackName,
          'outing_date': outing.outingDate.toIso8601String(),
          'expires_at': outing.expiresAt.toIso8601String(),
          'sectors_json': sectorsJson,
          'is_paused': outing.isPaused ? 1 : 0,
          'progress': outing.progress,
          'size_bytes': outing.sizeBytes,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('OutingStore.upsert(${outing.id}) error: $e');
    }
  }

  Future<void> delete(String outingId) async {
    try {
      final db = await _db.database;
      await db.delete(
        'offline_outings',
        where: 'id = ?',
        whereArgs: <Object>[outingId],
      );
    } catch (e) {
      debugPrint('OutingStore.delete($outingId) error: $e');
    }
  }

  Future<void> deleteAll() async {
    try {
      final db = await _db.database;
      await db.delete('offline_outings');
    } catch (e) {
      debugPrint('OutingStore.deleteAll error: $e');
    }
  }

  static OfflineOuting? _fromRow(Map<String, Object?> row) {
    final id = row['id'];
    final trackId = row['track_id'];
    final trackName = row['track_name'];
    final outingStr = row['outing_date'];
    final expiresStr = row['expires_at'];
    final sectorsRaw = row['sectors_json'];
    if (id is! String ||
        trackId is! String ||
        trackName is! String ||
        outingStr is! String ||
        expiresStr is! String ||
        sectorsRaw is! String) {
      return null;
    }
    final outingDate = DateTime.tryParse(outingStr);
    final expiresAt = DateTime.tryParse(expiresStr);
    if (outingDate == null || expiresAt == null) return null;

    final sectors = <GridSector>[];
    try {
      final decoded = jsonDecode(sectorsRaw);
      if (decoded is List<Object?>) {
        for (final item in decoded) {
          if (item is Map<Object?, Object?>) {
            final x = item['x'];
            final y = item['y'];
            final z = item['z'];
            if (x is num && y is num) {
              sectors.add(
                GridSector(
                  x: x.toInt(),
                  y: y.toInt(),
                  zoom: z is num ? z.toInt() : GridSector.defaultZoom,
                ),
              );
            }
          }
        }
      }
    } catch (_) {}

    final isPaused = ((row['is_paused'] as num?)?.toInt() ?? 0) == 1;
    final progress = (row['progress'] as num?)?.toDouble() ?? 1.0;
    final sizeBytes = (row['size_bytes'] as num?)?.toInt() ?? 0;

    return OfflineOuting(
      id: id,
      trackId: trackId,
      trackName: trackName,
      outingDate: outingDate,
      expiresAt: expiresAt,
      sectors: List<GridSector>.unmodifiable(sectors),
      isDownloading: isPaused,
      isPaused: isPaused,
      progress: isPaused ? progress.clamp(0.0, 0.99) : 1.0,
      statusText: isPaused ? 'En pause' : 'Prêt',
      sizeBytes: sizeBytes,
    );
  }
}
