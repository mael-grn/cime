// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Base SQLite dédiée aux caches lourds et aux données hors-ligne régénérables :
/// tuiles cartographiques, références par sortie, météo, ancres neige et BERA.
final class CacheDatabase {
  CacheDatabase._();

  static final CacheDatabase instance = CacheDatabase._();
  static const String dbName = 'cime_cache.db';
  static const int _dbVersion = 6;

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
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('DROP TABLE IF EXISTS snow_tables_4d');
    }
    if (oldVersion < 3) {
      const weatherCols = <String>[
        'cloud_low_pct REAL',
        'cloud_mid_pct REAL',
        'cloud_high_pct REAL',
        'temp_850_c REAL',
        'temp_700_c REAL',
        'wind_800_kmh REAL',
        'wind_800_dir REAL',
      ];
      for (final col in weatherCols) {
        await _addColumnIfMissing(db, 'weather_hours', col);
      }
      const nivoseCols = <String>[
        'air_temp_c REAL',
        'wind_kmh REAL',
        'depth_delta_24h REAL',
      ];
      for (final col in nivoseCols) {
        await _addColumnIfMissing(db, 'nivose_cache', col);
      }
    }
    if (oldVersion < 4) {
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_tiles_updated_at '
        'ON tiles(updated_at)',
      );
    }
    if (oldVersion < 5) {
      await _addColumnIfMissing(db, 'weather_hours', 'wind_gusts_kmh REAL');
    }
    if (oldVersion < 6) {
      await _createLocalWindTable(db);
    }
  }

  Future<void> _createLocalWindTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_wind_hours (
        cell_key TEXT NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        time_epoch INTEGER NOT NULL,
        wind_kmh REAL NOT NULL,
        gusts_kmh REAL NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (cell_key, time_epoch)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_local_wind_coords '
      'ON local_wind_hours(lat, lng)',
    );
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String colDef,
  ) async {
    try {
      await db.execute('ALTER TABLE $table ADD COLUMN $colDef');
    } catch (_) {
      // Colonne déjà présente.
    }
  }

  Future<void> _onConfigure(Database db) async {
    await db.rawQuery('PRAGMA journal_mode = WAL');
    await db.rawQuery('PRAGMA synchronous = NORMAL');
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE tiles (
        layer TEXT NOT NULL,
        z INTEGER NOT NULL,
        x INTEGER NOT NULL,
        y INTEGER NOT NULL,
        data BLOB NOT NULL,
        size_bytes INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (layer, z, x, y)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tiles_updated_at '
      'ON tiles(updated_at)',
    );

    await db.execute('''
      CREATE TABLE outing_tile_refs (
        outing_id TEXT NOT NULL,
        layer TEXT NOT NULL,
        z INTEGER NOT NULL,
        x INTEGER NOT NULL,
        y INTEGER NOT NULL,
        PRIMARY KEY (outing_id, layer, z, x, y)
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_outing_tile_refs_tile '
      'ON outing_tile_refs(layer, z, x, y)',
    );
    await db.execute(
      'CREATE INDEX idx_outing_tile_refs_outing '
      'ON outing_tile_refs(outing_id)',
    );

    await db.execute('''
      CREATE TABLE weather_hours (
        sector_key TEXT NOT NULL,
        time_epoch INTEGER NOT NULL,
        temp_c REAL NOT NULL,
        freezing_m REAL NOT NULL,
        precip_mm REAL NOT NULL,
        rain_mm REAL NOT NULL,
        snowfall_cm REAL NOT NULL,
        direct_rad REAL NOT NULL,
        diffuse_rad REAL NOT NULL,
        wind_kmh REAL NOT NULL,
        wind_gusts_kmh REAL,
        wind_dir REAL NOT NULL,
        cloud_pct REAL NOT NULL,
        model_elev_m REAL NOT NULL,
        rel_humidity REAL NOT NULL DEFAULT 75.0,
        snow_depth_cm REAL,
        cloud_low_pct REAL,
        cloud_mid_pct REAL,
        cloud_high_pct REAL,
        temp_850_c REAL,
        temp_700_c REAL,
        wind_800_kmh REAL,
        wind_800_dir REAL,
        PRIMARY KEY (sector_key, time_epoch)
      )
    ''');

    await db.execute('''
      CREATE TABLE snow_anchors (
        sector_key TEXT NOT NULL,
        point_idx INTEGER NOT NULL,
        elev_m REAL NOT NULL,
        depth_cm REAL NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (sector_key, point_idx)
      )
    ''');

    await db.execute('''
      CREATE TABLE bera_cache (
        massif_id INTEGER PRIMARY KEY,
        xml_body TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE nivose_cache (
        station_id TEXT PRIMARY KEY,
        elev_m REAL NOT NULL,
        depth_cm REAL NOT NULL,
        air_temp_c REAL,
        wind_kmh REAL,
        depth_delta_24h REAL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await _createLocalWindTable(db);
  }

  /// Compacte le journal WAL et exécute `VACUUM` pour libérer l'espace disque OS.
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
