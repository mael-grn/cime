import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Base SQLite dédiée aux caches lourds et aux données hors-ligne régénérables :
/// tuiles cartographiques, références par sortie, tables neige 4D, météo et BERA.
final class CacheDatabase {
  CacheDatabase._();

  static final CacheDatabase instance = CacheDatabase._();
  static const String dbName = 'cime_cache.db';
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
      CREATE TABLE snow_tables_4d (
        outing_id TEXT NOT NULL,
        sector_key TEXT NOT NULL,
        start_day_ms INTEGER NOT NULL,
        include_tomorrow INTEGER NOT NULL DEFAULT 0,
        computed_at_ms INTEGER NOT NULL,
        data BLOB NOT NULL,
        size_bytes INTEGER NOT NULL,
        PRIMARY KEY (outing_id, sector_key)
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_snow_tables_4d_sector ON snow_tables_4d(sector_key)',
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
        wind_dir REAL NOT NULL,
        cloud_pct REAL NOT NULL,
        model_elev_m REAL NOT NULL,
        rel_humidity REAL NOT NULL DEFAULT 75.0,
        snow_depth_cm REAL,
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
        updated_at INTEGER NOT NULL
      )
    ''');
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
