import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/adaptive.dart';
import '../models/goals.dart';
import '../models/profile.dart';

/// Opens and owns one profile's local SQLite database (the app's source of
/// truth). Each profile has its own file, so nothing can mix between people.
class AppDatabase {
  AppDatabase._(this._fileName);

  static final Map<int, AppDatabase> _byProfile = {};

  /// Databases stay open once used, so a save that is still running when the
  /// user switches profiles finishes in the profile it started in.
  factory AppDatabase.forProfile(int id) => _byProfile[id] ??= AppDatabase._(
      // The first profile keeps the file the app used before profiles existed.
      id == Profile.firstId ? 'macro_tracker.db' : 'macro_tracker_p$id.db');

  final String _fileName;

  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = p.join(dir, _fileName);
    return openDatabase(
      path,
      version: 5,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _create,
      onUpgrade: _upgrade,
    );
  }

  Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE foods (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        source     TEXT NOT NULL,
        source_id  TEXT NOT NULL,
        name       TEXT NOT NULL,
        brand      TEXT,
        kcal       REAL NOT NULL,
        protein    REAL NOT NULL,
        carbs      REAL NOT NULL,
        fat        REAL NOT NULL,
        servings   TEXT,
        last_used  INTEGER NOT NULL,
        UNIQUE(source, source_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE diary_entries (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        date       TEXT NOT NULL,
        meal       INTEGER NOT NULL,
        name       TEXT NOT NULL,
        brand      TEXT,
        grams      REAL NOT NULL,
        kcal       REAL NOT NULL,
        protein    REAL NOT NULL,
        carbs      REAL NOT NULL,
        fat        REAL NOT NULL,
        food_id    INTEGER,
        created_at INTEGER NOT NULL,
        serving_label TEXT
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_diary_date ON diary_entries(date)');

    await db.execute('''
      CREATE TABLE goals (
        id      INTEGER PRIMARY KEY,
        kcal    REAL NOT NULL,
        protein REAL NOT NULL,
        carbs   REAL NOT NULL,
        fat     REAL NOT NULL
      )
    ''');
    await db.insert('goals', Goals.defaults.toDb());

    await db.execute('''
      CREATE TABLE weights (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        date       TEXT NOT NULL UNIQUE,
        kg         REAL NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await _createAdaptive(db);
    await _createPhase3(db);
    await _createMissingFoods(db);
    await _createCalibration(db);
  }

  /// Migrations for existing installs.
  Future<void> _upgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createAdaptive(db);
    }
    if (oldVersion < 3) {
      await _createPhase3(db);
    }
    if (oldVersion < 4) {
      await db.execute(
          'ALTER TABLE diary_entries ADD COLUMN serving_label TEXT');
      await _createMissingFoods(db);
    }
    if (oldVersion < 5) {
      await _createCalibration(db);
    }
  }

  /// Phase 5: per-user AI-estimate calibration. Each row is one confirmed AI
  /// item — what the model first estimated vs. what the user actually logged —
  /// from which a standing bias-correction factor is learned.
  Future<void> _createCalibration(Database db) async {
    await db.execute('''
      CREATE TABLE ai_calibration (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        ai_kcal    REAL NOT NULL,
        final_kcal REAL NOT NULL,
        ai_grams   REAL NOT NULL,
        final_grams REAL NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  /// Phase 3.5: queued reports of foods the search couldn't find, so popular
  /// ones can be added to the shared database later.
  Future<void> _createMissingFoods(Database db) async {
    await db.execute('''
      CREATE TABLE missing_foods (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        query      TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createAdaptive(Database db) async {
    await db.execute('''
      CREATE TABLE adaptive (
        id             INTEGER PRIMARY KEY,
        enabled        INTEGER NOT NULL,
        goal_rate      REAL NOT NULL,
        protein_per_kg REAL NOT NULL,
        fat_pct        REAL NOT NULL,
        seed_tdee      REAL NOT NULL
      )
    ''');
    await db.insert('adaptive', AdaptiveSettings.defaults.toDb());
  }

  /// Phase 3: favorites, saved meals, and recipes.
  Future<void> _createPhase3(Database db) async {
    await db.execute('''
      CREATE TABLE favorites (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        source     TEXT NOT NULL,
        source_id  TEXT NOT NULL,
        name       TEXT NOT NULL,
        brand      TEXT,
        kcal       REAL NOT NULL,
        protein    REAL NOT NULL,
        carbs      REAL NOT NULL,
        fat        REAL NOT NULL,
        servings   TEXT,
        created_at INTEGER NOT NULL,
        UNIQUE(source, source_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE meals (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        name       TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE meal_items (
        id      INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_id INTEGER NOT NULL,
        name    TEXT NOT NULL,
        brand   TEXT,
        grams   REAL NOT NULL,
        kcal    REAL NOT NULL,
        protein REAL NOT NULL,
        carbs   REAL NOT NULL,
        fat     REAL NOT NULL,
        FOREIGN KEY(meal_id) REFERENCES meals(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE recipes (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        name       TEXT NOT NULL,
        servings   REAL NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE recipe_items (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        recipe_id INTEGER NOT NULL,
        name      TEXT NOT NULL,
        brand     TEXT,
        grams     REAL NOT NULL,
        kcal      REAL NOT NULL,
        protein   REAL NOT NULL,
        carbs     REAL NOT NULL,
        fat       REAL NOT NULL,
        FOREIGN KEY(recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
      )
    ''');
  }
}
