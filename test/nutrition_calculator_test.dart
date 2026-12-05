import 'package:audric_tracker/core/nutrition/nutrition_calculator.dart';
import 'package:audric_tracker/core/nutrition/nutrition_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NutritionCalculator BMR & TDEE', () {
    test('Mifflin-St Jeor matches clinical reference for male and female', () {
      final maleBmr = NutritionCalculator.calculateBmr(
        gender: Gender.male,
        ageYears: 25,
        heightCm: 175,
        weightKg: 70,
        formula: BmrFormula.mifflinStJeor,
      );
      // 10*70 + 6.25*175 - 5*25 + 5 = 700 + 1093.75 - 125 + 5 = 1673.75
      expect(maleBmr, closeTo(1673.75, 0.01));

      final femaleBmr = NutritionCalculator.calculateBmr(
        gender: Gender.female,
        ageYears: 25,
        heightCm: 160,
        weightKg: 55,
        formula: BmrFormula.mifflinStJeor,
      );
      // 10*55 + 6.25*160 - 5*25 - 161 = 550 + 1000 - 125 - 161 = 1264
      expect(femaleBmr, closeTo(1264.0, 0.01));
    });

    test('WHO Schofield computes age-bracketed BMR accurately', () {
      final bmr = NutritionCalculator.calculateBmr(
        gender: Gender.male,
        ageYears: 24,
        heightCm: 172,
        weightKg: 68,
        formula: BmrFormula.whoSchofield,
      );
      // 15.057 * 68 + 692.2 = 1716.076
      expect(bmr, closeTo(1716.08, 0.05));
    });

    test('Katch-McArdle uses lean body mass when body fat % is supplied', () {
      final bmr = NutritionCalculator.calculateBmr(
        gender: Gender.male,
        ageYears: 24,
        heightCm: 175,
        weightKg: 70,
        formula: BmrFormula.katchMcArdle,
        bodyFatPct: 20,
      );
      // LBM = 56kg -> 370 + 21.6 * 56 = 1579.6
      expect(bmr, closeTo(1579.6, 0.05));
    });

    test('BMI WHO Asia-Pacific applies Asian cutoffs (23.0 and 25.0)', () {
      expect(
        NutritionCalculator.calculateBmiAsiaPacific(heightCm: 170, weightKg: 50).$2,
        'Kurus',
      );
      expect(
        NutritionCalculator.calculateBmiAsiaPacific(heightCm: 170, weightKg: 62).$2,
        'Normal',
      );
      expect(
        NutritionCalculator.calculateBmiAsiaPacific(heightCm: 170, weightKg: 69).$2,
        'Berisiko (Overweight)',
      );
      expect(
        NutritionCalculator.calculateBmiAsiaPacific(heightCm: 170, weightKg: 75).$2,
        'Obesitas',
      );
    });

    test('Safety floor prevents unsafe calorie targets during cutting', () {
      final t = NutritionCalculator.calculateTargets(
        gender: Gender.female,
        ageYears: 30,
        heightCm: 150,
        weightKg: 45,
        activityLevel: ActivityLevel.sedentary,
        exerciseDaysPerWeek: 0,
        formula: BmrFormula.mifflinStJeor,
        goalType: GoalType.cutStandard,
      );
      expect(t.safetyFloorApplied, isTrue);
      expect(t.dailyCalories, 1200);
      expect(t.sugarLimitG, lessThanOrEqualTo(50));
      expect(t.sodiumLimitMg, 2000);
    });

    test('effectivePal uses NEAT + exercise bonus without double counting', () {
      expect(
        NutritionCalculator.effectivePal(ActivityLevel.sedentary, 0),
        closeTo(1.20, 0.001),
      );
      expect(
        NutritionCalculator.effectivePal(ActivityLevel.sedentary, 3),
        closeTo(1.35, 0.001),
      );
      expect(
        NutritionCalculator.effectivePal(ActivityLevel.veryActive, 7),
        closeTo(1.95, 0.001),
      );
    });
  });

  group('Local Portion Recalculation (Zero AI Cost)', () {
    test('Scaling portion multiplier scales macros and all 7 micronutrients', () {
      final base = MealItemRecord(
        id: '1',
        mealId: 'm1',
        eatenDate: '2026-12-04',
        foodName: 'Nasi Putih',
        portionLabel: '1 piring',
        grams: 180,
        calories: 240,
        proteinG: 4.4,
        carbsG: 52,
        fatG: 0.4,
        fiberG: 0.8,
        sugarG: 0.2,
        sodiumMg: 4,
        micros: const Micronutrients(
          vitaminAMcg: 10,
          vitaminCMg: 20,
          vitaminDMcg: 2,
          vitaminB12Mcg: 1,
          calciumMg: 40,
          ironMg: 1.5,
          potassiumMg: 120,
        ),
        updatedAt: DateTime.utc(2026, 12, 4),
      );

      final half = base.withMultiplier(0.5);
      expect(half.grams, closeTo(90, 0.1));
      expect(half.calories, closeTo(120, 0.1));
      expect(half.micros.potassiumMg, closeTo(60, 0.1));

      final large = half.withMultiplier(1.5);
      expect(large.grams, closeTo(270, 0.1));
      expect(large.calories, closeTo(360, 0.1));
      expect(large.micros.vitaminCMg, closeTo(30, 0.1));

      final customGrams = base.withGrams(90);
      expect(customGrams.calories, closeTo(120, 0.1));
      expect(customGrams.portionLabel, '90g');

      final fixedGramBase = MealItemRecord(
        id: '2',
        mealId: 'm1',
        eatenDate: '2026-12-04',
        foodName: 'Nasi Putih',
        portionLabel: '1 centong',
        grams: 120,
        calories: 156,
        proteinG: 2.8,
        carbsG: 34,
        fatG: 0.3,
        fiberG: 0.5,
        sugarG: 0.1,
        sodiumMg: 3,
        updatedAt: DateTime.utc(2026, 12, 4),
      );
      final scaledAfterGram = fixedGramBase.withGrams(120).withMultiplier(1.5);
      expect(scaledAfterGram.grams, closeTo(180, 0.1));
      expect(scaledAfterGram.portionLabel, '180g');
    });
  });
}
