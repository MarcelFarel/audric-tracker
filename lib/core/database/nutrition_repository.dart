import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../nutrition/nutrition_calculator.dart';
import '../nutrition/nutrition_models.dart';
import '../utils/date_formatters.dart';
import 'app_database.dart';

class NutritionRepository {
  NutritionRepository(this._appDb);

  final AppDatabase _appDb;
  static const _uuid = Uuid();

  Database get _db => _appDb.db;

  // ---------------------------------------------------------------------------
  // 1. Profile
  // ---------------------------------------------------------------------------
  Future<UserProfile?> getProfile() async {
    final rows = await _db.query('profiles', limit: 1);
    if (rows.isEmpty) return null;
    final r = rows.first;
    return UserProfile(
      id: r['id'] as String,
      displayName: r['display_name'] as String,
      gender: Gender.fromValue(r['gender'] as String),
      birthDate: DateTime.parse(r['birth_date'] as String),
      heightCm: (r['height_cm'] as num).toDouble(),
      currentWeightKg: (r['current_weight_kg'] as num).toDouble(),
      bodyFatPct: (r['body_fat_pct'] as num?)?.toDouble(),
      activityLevel: ActivityLevel.fromValue(r['activity_level'] as String),
      exerciseDaysPerWeek: (r['exercise_days_per_week'] as num).toInt(),
      bmrFormula: BmrFormula.fromValue(r['bmr_formula'] as String),
      goalType: GoalType.fromValue(r['goal_type'] as String),
      dailyCalorieTarget: (r['daily_calorie_target'] as num).toInt(),
      proteinTargetG: (r['protein_target_g'] as num).toDouble(),
      carbsTargetG: (r['carbs_target_g'] as num).toDouble(),
      fatTargetG: (r['fat_target_g'] as num).toDouble(),
      fiberTargetG: (r['fiber_target_g'] as num).toDouble(),
      sugarLimitG: (r['sugar_limit_g'] as num).toDouble(),
      sodiumLimitMg: (r['sodium_limit_mg'] as num).toDouble(),
      updatedAt: DateTime.parse(r['updated_at'] as String),
    );
  }

  Future<void> saveProfile(UserProfile p, {bool markPending = true}) async {
    await _db.insert(
      'profiles',
      {
        'id': p.id,
        'display_name': p.displayName,
        'gender': p.gender.value,
        'birth_date': formatIsoDate(p.birthDate),
        'height_cm': p.heightCm,
        'current_weight_kg': p.currentWeightKg,
        'body_fat_pct': p.bodyFatPct,
        'activity_level': p.activityLevel.value,
        'exercise_days_per_week': p.exerciseDaysPerWeek,
        'bmr_formula': p.bmrFormula.value,
        'goal_type': p.goalType.value,
        'daily_calorie_target': p.dailyCalorieTarget,
        'protein_target_g': p.proteinTargetG,
        'carbs_target_g': p.carbsTargetG,
        'fat_target_g': p.fatTargetG,
        'fiber_target_g': p.fiberTargetG,
        'sugar_limit_g': p.sugarLimitG,
        'sodium_limit_mg': p.sodiumLimitMg,
        'sync_status': markPending ? 'pending' : 'synced',
        'updated_at': p.updatedAt.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Weight Logs
  // ---------------------------------------------------------------------------
  Future<void> logWeight({
    required double weightKg,
    double? bodyFatPct,
    String? note,
    DateTime? date,
  }) async {
    final now = DateTime.now().toUtc();
    final loggedDate = formatIsoDate(date ?? DateTime.now());
    final existing = await _db.query(
      'weight_logs',
      where: 'logged_date = ? AND deleted_at IS NULL',
      whereArgs: [loggedDate],
      limit: 1,
    );
    final id = existing.isNotEmpty ? existing.first['id'] as String : _uuid.v4();
    await _db.insert(
      'weight_logs',
      {
        'id': id,
        'logged_date': loggedDate,
        'weight_kg': weightKg,
        'body_fat_pct': bodyFatPct,
        'note': note?.trim().isEmpty == true ? null : note?.trim(),
        'sync_status': 'pending',
        'updated_at': now.toIso8601String(),
        'deleted_at': null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<WeightLogRecord>> getWeightLogs({int limit = 30}) async {
    final rows = await _db.query(
      'weight_logs',
      where: 'deleted_at IS NULL',
      orderBy: 'logged_date DESC',
      limit: limit,
    );
    return rows
        .map(
          (r) => WeightLogRecord(
            id: r['id'] as String,
            loggedDate: r['logged_date'] as String,
            weightKg: (r['weight_kg'] as num).toDouble(),
            bodyFatPct: (r['body_fat_pct'] as num?)?.toDouble(),
            note: r['note'] as String?,
            updatedAt: DateTime.parse(r['updated_at'] as String),
            deletedAt: r['deleted_at'] != null
                ? DateTime.parse(r['deleted_at'] as String)
                : null,
          ),
        )
        .toList();
  }

  // ---------------------------------------------------------------------------
  // 3. Meals, Meal Items & Micronutrients
  // ---------------------------------------------------------------------------
  Future<String> saveMealWithItems({
    String? existingMealId,
    required DateTime eatenAt,
    required MealSlot mealSlot,
    required String title,
    required LogSource source,
    AiConfidence? aiConfidence,
    String? aiNotes,
    String? localImagePath,
    required List<MealItemRecord> items,
  }) async {
    final now = DateTime.now().toUtc();
    final mealId = existingMealId ?? _uuid.v4();
    final eatenDate = formatIsoDate(eatenAt);
    final activeItems = items.where((i) => i.deletedAt == null).toList();
    final sums = NutritionCalculator.sumItems(activeItems);

    await _db.transaction((txn) async {
      await _upsertRow(
        txn,
        'meals',
        {
          'id': mealId,
          'eaten_date': eatenDate,
          'eaten_at': eatenAt.toUtc().toIso8601String(),
          'meal_slot': mealSlot.value,
          'title': title.trim().isEmpty ? 'Catatan Makan' : title.trim(),
          'source': source.value,
          'ai_confidence': aiConfidence?.value,
          'ai_notes': aiNotes?.trim().isEmpty == true ? null : aiNotes?.trim(),
          'local_image_path': localImagePath,
          'total_calories': sums.calories,
          'total_protein_g': sums.proteinG,
          'total_carbs_g': sums.carbsG,
          'total_fat_g': sums.fatG,
          'total_fiber_g': sums.fiberG,
          'total_sugar_g': sums.sugarG,
          'total_sodium_mg': sums.sodiumMg,
          'sync_status': 'pending',
          'updated_at': now.toIso8601String(),
          'deleted_at': null,
        },
        'id',
      );

      if (existingMealId != null) {
        final existingRows = await txn.query(
          'meal_items',
          columns: ['id'],
          where: 'meal_id = ? AND deleted_at IS NULL',
          whereArgs: [mealId],
        );
        final incomingIds = activeItems
            .map((i) => i.id)
            .where((id) => id.isNotEmpty)
            .toSet();
        final nowIso = now.toIso8601String();
        for (final row in existingRows) {
          final oldId = row['id'] as String;
          if (!incomingIds.contains(oldId)) {
            await txn.update(
              'meal_items',
              {
                'deleted_at': nowIso,
                'updated_at': nowIso,
                'sync_status': 'pending',
              },
              where: 'id = ?',
              whereArgs: [oldId],
            );
          }
        }
      }

      for (final item in activeItems) {
        final itemId = item.id.isEmpty ? _uuid.v4() : item.id;
        await _upsertRow(
          txn,
          'meal_items',
          {
            'id': itemId,
            'meal_id': mealId,
            'eaten_date': eatenDate,
            'food_name': item.foodName.trim(),
            'food_category': item.foodCategory,
            'portion_label': item.portionLabel,
            'grams': item.grams,
            'portion_multiplier': item.portionMultiplier,
            'barcode': item.barcode,
            'calories': item.calories,
            'protein_g': item.proteinG,
            'carbs_g': item.carbsG,
            'fat_g': item.fatG,
            'fiber_g': item.fiberG,
            'sugar_g': item.sugarG,
            'sodium_mg': item.sodiumMg,
            'sync_status': 'pending',
            'updated_at': now.toIso8601String(),
            'deleted_at': null,
          },
          'id',
        );

        await _upsertRow(
          txn,
          'meal_item_micronutrients',
          {
            'meal_item_id': itemId,
            'eaten_date': eatenDate,
            ...item.micros.toMap(),
            'sync_status': 'pending',
            'updated_at': now.toIso8601String(),
          },
          'meal_item_id',
        );
      }
    });

    return mealId;
  }

  Future<void> _upsertRow(
    Transaction txn,
    String table,
    Map<String, Object?> values,
    String conflictColumn,
  ) async {
    final cols = values.keys.toList();
    final placeholders = List.filled(cols.length, '?').join(', ');
    final updates = cols
        .where((c) => c != conflictColumn)
        .map((c) => '$c = excluded.$c')
        .join(', ');
    final sql =
        'INSERT INTO $table (${cols.join(', ')}) VALUES ($placeholders) '
        'ON CONFLICT($conflictColumn) DO UPDATE SET $updates';
    await txn.rawInsert(sql, cols.map((c) => values[c]).toList());
  }

  Future<List<MealRecord>> getMealsByDate(DateTime date) async {
    final isoDate = formatIsoDate(date);
    final mealRows = await _db.query(
      'meals',
      where: 'eaten_date = ? AND deleted_at IS NULL',
      whereArgs: [isoDate],
      orderBy: 'eaten_at ASC',
    );
    if (mealRows.isEmpty) return [];

    final mealIds = mealRows.map((m) => m['id'] as String).toList();
    final placeholders = List.filled(mealIds.length, '?').join(',');
    final itemRows = await _db.rawQuery(
      '''
      SELECT mi.*,
             mic.vitamin_a_mcg, mic.vitamin_c_mg, mic.vitamin_d_mcg,
             mic.vitamin_b12_mcg, mic.calcium_mg, mic.iron_mg, mic.potassium_mg
      FROM meal_items mi
      LEFT JOIN meal_item_micronutrients mic ON mic.meal_item_id = mi.id
      WHERE mi.meal_id IN ($placeholders) AND mi.deleted_at IS NULL
      ORDER BY mi.rowid ASC
      ''',
      mealIds,
    );

    final itemsByMeal = <String, List<MealItemRecord>>{};
    for (final r in itemRows) {
      final mealId = r['meal_id'] as String;
      itemsByMeal.putIfAbsent(mealId, () => []).add(
        MealItemRecord(
          id: r['id'] as String,
          mealId: mealId,
          eatenDate: r['eaten_date'] as String,
          foodName: r['food_name'] as String,
          foodCategory: r['food_category'] as String?,
          portionLabel: r['portion_label'] as String,
          grams: (r['grams'] as num).toDouble(),
          portionMultiplier: (r['portion_multiplier'] as num).toDouble(),
          barcode: r['barcode'] as String?,
          calories: (r['calories'] as num).toDouble(),
          proteinG: (r['protein_g'] as num).toDouble(),
          carbsG: (r['carbs_g'] as num).toDouble(),
          fatG: (r['fat_g'] as num).toDouble(),
          fiberG: (r['fiber_g'] as num).toDouble(),
          sugarG: (r['sugar_g'] as num).toDouble(),
          sodiumMg: (r['sodium_mg'] as num).toDouble(),
          micros: Micronutrients.fromMap(r),
          updatedAt: DateTime.parse(r['updated_at'] as String),
        ),
      );
    }

    return mealRows.map((r) {
      final id = r['id'] as String;
      return MealRecord(
        id: id,
        eatenDate: r['eaten_date'] as String,
        eatenAt: DateTime.parse(r['eaten_at'] as String).toLocal(),
        mealSlot: MealSlot.fromValue(r['meal_slot'] as String),
        title: r['title'] as String,
        source: LogSource.fromValue(r['source'] as String),
        aiConfidence: AiConfidence.fromValue(r['ai_confidence'] as String?),
        aiNotes: r['ai_notes'] as String?,
        localImagePath: r['local_image_path'] as String?,
        totalCalories: (r['total_calories'] as num).toDouble(),
        totalProteinG: (r['total_protein_g'] as num).toDouble(),
        totalCarbsG: (r['total_carbs_g'] as num).toDouble(),
        totalFatG: (r['total_fat_g'] as num).toDouble(),
        totalFiberG: (r['total_fiber_g'] as num).toDouble(),
        totalSugarG: (r['total_sugar_g'] as num).toDouble(),
        totalSodiumMg: (r['total_sodium_mg'] as num).toDouble(),
        items: itemsByMeal[id] ?? const [],
        updatedAt: DateTime.parse(r['updated_at'] as String),
      );
    }).toList();
  }

  Future<void> softDeleteMeal(String mealId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction((txn) async {
      await txn.update(
        'meals',
        {'deleted_at': now, 'updated_at': now, 'sync_status': 'pending'},
        where: 'id = ?',
        whereArgs: [mealId],
      );
      await txn.update(
        'meal_items',
        {'deleted_at': now, 'updated_at': now, 'sync_status': 'pending'},
        where: 'meal_id = ?',
        whereArgs: [mealId],
      );
    });
  }

  Future<void> restoreMeal(String mealId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction((txn) async {
      await txn.update(
        'meals',
        {'deleted_at': null, 'updated_at': now, 'sync_status': 'pending'},
        where: 'id = ?',
        whereArgs: [mealId],
      );
      await txn.update(
        'meal_items',
        {'deleted_at': null, 'updated_at': now, 'sync_status': 'pending'},
        where: 'meal_id = ?',
        whereArgs: [mealId],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // 4. Daily & Weekly Analytics + Top Foods
  // ---------------------------------------------------------------------------
  Future<DailyNutritionSummary> getDailySummary(DateTime date) async {
    final meals = await getMealsByDate(date);
    double cal = 0, pro = 0, carb = 0, fat = 0, fib = 0, sug = 0, sod = 0;
    var micro = Micronutrients.zero;
    for (final m in meals) {
      cal += m.totalCalories;
      pro += m.totalProteinG;
      carb += m.totalCarbsG;
      fat += m.totalFatG;
      fib += m.totalFiberG;
      sug += m.totalSugarG;
      sod += m.totalSodiumMg;
      micro = micro + m.totalMicros;
    }
    return DailyNutritionSummary(
      eatenDate: formatIsoDate(date),
      mealsCount: meals.length,
      calories: cal,
      proteinG: pro,
      carbsG: carb,
      fatG: fat,
      fiberG: fib,
      sugarG: sug,
      sodiumMg: sod,
      micros: micro,
    );
  }

  Future<List<DailyNutritionSummary>> getDailySummariesRange({
    required DateTime from,
    required DateTime to,
  }) async {
    final fromIso = formatIsoDate(from);
    final toIso = formatIsoDate(to);
    final rows = await _db.rawQuery(
      '''
      SELECT eaten_date,
             COUNT(*) AS meals_count,
             SUM(total_calories) AS calories,
             SUM(total_protein_g) AS protein_g,
             SUM(total_carbs_g) AS carbs_g,
             SUM(total_fat_g) AS fat_g,
             SUM(total_fiber_g) AS fiber_g,
             SUM(total_sugar_g) AS sugar_g,
             SUM(total_sodium_mg) AS sodium_mg
      FROM meals
      WHERE deleted_at IS NULL AND eaten_date BETWEEN ? AND ?
      GROUP BY eaten_date
      ORDER BY eaten_date ASC
      ''',
      [fromIso, toIso],
    );

    return rows
        .map(
          (r) => DailyNutritionSummary(
            eatenDate: r['eaten_date'] as String,
            mealsCount: (r['meals_count'] as num).toInt(),
            calories: (r['calories'] as num?)?.toDouble() ?? 0,
            proteinG: (r['protein_g'] as num?)?.toDouble() ?? 0,
            carbsG: (r['carbs_g'] as num?)?.toDouble() ?? 0,
            fatG: (r['fat_g'] as num?)?.toDouble() ?? 0,
            fiberG: (r['fiber_g'] as num?)?.toDouble() ?? 0,
            sugarG: (r['sugar_g'] as num?)?.toDouble() ?? 0,
            sodiumMg: (r['sodium_mg'] as num?)?.toDouble() ?? 0,
            micros: Micronutrients.zero,
          ),
        )
        .toList();
  }

  Future<List<TopFoodStat>> getTopFoods({int limit = 15, String? query}) async {
    final filter = query?.trim().toLowerCase();
    final hasFilter = filter != null && filter.isNotEmpty;
    final rows = await _db.rawQuery(
      '''
      SELECT MIN(mi.food_name) AS food_name,
             COUNT(*) AS times_eaten,
             AVG(mi.grams) AS avg_grams,
             SUM(mi.calories) AS total_calories,
             SUM(mi.protein_g) AS total_protein_g,
             SUM(mi.sugar_g) AS total_sugar_g
      FROM meal_items mi
      JOIN meals m ON m.id = mi.meal_id AND m.deleted_at IS NULL
      WHERE mi.deleted_at IS NULL
      ${hasFilter ? 'AND LOWER(mi.food_name) LIKE ?' : ''}
      GROUP BY LOWER(TRIM(mi.food_name))
      ORDER BY total_calories DESC, times_eaten DESC
      LIMIT ?
      ''',
      hasFilter ? ['%$filter%', limit] : [limit],
    );

    return rows
        .map(
          (r) => TopFoodStat(
            foodName: r['food_name'] as String,
            timesEaten: (r['times_eaten'] as num).toInt(),
            avgGrams: (r['avg_grams'] as num?)?.toDouble() ?? 0,
            totalCalories: (r['total_calories'] as num?)?.toDouble() ?? 0,
            totalProteinG: (r['total_protein_g'] as num?)?.toDouble() ?? 0,
            totalSugarG: (r['total_sugar_g'] as num?)?.toDouble() ?? 0,
          ),
        )
        .toList();
  }

  // ---------------------------------------------------------------------------
  // 5. Favorites (100% offline quick repeat)
  // ---------------------------------------------------------------------------
  Future<String> saveFavorite({
    required String title,
    required MealSlot defaultSlot,
    required List<MealItemRecord> items,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final favId = _uuid.v4();
    final sums = NutritionCalculator.sumItems(items);

    await _db.transaction((txn) async {
      await txn.insert('favorite_meals', {
        'id': favId,
        'title': title.trim(),
        'default_meal_slot': defaultSlot.value,
        'total_calories': sums.calories,
        'total_protein_g': sums.proteinG,
        'use_count': 1,
        'sync_status': 'pending',
        'updated_at': now,
        'deleted_at': null,
      });

      for (final item in items) {
        await txn.insert('favorite_meal_items', {
          'id': _uuid.v4(),
          'favorite_meal_id': favId,
          'food_name': item.foodName,
          'food_category': item.foodCategory,
          'portion_label': item.portionLabel,
          'grams': item.grams,
          'calories': item.calories,
          'protein_g': item.proteinG,
          'carbs_g': item.carbsG,
          'fat_g': item.fatG,
          'fiber_g': item.fiberG,
          'sugar_g': item.sugarG,
          'sodium_mg': item.sodiumMg,
          ...item.micros.toMap(),
          'sync_status': 'pending',
          'updated_at': now,
        });
      }
    });

    return favId;
  }

  Future<List<FavoriteMealRecord>> getFavorites() async {
    final favRows = await _db.query(
      'favorite_meals',
      where: 'deleted_at IS NULL',
      orderBy: 'use_count DESC, updated_at DESC',
    );
    if (favRows.isEmpty) return [];

    final ids = favRows.map((e) => e['id'] as String).toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    final itemRows = await _db.rawQuery(
      'SELECT * FROM favorite_meal_items WHERE favorite_meal_id IN ($placeholders)',
      ids,
    );

    final byFav = <String, List<MealItemRecord>>{};
    final todayIso = formatIsoDate(DateTime.now());
    for (final r in itemRows) {
      final favId = r['favorite_meal_id'] as String;
      byFav.putIfAbsent(favId, () => []).add(
        MealItemRecord(
          id: r['id'] as String,
          mealId: '',
          eatenDate: todayIso,
          foodName: r['food_name'] as String,
          foodCategory: r['food_category'] as String?,
          portionLabel: r['portion_label'] as String,
          grams: (r['grams'] as num).toDouble(),
          calories: (r['calories'] as num).toDouble(),
          proteinG: (r['protein_g'] as num).toDouble(),
          carbsG: (r['carbs_g'] as num).toDouble(),
          fatG: (r['fat_g'] as num).toDouble(),
          fiberG: (r['fiber_g'] as num).toDouble(),
          sugarG: (r['sugar_g'] as num).toDouble(),
          sodiumMg: (r['sodium_mg'] as num).toDouble(),
          micros: Micronutrients.fromMap(r),
          updatedAt: DateTime.parse(r['updated_at'] as String),
        ),
      );
    }

    return favRows.map((r) {
      final id = r['id'] as String;
      return FavoriteMealRecord(
        id: id,
        title: r['title'] as String,
        defaultMealSlot: MealSlot.fromValue(r['default_meal_slot'] as String),
        totalCalories: (r['total_calories'] as num).toDouble(),
        totalProteinG: (r['total_protein_g'] as num).toDouble(),
        useCount: (r['use_count'] as num).toInt(),
        items: byFav[id] ?? const [],
        updatedAt: DateTime.parse(r['updated_at'] as String),
      );
    }).toList();
  }

  Future<String> logFromFavorite(
    FavoriteMealRecord fav, {
    DateTime? eatenAt,
    MealSlot? slot,
    double multiplier = 1.0,
  }) async {
    final when = eatenAt ?? DateTime.now();
    final scaledItems = fav.items
        .map(
          (i) => MealItemRecord(
            id: _uuid.v4(),
            mealId: '',
            eatenDate: formatIsoDate(when),
            foodName: i.foodName,
            foodCategory: i.foodCategory,
            portionLabel: i.portionLabel,
            grams: i.grams,
            calories: i.calories,
            proteinG: i.proteinG,
            carbsG: i.carbsG,
            fatG: i.fatG,
            fiberG: i.fiberG,
            sugarG: i.sugarG,
            sodiumMg: i.sodiumMg,
            micros: i.micros,
            updatedAt: DateTime.now().toUtc(),
          ).withMultiplier(multiplier),
        )
        .toList();

    final mealId = await saveMealWithItems(
      eatenAt: when,
      mealSlot: slot ?? MealSlot.fromTime(when),
      title: fav.title,
      source: LogSource.favorite,
      items: scaledItems,
    );

    await _db.rawUpdate(
      '''
      UPDATE favorite_meals
      SET use_count = use_count + 1, sync_status = 'pending', updated_at = ?
      WHERE id = ?
      ''',
      [DateTime.now().toUtc().toIso8601String(), fav.id],
    );

    return mealId;
  }

  Future<void> deleteFavorite(String favoriteId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.update(
      'favorite_meals',
      {'deleted_at': now, 'updated_at': now, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [favoriteId],
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Packaged Products (Barcode + Label AI Cache)
  // ---------------------------------------------------------------------------
  Future<PackagedProductRecord?> getPackagedProduct(String barcode) async {
    final rows = await _db.query(
      'packaged_products',
      where: 'barcode = ?',
      whereArgs: [barcode.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return PackagedProductRecord(
      barcode: r['barcode'] as String,
      productName: r['product_name'] as String,
      brand: r['brand'] as String?,
      servingSizeG: (r['serving_size_g'] as num).toDouble(),
      caloriesPerServing: (r['calories_per_serving'] as num).toDouble(),
      proteinG: (r['protein_g'] as num).toDouble(),
      carbsG: (r['carbs_g'] as num).toDouble(),
      fatG: (r['fat_g'] as num).toDouble(),
      fiberG: (r['fiber_g'] as num).toDouble(),
      sugarG: (r['sugar_g'] as num).toDouble(),
      sodiumMg: (r['sodium_mg'] as num).toDouble(),
      source: r['source'] as String,
      updatedAt: DateTime.parse(r['updated_at'] as String),
    );
  }

  Future<void> savePackagedProduct(PackagedProductRecord p) async {
    await _db.insert(
      'packaged_products',
      {
        'barcode': p.barcode.trim(),
        'product_name': p.productName.trim(),
        'brand': p.brand?.trim(),
        'serving_size_g': p.servingSizeG,
        'calories_per_serving': p.caloriesPerServing,
        'protein_g': p.proteinG,
        'carbs_g': p.carbsG,
        'fat_g': p.fatG,
        'fiber_g': p.fiberG,
        'sugar_g': p.sugarG,
        'sodium_mg': p.sodiumMg,
        'source': p.source,
        'sync_status': 'pending',
        'updated_at': p.updatedAt.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // 7. Export JSON Backup
  // ---------------------------------------------------------------------------
  Future<String> exportAllAsJson() async {
    final data = <String, dynamic>{
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'app': 'AudricTracker',
      'profiles': await _db.query('profiles'),
      'weight_logs': await _db.query('weight_logs'),
      'meals': await _db.query('meals'),
      'meal_items': await _db.query('meal_items'),
      'meal_item_micronutrients': await _db.query('meal_item_micronutrients'),
      'favorite_meals': await _db.query('favorite_meals'),
      'favorite_meal_items': await _db.query('favorite_meal_items'),
      'packaged_products': await _db.query('packaged_products'),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }
}
