import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database/app_database.dart';
import 'database/nutrition_repository.dart';
import 'network/food_ai_service.dart';
import 'network/open_food_facts_service.dart';
import 'nutrition/nutrition_models.dart';
import 'utils/date_formatters.dart';

final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('Initialized in main()'),
);

final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Initialized in main()'),
);

final nutritionRepositoryProvider = Provider<NutritionRepository>(
  (ref) => NutritionRepository(ref.watch(appDatabaseProvider)),
);

final foodAiServiceProvider = Provider<FoodAiService>((_) => FoodAiService());

final openFoodFactsProvider = Provider<OpenFoodFactsService>(
  (_) => OpenFoodFactsService(),
);

/// Incremented whenever meals, profile, weights, or favorites mutate.
class DataVersionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final dataVersionProvider = NotifierProvider<DataVersionNotifier, int>(
  DataVersionNotifier.new,
);

class SelectedDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void setDate(DateTime date) => state = DateTime(date.year, date.month, date.day);
}

final selectedDateProvider = NotifierProvider<SelectedDateNotifier, DateTime>(
  SelectedDateNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'audric_theme_mode';

  @override
  ThemeMode build() {
    final prefs = ref.watch(sharedPrefsProvider);
    return switch (prefs.getString(_key)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPrefsProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class CloudConfig {
  const CloudConfig({
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.aiSecret = '',
    this.lastSyncedAt,
    this.syncRefreshToken = '',
    this.syncEmail = '',
  });

  final String supabaseUrl;
  final String supabaseAnonKey;
  final String aiSecret;
  final String? lastSyncedAt;
  final String syncRefreshToken;
  final String syncEmail;

  bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  bool get hasSyncSession => syncRefreshToken.trim().isNotEmpty;
}

class CloudConfigNotifier extends Notifier<CloudConfig> {
  static const _urlKey = 'audric_supabase_url';
  static const _anonKey = 'audric_supabase_anon';
  static const _secretKey = 'audric_ai_secret';
  static const _syncKey = 'audric_last_synced_at';
  static const _refreshTokenKey = 'audric_sync_refresh_token';
  static const _syncEmailKey = 'audric_sync_email';

  @override
  CloudConfig build() {
    final prefs = ref.watch(sharedPrefsProvider);
    return CloudConfig(
      supabaseUrl: prefs.getString(_urlKey) ?? '',
      supabaseAnonKey: prefs.getString(_anonKey) ?? '',
      aiSecret: prefs.getString(_secretKey) ?? '',
      lastSyncedAt: prefs.getString(_syncKey),
      syncRefreshToken: prefs.getString(_refreshTokenKey) ?? '',
      syncEmail: prefs.getString(_syncEmailKey) ?? '',
    );
  }

  Future<void> save({
    required String url,
    required String anonKey,
    String? aiSecret,
  }) async {
    final prefs = ref.read(sharedPrefsProvider);
    final cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanKey = anonKey.trim();
    final cleanSecret = (aiSecret ?? state.aiSecret).trim();
    await prefs.setString(_urlKey, cleanUrl);
    await prefs.setString(_anonKey, cleanKey);
    await prefs.setString(_secretKey, cleanSecret);
    state = CloudConfig(
      supabaseUrl: cleanUrl,
      supabaseAnonKey: cleanKey,
      aiSecret: cleanSecret,
      lastSyncedAt: state.lastSyncedAt,
      syncRefreshToken: state.syncRefreshToken,
      syncEmail: state.syncEmail,
    );
  }

  Future<void> saveSyncSession({
    required String refreshToken,
    required String email,
  }) async {
    final prefs = ref.read(sharedPrefsProvider);
    final cleanToken = refreshToken.trim();
    final cleanEmail = email.trim();
    await prefs.setString(_refreshTokenKey, cleanToken);
    await prefs.setString(_syncEmailKey, cleanEmail);
    state = CloudConfig(
      supabaseUrl: state.supabaseUrl,
      supabaseAnonKey: state.supabaseAnonKey,
      aiSecret: state.aiSecret,
      lastSyncedAt: state.lastSyncedAt,
      syncRefreshToken: cleanToken,
      syncEmail: cleanEmail,
    );
  }

  Future<void> clearSyncSession() async {
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_syncEmailKey);
    state = CloudConfig(
      supabaseUrl: state.supabaseUrl,
      supabaseAnonKey: state.supabaseAnonKey,
      aiSecret: state.aiSecret,
      lastSyncedAt: state.lastSyncedAt,
    );
  }

  Future<void> markSynced(DateTime at) async {
    final iso = at.toUtc().toIso8601String();
    await ref.read(sharedPrefsProvider).setString(_syncKey, iso);
    state = CloudConfig(
      supabaseUrl: state.supabaseUrl,
      supabaseAnonKey: state.supabaseAnonKey,
      aiSecret: state.aiSecret,
      lastSyncedAt: iso,
      syncRefreshToken: state.syncRefreshToken,
      syncEmail: state.syncEmail,
    );
  }
}

final cloudConfigProvider = NotifierProvider<CloudConfigNotifier, CloudConfig>(
  CloudConfigNotifier.new,
);

final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(nutritionRepositoryProvider).getProfile();
});

final dailyMealsProvider = FutureProvider<List<MealRecord>>((ref) async {
  ref.watch(dataVersionProvider);
  final date = ref.watch(selectedDateProvider);
  return ref.watch(nutritionRepositoryProvider).getMealsByDate(date);
});

final dailySummaryProvider = FutureProvider<DailyNutritionSummary>((ref) async {
  final date = ref.watch(selectedDateProvider);
  final meals = await ref.watch(dailyMealsProvider.future);
  double cal = 0, pro = 0, carb = 0, fat = 0, fib = 0, sug = 0, na = 0;
  var micros = Micronutrients.zero;
  for (final m in meals) {
    cal += m.totalCalories;
    pro += m.totalProteinG;
    carb += m.totalCarbsG;
    fat += m.totalFatG;
    fib += m.totalFiberG;
    sug += m.totalSugarG;
    na += m.totalSodiumMg;
    micros = micros + m.totalMicros;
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
    sodiumMg: na,
    micros: micros,
  );
});

final favoritesProvider = FutureProvider<List<FavoriteMealRecord>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(nutritionRepositoryProvider).getFavorites();
});
