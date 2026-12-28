// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Base SQLite dédiée aux données utilisateur durables :
/// préférences, dossiers, traces/points, épingles et registre des sorties hors-ligne.
final class UserDatabase {
  UserDatabase._();

  static final UserDatabase instance = UserDatabase._();
  static const String dbName = 'cime_user.db';
  static const int _dbVersion = 1;

  Database? _database;
  Future<Database>? _opening;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;
    final inFlight = _opening;
    if (inFlight != null) return inFlight;

    final future = _open();
    _opening = future;
    try {
      final db = await future;
      _database = db;
      return db;
    } finally {
      _opening = null;
    }
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, dbName);
    return openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.rawQuery('PRAGMA journal_mode = WAL');
    await db.rawQuery('PRAGMA synchronous = NORMAL');
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE folders (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE tracks (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        massif TEXT NOT NULL,
        folder_id TEXT,
        is_activity INTEGER NOT NULL DEFAULT 0,
        is_point INTEGER NOT NULL DEFAULT 0,
        place_type TEXT,
        duration_ms INTEGER,
        max_speed_kmh REAL,
        distance_m REAL NOT NULL DEFAULT 0,
        gain_m REAL NOT NULL DEFAULT 0,
        loss_m REAL NOT NULL DEFAULT 0,
        points_json TEXT NOT NULL,
        waypoints_json TEXT NOT NULL DEFAULT '[]',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pinned_items (
        item_id TEXT PRIMARY KEY,
        position INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE offline_outings (
        id TEXT PRIMARY KEY,
        track_id TEXT NOT NULL,
        track_name TEXT NOT NULL,
        outing_date TEXT NOT NULL,
        expires_at TEXT NOT NULL,
        sectors_json TEXT NOT NULL,
        is_paused INTEGER NOT NULL DEFAULT 0,
        progress REAL NOT NULL DEFAULT 1.0,
        size_bytes INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_offline_outings_track ON offline_outings(track_id)',
    );
  }

  /// Compacte le journal WAL et rend l'espace libre au système de fichiers.
  Future<void> compact() async {
    final db = await database;
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    await db.execute('VACUUM');
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
  }
}
