import 'dart:convert';

import 'package:audric_tracker/core/database/app_database.dart';
import 'package:audric_tracker/core/database/nutrition_repository.dart';
import 'package:audric_tracker/core/nutrition/nutrition_models.dart';
import 'package:audric_tracker/features/sync/supabase_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  test('Pulling meal delta preserves child items and local_image_path', () async {
    final appDb = await AppDatabase.openInMemory(databaseFactoryFfi);
    final repo = NutritionRepository(appDb);
    final day = DateTime(2026, 12, 4, 12, 0);

    final mealId = await repo.saveMealWithItems(
      eatenAt: day,
      mealSlot: MealSlot.makanSiang,
      title: 'Soto Ayam',
      source: LogSource.photoAi,
      localImagePath: '/storage/local_soto.jpg',
      items: [
        MealItemRecord(
          id: 'item-soto',
          mealId: '',
          eatenDate: '2026-12-04',
          foodName: 'Soto Ayam',
          portionLabel: '1 mangkuk',
          grams: 300,
          calories: 320,
          proteinG: 24,
          carbsG: 28,
          fatG: 11,
          fiberG: 2,
          sugarG: 2,
          sodiumMg: 780,
          micros: const Micronutrients(potassiumMg: 410, ironMg: 1.8),
          updatedAt: DateTime.utc(2026, 12, 4, 5, 0),
        ),
      ],
    );

    // Mark local rows synced so pull runs cleanly without pending push
    await appDb.db.update('meals', {'sync_status': 'synced'});
    await appDb.db.update('meal_items', {'sync_status': 'synced'});
    await appDb.db.update('meal_item_micronutrients', {'sync_status': 'synced'});

    const remoteUpdated = '2026-12-04T06:15:30.000Z';
    final mockClient = MockClient((req) async {
      if (req.method == 'GET' && req.url.path.endsWith('/rest/v1/meals')) {
        return http.Response(
          jsonEncode([
            {
              'id': mealId,
              'user_id': 'user-123',
              'eaten_date': '2026-12-04',
              'eaten_at': '2026-12-04T05:00:00.000Z',
              'meal_slot': 'makan_siang',
              'title': 'Soto Ayam Spesial',
              'source': 'photo_ai',
              'ai_confidence': 'high',
              'ai_notes': null,
              'total_calories': 320,
              'total_protein_g': 24,
              'total_carbs_g': 28,
              'total_fat_g': 11,
              'total_fiber_g': 2,
              'total_sugar_g': 2,
              'total_sodium_mg': 780,
              'updated_at': remoteUpdated,
              'deleted_at': null,
            },
          ]),
          200,
          headers: {'date': 'Fri, 04 Dec 2026 06:20:00 GMT'},
        );
      }
      return http.Response('[]', 200);
    });

    final sync = SupabaseSyncService(appDb, client: mockClient);
    final report = await sync.syncAll(
      supabaseUrl: 'https://demo.supabase.co',
      anonKey: 'anon',
      session: const SyncAuthSession(accessToken: 'jwt', userId: 'user-123'),
    );

    expect(report.pulledRows, 1);
    expect(report.syncedAt, DateTime.utc(2026, 12, 4, 6, 15, 30));

    final meals = await repo.getMealsByDate(day);
    expect(meals.length, 1);
    expect(meals.single.title, 'Soto Ayam Spesial');
    expect(meals.single.localImagePath, '/storage/local_soto.jpg');
    expect(meals.single.items.length, 1);
    expect(meals.single.items.single.micros.potassiumMg, closeTo(410, 0.1));

    await appDb.close();
  });

  test('Sync pulls profile, remaps weight_logs on same date, and refreshes session', () async {
    final appDb = await AppDatabase.openInMemory(databaseFactoryFfi);
    final repo = NutritionRepository(appDb);

    // Local weight logged with fresh UUID for 2026-12-04
    await repo.logWeight(weightKg: 68.4, date: DateTime(2026, 12, 4));

    final postedWeights = <Map<String, dynamic>>[];
    final mockClient = MockClient((req) async {
      if (req.url.path.endsWith('/auth/v1/token') &&
          req.url.queryParameters['grant_type'] == 'refresh_token') {
        return http.Response(
          jsonEncode({
            'access_token': 'new-jwt',
            'refresh_token': 'new-rt',
            'user': {'id': 'user-abc', 'email': 'audric@demo.com'},
          }),
          200,
        );
      }
      if (req.method == 'GET' &&
          req.url.path.endsWith('/rest/v1/weight_logs') &&
          req.url.queryParameters.containsKey('select')) {
        return http.Response(
          jsonEncode([
            {'id': 'remote-weight-uuid', 'logged_date': '2026-12-04'},
          ]),
          200,
        );
      }
      if (req.method == 'POST' && req.url.path.endsWith('/rest/v1/weight_logs')) {
        final decoded = jsonDecode(req.body) as List<dynamic>;
        postedWeights.addAll(decoded.cast<Map<String, dynamic>>());
        return http.Response('', 201);
      }
      if (req.method == 'GET' && req.url.path.endsWith('/rest/v1/profiles')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'user-abc',
              'display_name': 'Audric Cloud',
              'gender': 'male',
              'birth_date': '2002-05-10',
              'height_cm': 173.0,
              'current_weight_kg': 68.4,
              'body_fat_pct': 18.0,
              'activity_level': 'moderate',
              'exercise_days_per_week': 3,
              'bmr_formula': 'mifflin_st_jeor',
              'goal_type': 'maintain',
              'daily_calorie_target': 2400,
              'protein_target_g': 110.0,
              'carbs_target_g': 300.0,
              'fat_target_g': 72.0,
              'fiber_target_g': 32.0,
              'sugar_limit_g': 50.0,
              'sodium_limit_mg': 2000.0,
              'updated_at': '2026-12-04T07:00:00.000Z',
            },
          ]),
          200,
        );
      }
      return http.Response('[]', 200);
    });

    final sync = SupabaseSyncService(appDb, client: mockClient);
    final refreshed = await sync.refreshSession(
      supabaseUrl: 'https://demo.supabase.co',
      anonKey: 'anon',
      refreshToken: 'old-rt',
    );
    expect(refreshed.accessToken, 'new-jwt');
    expect(refreshed.refreshToken, 'new-rt');
    expect(refreshed.email, 'audric@demo.com');

    final report = await sync.syncAll(
      supabaseUrl: 'https://demo.supabase.co',
      anonKey: 'anon',
      session: refreshed,
    );

    expect(report.pushedRows, 1);
    expect(report.pulledRows, 1);
    expect(postedWeights.single['id'], 'remote-weight-uuid');

    final profile = await repo.getProfile();
    expect(profile?.id, 'user-abc');
    expect(profile?.displayName, 'Audric Cloud');

    final weights = await repo.getWeightLogs();
    expect(weights.single.id, 'remote-weight-uuid');

    await appDb.close();
  });

  test('refreshSession throws SyncAuthExpiredException on 400/401 and generic Exception on 503', () async {
    final appDb = await AppDatabase.openInMemory(databaseFactoryFfi);
    int nextStatus = 400;
    final mockClient = MockClient(
      (_) async => http.Response('{"error":"invalid"}', nextStatus),
    );
    final sync = SupabaseSyncService(appDb, client: mockClient);

    await expectLater(
      () => sync.refreshSession(
        supabaseUrl: 'https://demo.supabase.co',
        anonKey: 'anon',
        refreshToken: 'bad-rt',
      ),
      throwsA(isA<SyncAuthExpiredException>()),
    );

    nextStatus = 401;
    await expectLater(
      () => sync.refreshSession(
        supabaseUrl: 'https://demo.supabase.co',
        anonKey: 'anon',
        refreshToken: 'expired-rt',
      ),
      throwsA(isA<SyncAuthExpiredException>()),
    );

    nextStatus = 503;
    await expectLater(
      () => sync.refreshSession(
        supabaseUrl: 'https://demo.supabase.co',
        anonKey: 'anon',
        refreshToken: 'valid-rt',
      ),
      throwsA(
        allOf(isA<Exception>(), isNot(isA<SyncAuthExpiredException>())),
      ),
    );

    await appDb.close();
  });
}
