import 'dart:convert';

import 'package:audric_tracker/core/database/app_database.dart';
import 'package:audric_tracker/core/database/nutrition_repository.dart';
import 'package:audric_tracker/core/nutrition/nutrition_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  test('8-table SQLite repository supports meals, micros, undo, favorites, top foods & export', () async {
    final appDb = await AppDatabase.openInMemory(databaseFactoryFfi);
    final repo = NutritionRepository(appDb);

    // 1. Profile + Weight
    await repo.saveProfile(
      UserProfile(
        id: 'u-1',
        displayName: 'Audric',
        gender: Gender.male,
        birthDate: DateTime(2002, 5, 10),
        heightCm: 173,
        currentWeightKg: 68,
        activityLevel: ActivityLevel.moderate,
        exerciseDaysPerWeek: 3,
        bmrFormula: BmrFormula.mifflinStJeor,
        goalType: GoalType.maintain,
        dailyCalorieTarget: 2400,
        proteinTargetG: 110,
        carbsTargetG: 300,
        fatTargetG: 72,
        fiberTargetG: 32,
        sugarLimitG: 50,
        sodiumLimitMg: 2000,
        updatedAt: DateTime.utc(2026, 12, 4),
      ),
    );
    await repo.logWeight(weightKg: 68.0);
    final profile = await repo.getProfile();
    expect(profile?.displayName, 'Audric');
    expect((await repo.getWeightLogs()).length, 1);

    // 2. Save meal + items + split micronutrients
    final day = DateTime(2026, 12, 4, 12, 30);
    final mealId = await repo.saveMealWithItems(
      eatenAt: day,
      mealSlot: MealSlot.makanSiang,
      title: 'Nasi Padang Rendang',
      source: LogSource.photoAi,
      aiConfidence: AiConfidence.high,
      aiNotes: 'Asumsi: nasi 180g',
      items: [
        MealItemRecord(
          id: 'i-1',
          mealId: '',
          eatenDate: '2026-12-04',
          foodName: 'Nasi Putih',
          portionLabel: '1 piring',
          grams: 180,
          calories: 234,
          proteinG: 4.3,
          carbsG: 51,
          fatG: 0.4,
          fiberG: 0.7,
          sugarG: 0.2,
          sodiumMg: 5,
          micros: const Micronutrients(potassiumMg: 63, ironMg: 0.6),
          updatedAt: DateTime.utc(2026, 12, 4),
        ),
        MealItemRecord(
          id: 'i-2',
          mealId: '',
          eatenDate: '2026-12-04',
          foodName: 'Rendang Sapi',
          portionLabel: '1 potong',
          grams: 80,
          calories: 195,
          proteinG: 18.0,
          carbsG: 4.5,
          fatG: 11.5,
          fiberG: 1.2,
          sugarG: 1.5,
          sodiumMg: 380,
          micros: const Micronutrients(
            vitaminB12Mcg: 1.8,
            ironMg: 2.1,
            potassiumMg: 240,
          ),
          updatedAt: DateTime.utc(2026, 12, 4),
        ),
      ],
    );

    final summary = await repo.getDailySummary(day);
    expect(summary.mealsCount, 1);
    expect(summary.calories, closeTo(429, 0.1));
    expect(summary.micros.ironMg, closeTo(2.7, 0.01));
    expect(summary.micros.potassiumMg, closeTo(303, 0.1));

    // 3. Soft delete & Undo restore
    await repo.softDeleteMeal(mealId);
    expect((await repo.getMealsByDate(day)).isEmpty, isTrue);
    await repo.restoreMeal(mealId);
    expect((await repo.getMealsByDate(day)).length, 1);

    // 4. Favorite offline repeat & Top Foods
    final meals = await repo.getMealsByDate(day);
    await repo.saveFavorite(
      title: 'Nasi Padang Rendang',
      defaultSlot: MealSlot.makanSiang,
      items: meals.single.items,
    );
    final favs = await repo.getFavorites();
    expect(favs.length, 1);
    await repo.logFromFavorite(favs.single, eatenAt: day.add(const Duration(hours: 6)));

    final topFoods = await repo.getTopFoods();
    expect(topFoods.first.foodName, 'Nasi Putih');
    expect(topFoods.first.timesEaten, 2);

    // 5. Packaged product cache & Export JSON
    await repo.savePackagedProduct(
      PackagedProductRecord(
        barcode: '8996001600269',
        productName: 'Ultra Milk Full Cream',
        brand: 'Ultra',
        servingSizeG: 250,
        caloriesPerServing: 150,
        proteinG: 8,
        carbsG: 12,
        fatG: 8,
        fiberG: 0,
        sugarG: 11,
        sodiumMg: 95,
        source: 'open_food_facts',
        updatedAt: DateTime.utc(2026, 12, 4),
      ),
    );
    final cached = await repo.getPackagedProduct('8996001600269');
    expect(cached?.productName, 'Ultra Milk Full Cream');

    final exported = jsonDecode(await repo.exportAllAsJson()) as Map<String, dynamic>;
    expect(exported['app'], 'AudricTracker');
    expect((exported['meals'] as List).length, 2);

    await appDb.close();
  });

  test('Editing meal soft-deletes removed item without cascading surviving items', () async {
    final appDb = await AppDatabase.openInMemory(databaseFactoryFfi);
    final repo = NutritionRepository(appDb);
    final day = DateTime(2026, 12, 4, 12, 30);

    final mealId = await repo.saveMealWithItems(
      eatenAt: day,
      mealSlot: MealSlot.makanSiang,
      title: 'Paket Makan Siang',
      source: LogSource.photoAi,
      localImagePath: '/local/meal.jpg',
      items: [
        MealItemRecord(
          id: 'item-keep',
          mealId: '',
          eatenDate: '2026-12-04',
          foodName: 'Nasi Putih',
          portionLabel: '1 piring',
          grams: 150,
          calories: 195,
          proteinG: 3.6,
          carbsG: 42.5,
          fatG: 0.3,
          fiberG: 0.6,
          sugarG: 0.1,
          sodiumMg: 4,
          micros: const Micronutrients(potassiumMg: 55, ironMg: 0.5),
          updatedAt: DateTime.utc(2026, 12, 4),
        ),
        MealItemRecord(
          id: 'item-remove',
          mealId: '',
          eatenDate: '2026-12-04',
          foodName: 'Kerupuk',
          portionLabel: '1 pcs',
          grams: 15,
          calories: 75,
          proteinG: 1.0,
          carbsG: 9.5,
          fatG: 3.8,
          fiberG: 0.2,
          sugarG: 0.2,
          sodiumMg: 120,
          micros: const Micronutrients(calciumMg: 12),
          updatedAt: DateTime.utc(2026, 12, 4),
        ),
      ],
    );

    final beforeMeals = await repo.getMealsByDate(day);
    expect(beforeMeals.single.items.length, 2);

    // Edit meal: keep item-keep (scaled), remove item-remove
    await repo.saveMealWithItems(
      existingMealId: mealId,
      eatenAt: day,
      mealSlot: MealSlot.makanSiang,
      title: 'Paket Makan Siang Revisi',
      source: LogSource.photoAi,
      localImagePath: '/local/meal.jpg',
      items: [beforeMeals.single.items.first.withGrams(180)],
    );

    final afterMeals = await repo.getMealsByDate(day);
    expect(afterMeals.single.title, 'Paket Makan Siang Revisi');
    expect(afterMeals.single.items.length, 1);
    expect(afterMeals.single.items.single.id, 'item-keep');
    expect(afterMeals.single.items.single.micros.potassiumMg, closeTo(66, 0.2));

    // Verify removed item is soft-deleted (not hard-deleted) with pending sync
    final removedRows = await appDb.db.query(
      'meal_items',
      where: 'id = ?',
      whereArgs: ['item-remove'],
    );
    expect(removedRows.length, 1);
    expect(removedRows.single['deleted_at'], isNotNull);
    expect(removedRows.single['sync_status'], 'pending');

    await appDb.close();
  });
}
