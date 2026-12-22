import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Base SQLite locale (tuiles hors-ligne, zones pré-téléchargées et traces).
final class LocalDatabase {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();
  static const String _dbName = 'cime_offline.db';
  static const int _dbVersion = 10;

  Database? _database;
  Future<Database>? _opening;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    final inFlight = _opening;
    if (inFlight != null) {
      return inFlight;
    }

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
    final fullPath = p.join(dbPath, _dbName);
    return openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.rawQuery('PRAGMA journal_mode = WAL');
    await db.rawQuery('PRAGMA synchronous = NORMAL');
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
        is_downloaded INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (layer, z, x, y)
      )
    ''');

    await db.execute('''
      CREATE TABLE offline_regions (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        min_lat REAL NOT NULL,
        max_lat REAL NOT NULL,
        min_lng REAL NOT NULL,
        max_lng REAL NOT NULL,
        min_zoom INTEGER NOT NULL,
        max_zoom INTEGER NOT NULL,
        tile_count INTEGER NOT NULL,
        size_bytes INTEGER NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE tracks (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        massif TEXT NOT NULL,
        gpx_xml TEXT NOT NULL,
        distance_m REAL NOT NULL,
        gain_m REAL NOT NULL,
        loss_m REAL NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await _createWeatherTable(db);
    await _createSettingsTable(db);
    await _createSnowAnchorsTable(db);
    await _createMeteoFranceTables(db);
    await _createSnowTables4D(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final columns = await db.rawQuery('PRAGMA table_info(tiles)');
      final hasIsDownloaded = columns.any(
        (row) => row['name'] == 'is_downloaded',
      );
      if (!hasIsDownloaded) {
        await db.execute(
          'ALTER TABLE tiles ADD COLUMN is_downloaded INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
    if (oldVersion < 3) {
      await _createWeatherTable(db);
    }
    if (oldVersion < 4) {
      final cols = await db.rawQuery('PRAGMA table_info(weather_hours)');
      final names = cols.map((r) => r['name']).toSet();
      if (!names.contains('rel_humidity')) {
        await db.execute(
          'ALTER TABLE weather_hours ADD COLUMN rel_humidity REAL NOT NULL DEFAULT 75.0',
        );
      }
      if (!names.contains('snow_depth_cm')) {
        await db.execute(
          'ALTER TABLE weather_hours ADD COLUMN snow_depth_cm REAL',
        );
      }
    }
    if (oldVersion < 5) {
      await _createSettingsTable(db);
    }
    if (oldVersion < 6) {
      await _createSnowAnchorsTable(db);
    }
    if (oldVersion < 7) {
      await _createMeteoFranceTables(db);
    }
    if (oldVersion < 9) {
      await db.execute('DROP TABLE IF EXISTS ski_resort_cache');
    }
    if (oldVersion < 10) {
      await _createSnowTables4D(db);
    }
  }

  Future<void> _createSnowTables4D(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS snow_tables_4d (
        sector_key TEXT PRIMARY KEY,
        start_day_ms INTEGER NOT NULL,
        include_tomorrow INTEGER NOT NULL DEFAULT 0,
        computed_at_ms INTEGER NOT NULL,
        data BLOB NOT NULL
      )
    ''');
  }

  Future<void> _createMeteoFranceTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bera_cache (
        massif_id INTEGER PRIMARY KEY,
        xml_body TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS nivose_cache (
        station_id TEXT PRIMARY KEY,
        elev_m REAL NOT NULL,
        depth_cm REAL NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createSnowAnchorsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS snow_anchors (
        sector_key TEXT NOT NULL,
        point_idx INTEGER NOT NULL,
        elev_m REAL NOT NULL,
        depth_cm REAL NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (sector_key, point_idx)
      )
    ''');
  }

  Future<void> _createSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createWeatherTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS weather_hours (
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
        wind_dir REAL NOT NULL,
        cloud_pct REAL NOT NULL,
        model_elev_m REAL NOT NULL,
        rel_humidity REAL NOT NULL DEFAULT 75.0,
        snow_depth_cm REAL,
        PRIMARY KEY (sector_key, time_epoch)
      )
    ''');
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
  }
}
