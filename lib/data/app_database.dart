import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/adaptive.dart';
import '../models/goals.dart';

/// Opens and owns the single local SQLite database (the app's source of truth).
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = p.join(dir, 'macro_tracker.db');
    return openDatabase(
      path,
      version: 3,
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
        created_at INTEGER NOT NULL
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
  }

  /// Migrations for existing installs.
  Future<void> _upgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createAdaptive(db);
    }
    if (oldVersion < 3) {
      await _createPhase3(db);
    }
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
