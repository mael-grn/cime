import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/provider/cache_database.dart';
import 'package:cime/models/snow_table_4d.dart';

/// Persistance SQLite des tables neige 4D hors-ligne (`cime_cache.db` → `snow_tables_4d`),
/// strictement rattachées à un `outing_id` pour garantir zéro orphelin à la suppression.
final class SnowTable4DStore {
  SnowTable4DStore({CacheDatabase? database})
      : _db = database ?? CacheDatabase.instance;

  final CacheDatabase _db;

  Future<void> saveForOuting(String outingId, SnowTable4D table) async {
    final db = await _db.database;
    await db.insert(
      'snow_tables_4d',
      <String, Object?>{
        'outing_id': outingId,
        'sector_key': table.sectorKey,
        'start_day_ms': table.startDayUtc.millisecondsSinceEpoch,
        'include_tomorrow': table.includeTomorrow ? 1 : 0,
        'computed_at_ms': table.computedAtUtc.millisecondsSinceEpoch,
        'data': table.bytes,
        'size_bytes': table.bytes.lengthInBytes,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<SnowTable4D?> loadForOuting(String outingId, String sectorKey) async {
    try {
      final db = await _db.database;
      final rows = await db.query(
        'snow_tables_4d',
        where: 'outing_id = ? AND sector_key = ?',
        whereArgs: <Object>[outingId, sectorKey],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return _decodeRow(rows.first);
    } catch (e) {
      debugPrint('SnowTable4DStore.loadForOuting error: $e');
      return null;
    }
  }

  Future<void> deleteForOuting(String outingId) async {
    try {
      final db = await _db.database;
      await db.delete(
        'snow_tables_4d',
        where: 'outing_id = ?',
        whereArgs: <Object>[outingId],
      );
    } catch (e) {
      debugPrint('SnowTable4DStore.deleteForOuting($outingId) error: $e');
    }
  }

  Future<void> deleteAll() async {
    try {
      final db = await _db.database;
      await db.delete('snow_tables_4d');
    } catch (e) {
      debugPrint('SnowTable4DStore.deleteAll error: $e');
    }
  }

  Future<int> totalSizeBytes() async {
    try {
      final db = await _db.database;
      final rows = await db.rawQuery(
        'SELECT COALESCE(SUM(size_bytes), 0) AS total FROM snow_tables_4d',
      );
      final raw = rows.first['total'];
      return raw is num ? raw.toInt() : 0;
    } catch (_) {
      return 0;
    }
  }

  static SnowTable4D? _decodeRow(Map<String, Object?> row) {
    final raw = row['data'];
    if (raw is! Uint8List || raw.length != SnowTable4D.expectedByteLength) {
      return null;
    }
    return SnowTable4D(
      sectorKey: row['sector_key'] as String,
      startDayUtc: DateTime.fromMillisecondsSinceEpoch(
        (row['start_day_ms'] as num).toInt(),
        isUtc: true,
      ),
      includeTomorrow: ((row['include_tomorrow'] as num?)?.toInt() ?? 0) == 1,
      computedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        (row['computed_at_ms'] as num).toInt(),
        isUtc: true,
      ),
      bytes: raw,
    );
  }
}
