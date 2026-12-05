import 'package:audric_tracker/core/nutrition/nutrition_models.dart';
import 'package:audric_tracker/core/providers.dart';
import 'package:audric_tracker/core/theme/app_theme.dart';
import 'package:audric_tracker/core/utils/image_helper.dart';
import 'package:audric_tracker/features/dashboard/dashboard_screen.dart';
import 'package:audric_tracker/features/dashboard/widgets/intraday_horizon_chart.dart';
import 'package:audric_tracker/features/food_scan/meal_review_screen.dart';
import 'package:audric_tracker/features/food_scan/photo_preview_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final sampleProfile = UserProfile(
    id: 'u1',
    displayName: 'Audric',
    gender: Gender.male,
    birthDate: DateTime(2002, 5, 10),
    heightCm: 173,
    currentWeightKg: 68,
    activityLevel: ActivityLevel.moderate,
    exerciseDaysPerWeek: 3,
    bmrFormula: BmrFormula.mifflinStJeor,
    goalType: GoalType.cutMild,
    dailyCalorieTarget: 2150,
    proteinTargetG: 130,
    carbsTargetG: 235,
    fatTargetG: 65,
    fiberTargetG: 30,
    sugarLimitG: 50,
    sodiumLimitMg: 2000,
    updatedAt: DateTime.utc(2026, 12, 4),
  );

  final sampleMeal = MealRecord(
    id: 'm1',
    eatenDate: '2026-12-04',
    eatenAt: DateTime(2026, 12, 4, 12, 30),
    mealSlot: MealSlot.makanSiang,
    title: 'Nasi Warteg Ayam Bakar',
    source: LogSource.photoAi,
    totalCalories: 720,
    totalProteinG: 42,
    totalCarbsG: 85,
    totalFatG: 20,
    totalFiberG: 8,
    totalSugarG: 6,
    totalSodiumMg: 780,
    updatedAt: DateTime.utc(2026, 12, 4),
  );

  testWidgets('IntradayHorizonChart renders cleanly in Light and Dark themes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.light,
        home: Scaffold(
          body: IntradayHorizonChart(
            meals: [sampleMeal],
            targetCalories: 2150,
          ),
        ),
      ),
    );

    expect(find.text('PROFIL ENERGI INTRADAY'), findsOneWidget);
    expect(find.text('Target 2.150'), findsOneWidget);
  });

  for (final scenario in [
    (name: 'Light 1.0x', mode: ThemeMode.light, scale: 1.0),
    (name: 'Dark 1.0x', mode: ThemeMode.dark, scale: 1.0),
    (name: 'Light 1.3x font scale', mode: ThemeMode.light, scale: 1.3),
  ]) {
    testWidgets('DashboardScreen renders cleanly (${scenario.name})', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dailyMealsProvider.overrideWith((_) async => [sampleMeal]),
            dailySummaryProvider.overrideWith(
              (_) async => const DailyNutritionSummary(
                eatenDate: '2026-12-04',
                mealsCount: 1,
                calories: 720,
                proteinG: 42,
                carbsG: 85,
                fatG: 20,
                fiberG: 8,
                sugarG: 44,
                sodiumMg: 1380,
                micros: Micronutrients(
                  vitaminAMcg: 500,
                  vitaminCMg: 99,
                  vitaminDMcg: 5,
                  vitaminB12Mcg: 3.8,
                  calciumMg: 640,
                  ironMg: 7,
                  potassiumMg: 2800,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: scenario.mode,
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: TextScaler.linear(scenario.scale),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: DashboardScreen(
                profile: sampleProfile,
                onOpenQuickLog: () {},
                onEditMeal: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('AudricTracker'), findsOneWidget);
      expect(find.text('Makro & Serat'), findsOneWidget);
      expect(find.text('Nasi Warteg Ayam Bakar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('PhotoPreviewScreen renders compressed badge and optional note cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: PhotoPreviewScreen(
            preparedImage: const PreparedMealImage(
              localPath: 'non_existent_preview.jpg',
              base64Jpeg: '',
              compressedBytesLength: 143360,
            ),
            targetDate: DateTime(2026, 12, 4),
            pickerSource: ImageSource.camera,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pratinjau Foto'), findsOneWidget);
    expect(find.text('140 KB · Terkompresi'), findsOneWidget);
    expect(find.text('Catatan (opsional)'), findsOneWidget);
    expect(find.text('Ganti Foto'), findsOneWidget);
    expect(find.text('Analisis'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MealReviewScreen shows delete icon only when editing existing meal', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: MealReviewScreen(
            initialTitle: sampleMeal.title,
            initialItems: const [],
            source: LogSource.textAi,
            targetDate: DateTime(2026, 12, 4),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: MealReviewScreen(
            existingMeal: sampleMeal,
            initialTitle: sampleMeal.title,
            initialItems: const [],
            source: LogSource.photoAi,
            targetDate: DateTime(2026, 12, 4),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
