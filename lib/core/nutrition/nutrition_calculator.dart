import 'dart:math' as math;

import 'nutrition_models.dart';

class NutritionCalculator {
  const NutritionCalculator._();

  /// Computes BMR using Mifflin-St Jeor (default), WHO/FAO/UNU Schofield, or Katch-McArdle.
  static double calculateBmr({
    required Gender gender,
    required int ageYears,
    required double heightCm,
    required double weightKg,
    required BmrFormula formula,
    double? bodyFatPct,
  }) {
    if (formula == BmrFormula.katchMcArdle &&
        bodyFatPct != null &&
        bodyFatPct >= 3 &&
        bodyFatPct <= 70) {
      final leanBodyMass = weightKg * (1.0 - (bodyFatPct / 100.0));
      return 370.0 + (21.6 * leanBodyMass);
    }

    if (formula == BmrFormula.whoSchofield) {
      if (gender == Gender.male) {
        if (ageYears < 18) return (17.686 * weightKg) + 658.2;
        if (ageYears < 30) return (15.057 * weightKg) + 692.2;
        if (ageYears <= 60) return (11.472 * weightKg) + 873.1;
        return (11.711 * weightKg) + 587.7;
      } else {
        if (ageYears < 18) return (13.384 * weightKg) + 692.6;
        if (ageYears < 30) return (14.818 * weightKg) + 486.6;
        if (ageYears <= 60) return (8.126 * weightKg) + 845.6;
        return (9.082 * weightKg) + 658.5;
      }
    }

    // Mifflin-St Jeor (1990)
    final base = (10.0 * weightKg) + (6.25 * heightCm) - (5.0 * ageYears);
    return gender == Gender.male ? base + 5.0 : base - 161.0;
  }

  /// Adds structured weekly exercise bonus on top of baseline NEAT activity PAL.
  static double effectivePal(ActivityLevel activityLevel, int exerciseDaysPerWeek) {
    final days = exerciseDaysPerWeek.clamp(0, 7);
    final exerciseBonus = switch (days) {
      0 => 0.0,
      1 || 2 => 0.075,
      3 || 4 => 0.15,
      5 || 6 => 0.225,
      _ => 0.30,
    };
    return (activityLevel.pal + exerciseBonus).clamp(1.20, 1.95);
  }

  /// BMI with WHO Asia-Pacific classification (more accurate for Indonesian adults).
  static (double bmi, String category) calculateBmiAsiaPacific({
    required double heightCm,
    required double weightKg,
  }) {
    final meters = heightCm / 100.0;
    if (meters <= 0) return (0, 'Tidak Valid');
    final bmi = weightKg / (meters * meters);
    final category = bmi < 18.5
        ? 'Kurus'
        : bmi < 23.0
        ? 'Normal'
        : bmi < 25.0
        ? 'Berisiko (Overweight)'
        : 'Obesitas';
    return (double.parse(bmi.toStringAsFixed(1)), category);
  }

  /// Daily AKG Kemenkes RI + WHO micronutrient targets for adults.
  static Micronutrients defaultMicroTargets(Gender gender) {
    if (gender == Gender.male) {
      return const Micronutrients(
        vitaminAMcg: 650,
        vitaminCMg: 90,
        vitaminDMcg: 15,
        vitaminB12Mcg: 4.0,
        calciumMg: 1000,
        ironMg: 9,
        potassiumMg: 4700,
      );
    }
    return const Micronutrients(
      vitaminAMcg: 600,
      vitaminCMg: 75,
      vitaminDMcg: 15,
      vitaminB12Mcg: 4.0,
      calciumMg: 1000,
      ironMg: 18,
      potassiumMg: 4700,
    );
  }

  /// Full target computation with clinical safety floor (1200 F / 1500 M).
  static NutritionTargets calculateTargets({
    required Gender gender,
    required int ageYears,
    required double heightCm,
    required double weightKg,
    required ActivityLevel activityLevel,
    required int exerciseDaysPerWeek,
    required BmrFormula formula,
    required GoalType goalType,
    double? bodyFatPct,
  }) {
    final bmr = calculateBmr(
      gender: gender,
      ageYears: ageYears,
      heightCm: heightCm,
      weightKg: weightKg,
      formula: formula,
      bodyFatPct: bodyFatPct,
    );

    final pal = effectivePal(activityLevel, exerciseDaysPerWeek);
    final tdee = bmr * pal;
    final rawTarget = (tdee + goalType.calorieDelta).round();
    final safetyFloor = gender == Gender.male ? 1500 : 1200;
    final safetyFloorApplied = rawTarget < safetyFloor;
    final dailyCalories = math.max(rawTarget, safetyFloor);

    // Protein based on bodyweight & goal, bounded to 15-35% of daily calories
    final rawProtein = weightKg * goalType.proteinPerKg;
    final maxProtein = (dailyCalories * 0.35) / 4.0;
    final minProtein = (dailyCalories * 0.15) / 4.0;
    final proteinG = rawProtein.clamp(minProtein, maxProtein).roundToDouble();

    // Fat at 27% of daily calories (within WHO 20-30% range)
    final fatG = ((dailyCalories * 0.27) / 9.0).roundToDouble();

    // Carbs take remaining calories
    final remainingKcal = math.max(0.0, dailyCalories - (proteinG * 4.0) - (fatG * 9.0));
    final carbsG = (remainingKcal / 4.0).roundToDouble();

    // Fiber per AKG Kemenkes RI (14g per 1000 kcal, clamped 25-38g)
    final fiberG = ((dailyCalories / 1000.0) * 14.0).clamp(25.0, 38.0).roundToDouble();

    // WHO sugar cap: <10% of daily calories, capped at 50g
    final sugarLimitG = math.min(50.0, (dailyCalories * 0.10) / 4.0).roundToDouble();

    // WHO sodium cap: <2000 mg/day
    const sodiumLimitMg = 2000.0;

    final (bmi, bmiCategory) = calculateBmiAsiaPacific(
      heightCm: heightCm,
      weightKg: weightKg,
    );

    return NutritionTargets(
      bmr: double.parse(bmr.toStringAsFixed(1)),
      tdee: double.parse(tdee.toStringAsFixed(1)),
      dailyCalories: dailyCalories,
      safetyFloorApplied: safetyFloorApplied,
      bmi: bmi,
      bmiCategory: bmiCategory,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      fiberG: fiberG,
      sugarLimitG: sugarLimitG,
      sodiumLimitMg: sodiumLimitMg,
      microTargets: defaultMicroTargets(gender),
    );
  }

  /// Sums itemized meal components cleanly (used on local portion adjustments).
  static ({
    double calories,
    double proteinG,
    double carbsG,
    double fatG,
    double fiberG,
    double sugarG,
    double sodiumMg,
    Micronutrients micros,
  }) sumItems(List<MealItemRecord> items) {
    double cal = 0, pro = 0, carb = 0, fat = 0, fib = 0, sug = 0, sod = 0;
    var micro = Micronutrients.zero;
    for (final i in items) {
      if (i.deletedAt != null) continue;
      cal += i.calories;
      pro += i.proteinG;
      carb += i.carbsG;
      fat += i.fatG;
      fib += i.fiberG;
      sug += i.sugarG;
      sod += i.sodiumMg;
      micro = micro + i.micros;
    }
    return (
      calories: double.parse(cal.toStringAsFixed(1)),
      proteinG: double.parse(pro.toStringAsFixed(1)),
      carbsG: double.parse(carb.toStringAsFixed(1)),
      fatG: double.parse(fat.toStringAsFixed(1)),
      fiberG: double.parse(fib.toStringAsFixed(1)),
      sugarG: double.parse(sug.toStringAsFixed(1)),
      sodiumMg: double.parse(sod.toStringAsFixed(1)),
      micros: micro,
    );
  }
}
