import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Local SQLite database mirroring AudricTracker's 8 normalized Supabase tables.
class AppDatabase {
  AppDatabase._(this.db);

  static const _dbName = 'audric_tracker.db';
  static const _dbVersion = 1;

  final Database db;

  static Future<AppDatabase> open() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, _dbName);
    final db = await openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
    );
    return AppDatabase._(db);
  }

  /// Opens an in-memory database (used by unit tests).
  static Future<AppDatabase> openInMemory(DatabaseFactory factory) async {
    final db = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: _onCreate,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE profiles (
        id TEXT PRIMARY KEY,
        display_name TEXT NOT NULL,
        gender TEXT NOT NULL,
        birth_date TEXT NOT NULL,
        height_cm REAL NOT NULL,
        current_weight_kg REAL NOT NULL,
        body_fat_pct REAL,
        activity_level TEXT NOT NULL,
        exercise_days_per_week INTEGER NOT NULL DEFAULT 0,
        bmr_formula TEXT NOT NULL DEFAULT 'mifflin_st_jeor',
        goal_type TEXT NOT NULL DEFAULT 'maintain',
        daily_calorie_target INTEGER NOT NULL,
        protein_target_g REAL NOT NULL,
        carbs_target_g REAL NOT NULL,
        fat_target_g REAL NOT NULL,
        fiber_target_g REAL NOT NULL DEFAULT 30,
        sugar_limit_g REAL NOT NULL DEFAULT 50,
        sodium_limit_mg REAL NOT NULL DEFAULT 2000,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL
      );
    ''');

    await db.execute('''
      CREATE TABLE weight_logs (
        id TEXT PRIMARY KEY,
        logged_date TEXT NOT NULL,
        weight_kg REAL NOT NULL,
        body_fat_pct REAL,
        note TEXT,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      );
    ''');
    await db.execute(
      'CREATE INDEX idx_weight_logs_date ON weight_logs (logged_date DESC);',
    );

    await db.execute('''
      CREATE TABLE packaged_products (
        barcode TEXT PRIMARY KEY,
        product_name TEXT NOT NULL,
        brand TEXT,
        serving_size_g REAL NOT NULL DEFAULT 100,
        calories_per_serving REAL NOT NULL DEFAULT 0,
        protein_g REAL NOT NULL DEFAULT 0,
        carbs_g REAL NOT NULL DEFAULT 0,
        fat_g REAL NOT NULL DEFAULT 0,
        fiber_g REAL NOT NULL DEFAULT 0,
        sugar_g REAL NOT NULL DEFAULT 0,
        sodium_mg REAL NOT NULL DEFAULT 0,
        source TEXT NOT NULL DEFAULT 'open_food_facts',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL
      );
    ''');

    await db.execute('''
      CREATE TABLE meals (
        id TEXT PRIMARY KEY,
        eaten_date TEXT NOT NULL,
        eaten_at TEXT NOT NULL,
        meal_slot TEXT NOT NULL,
        title TEXT NOT NULL,
        source TEXT NOT NULL,
        ai_confidence TEXT,
        ai_notes TEXT,
        local_image_path TEXT,
        total_calories REAL NOT NULL DEFAULT 0,
        total_protein_g REAL NOT NULL DEFAULT 0,
        total_carbs_g REAL NOT NULL DEFAULT 0,
        total_fat_g REAL NOT NULL DEFAULT 0,
        total_fiber_g REAL NOT NULL DEFAULT 0,
        total_sugar_g REAL NOT NULL DEFAULT 0,
        total_sodium_mg REAL NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      );
    ''');
    await db.execute(
      'CREATE INDEX idx_meals_date ON meals (eaten_date DESC, eaten_at DESC);',
    );

    await db.execute('''
      CREATE TABLE meal_items (
        id TEXT PRIMARY KEY,
        meal_id TEXT NOT NULL REFERENCES meals(id) ON DELETE CASCADE,
        eaten_date TEXT NOT NULL,
        food_name TEXT NOT NULL,
        food_category TEXT,
        portion_label TEXT NOT NULL DEFAULT '1 porsi',
        grams REAL NOT NULL DEFAULT 0,
        portion_multiplier REAL NOT NULL DEFAULT 1.0,
        barcode TEXT,
        calories REAL NOT NULL DEFAULT 0,
        protein_g REAL NOT NULL DEFAULT 0,
        carbs_g REAL NOT NULL DEFAULT 0,
        fat_g REAL NOT NULL DEFAULT 0,
        fiber_g REAL NOT NULL DEFAULT 0,
        sugar_g REAL NOT NULL DEFAULT 0,
        sodium_mg REAL NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      );
    ''');
    await db.execute('CREATE INDEX idx_meal_items_meal ON meal_items (meal_id);');
    await db.execute(
      'CREATE INDEX idx_meal_items_date ON meal_items (eaten_date DESC);',
    );

    await db.execute('''
      CREATE TABLE meal_item_micronutrients (
        meal_item_id TEXT PRIMARY KEY REFERENCES meal_items(id) ON DELETE CASCADE,
        eaten_date TEXT NOT NULL,
        vitamin_a_mcg REAL NOT NULL DEFAULT 0,
        vitamin_c_mg REAL NOT NULL DEFAULT 0,
        vitamin_d_mcg REAL NOT NULL DEFAULT 0,
        vitamin_b12_mcg REAL NOT NULL DEFAULT 0,
        calcium_mg REAL NOT NULL DEFAULT 0,
        iron_mg REAL NOT NULL DEFAULT 0,
        potassium_mg REAL NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL
      );
    ''');
    await db.execute(
      'CREATE INDEX idx_micros_date ON meal_item_micronutrients (eaten_date DESC);',
    );

    await db.execute('''
      CREATE TABLE favorite_meals (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        default_meal_slot TEXT NOT NULL DEFAULT 'sarapan',
        total_calories REAL NOT NULL DEFAULT 0,
        total_protein_g REAL NOT NULL DEFAULT 0,
        use_count INTEGER NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      );
    ''');

    await db.execute('''
      CREATE TABLE favorite_meal_items (
        id TEXT PRIMARY KEY,
        favorite_meal_id TEXT NOT NULL REFERENCES favorite_meals(id) ON DELETE CASCADE,
        food_name TEXT NOT NULL,
        food_category TEXT,
        portion_label TEXT NOT NULL DEFAULT '1 porsi',
        grams REAL NOT NULL DEFAULT 0,
        calories REAL NOT NULL DEFAULT 0,
        protein_g REAL NOT NULL DEFAULT 0,
        carbs_g REAL NOT NULL DEFAULT 0,
        fat_g REAL NOT NULL DEFAULT 0,
        fiber_g REAL NOT NULL DEFAULT 0,
        sugar_g REAL NOT NULL DEFAULT 0,
        sodium_mg REAL NOT NULL DEFAULT 0,
        vitamin_a_mcg REAL NOT NULL DEFAULT 0,
        vitamin_c_mg REAL NOT NULL DEFAULT 0,
        vitamin_d_mcg REAL NOT NULL DEFAULT 0,
        vitamin_b12_mcg REAL NOT NULL DEFAULT 0,
        calcium_mg REAL NOT NULL DEFAULT 0,
        iron_mg REAL NOT NULL DEFAULT 0,
        potassium_mg REAL NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        updated_at TEXT NOT NULL
      );
    ''');
    await db.execute(
      'CREATE INDEX idx_fav_items_fav ON favorite_meal_items (favorite_meal_id);',
    );
  }

  Future<void> close() => db.close();
}
