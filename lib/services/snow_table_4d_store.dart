import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/models/snow_table_4d.dart';

/// Persistance SQLite des tables 4D hors-ligne (`snow_tables_4d`).
final class SnowTable4DStore {
  SnowTable4DStore({LocalDatabase? database})
      : _db = database ?? LocalDatabase.instance;

  final LocalDatabase _db;

  Future<void> save(SnowTable4D table) async {
    final db = await _db.database;
    await db.insert(
      'snow_tables_4d',
      <String, Object?>{
        'sector_key': table.sectorKey,
        'start_day_ms': table.startDayUtc.millisecondsSinceEpoch,
        'include_tomorrow': table.includeTomorrow ? 1 : 0,
        'computed_at_ms': table.computedAtUtc.millisecondsSinceEpoch,
        'data': table.bytes,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<SnowTable4D?> load(String sectorKey) async {
    try {
      final db = await _db.database;
      final rows = await db.query(
        'snow_tables_4d',
        where: 'sector_key = ?',
        whereArgs: <Object>[sectorKey],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final row = rows.first;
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
    } catch (_) {
      return null;
    }
  }

  Future<void> delete(String sectorKey) async {
    try {
      final db = await _db.database;
      await db.delete(
        'snow_tables_4d',
        where: 'sector_key = ?',
        whereArgs: <Object>[sectorKey],
      );
    } catch (_) {}
  }

  Future<void> deleteAll() async {
    try {
      final db = await _db.database;
      await db.delete('snow_tables_4d');
    } catch (_) {}
  }
}
