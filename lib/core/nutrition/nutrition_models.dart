enum Gender {
  male('male', 'Pria'),
  female('female', 'Wanita');

  const Gender(this.value, this.label);
  final String value;
  final String label;

  static Gender fromValue(String v) =>
      v == 'female' ? Gender.female : Gender.male;
}

enum ActivityLevel {
  sedentary('sedentary', 'Sangat Jarang', 'Kerja duduk / kuliah, minim jalan', 1.20),
  light('light', 'Ringan', 'Banyak aktivitas ringan & jalan kaki', 1.325),
  moderate('moderate', 'Sedang', 'Sering berdiri / mobilitas tinggi', 1.45),
  active('active', 'Aktif', 'Pekerjaan fisik aktif seharian', 1.60),
  veryActive('very_active', 'Sangat Aktif', 'Kerja fisik berat setiap hari', 1.75);

  const ActivityLevel(this.value, this.label, this.shortDesc, this.pal);
  final String value;
  final String label;
  final String shortDesc;
  final double pal;

  static ActivityLevel fromValue(String v) => ActivityLevel.values.firstWhere(
    (e) => e.value == v,
    orElse: () => ActivityLevel.moderate,
  );
}

enum BmrFormula {
  mifflinStJeor('mifflin_st_jeor', 'Mifflin-St Jeor'),
  whoSchofield('who_schofield', 'WHO / Schofield'),
  katchMcArdle('katch_mcardle', 'Katch-McArdle');

  const BmrFormula(this.value, this.label);
  final String value;
  final String label;

  static BmrFormula fromValue(String v) => BmrFormula.values.firstWhere(
    (e) => e.value == v,
    orElse: () => BmrFormula.mifflinStJeor,
  );
}

enum GoalType {
  cutStandard('cut_standard', 'Turun BB (-500)', -500, 1.8),
  cutMild('cut_mild', 'Turun Santai (-300)', -300, 1.6),
  maintain('maintain', 'Jaga BB', 0, 1.4),
  bulkLean('bulk_lean', 'Naik Lean (+250)', 250, 1.6),
  bulkStandard('bulk_standard', 'Naik BB (+400)', 400, 1.8);

  const GoalType(this.value, this.label, this.calorieDelta, this.proteinPerKg);
  final String value;
  final String label;
  final int calorieDelta;
  final double proteinPerKg;

  static GoalType fromValue(String v) => GoalType.values.firstWhere(
    (e) => e.value == v,
    orElse: () => GoalType.maintain,
  );
}

enum MealSlot {
  sarapan('sarapan', 'Sarapan'),
  makanSiang('makan_siang', 'Makan Siang'),
  makanMalam('makan_malam', 'Makan Malam'),
  cemilan('cemilan', 'Cemilan');

  const MealSlot(this.value, this.label);
  final String value;
  final String label;

  static MealSlot fromValue(String v) => MealSlot.values.firstWhere(
    (e) => e.value == v,
    orElse: () => MealSlot.cemilan,
  );

  static MealSlot fromTime(DateTime dt) {
    final h = dt.hour;
    if (h >= 5 && h < 11) return MealSlot.sarapan;
    if (h >= 11 && h < 15) return MealSlot.makanSiang;
    if (h >= 18 && h < 22) return MealSlot.makanMalam;
    return MealSlot.cemilan;
  }
}

enum LogSource {
  photoAi('photo_ai', 'Foto AI'),
  textAi('text_ai', 'Teks AI'),
  barcode('barcode', 'Barcode'),
  labelAi('label_ai', 'Label Gizi'),
  favorite('favorite', 'Favorit'),
  manual('manual', 'Manual');

  const LogSource(this.value, this.label);
  final String value;
  final String label;

  static LogSource fromValue(String v) => LogSource.values.firstWhere(
    (e) => e.value == v,
    orElse: () => LogSource.manual,
  );
}

enum AiConfidence {
  high('high', 'Tinggi'),
  medium('medium', 'Sedang'),
  low('low', 'Perkiraan');

  const AiConfidence(this.value, this.label);
  final String value;
  final String label;

  static AiConfidence? fromValue(String? v) {
    if (v == null) return null;
    for (final c in AiConfidence.values) {
      if (c.value == v) return c;
    }
    return null;
  }
}

class Micronutrients {
  const Micronutrients({
    this.vitaminAMcg = 0,
    this.vitaminCMg = 0,
    this.vitaminDMcg = 0,
    this.vitaminB12Mcg = 0,
    this.calciumMg = 0,
    this.ironMg = 0,
    this.potassiumMg = 0,
  });

  static const zero = Micronutrients();

  final double vitaminAMcg;
  final double vitaminCMg;
  final double vitaminDMcg;
  final double vitaminB12Mcg;
  final double calciumMg;
  final double ironMg;
  final double potassiumMg;

  Micronutrients operator +(Micronutrients other) => Micronutrients(
    vitaminAMcg: vitaminAMcg + other.vitaminAMcg,
    vitaminCMg: vitaminCMg + other.vitaminCMg,
    vitaminDMcg: vitaminDMcg + other.vitaminDMcg,
    vitaminB12Mcg: vitaminB12Mcg + other.vitaminB12Mcg,
    calciumMg: calciumMg + other.calciumMg,
    ironMg: ironMg + other.ironMg,
    potassiumMg: potassiumMg + other.potassiumMg,
  );

  Micronutrients scale(double factor) => Micronutrients(
    vitaminAMcg: vitaminAMcg * factor,
    vitaminCMg: vitaminCMg * factor,
    vitaminDMcg: vitaminDMcg * factor,
    vitaminB12Mcg: vitaminB12Mcg * factor,
    calciumMg: calciumMg * factor,
    ironMg: ironMg * factor,
    potassiumMg: potassiumMg * factor,
  );

  Map<String, dynamic> toMap() => {
    'vitamin_a_mcg': vitaminAMcg,
    'vitamin_c_mg': vitaminCMg,
    'vitamin_d_mcg': vitaminDMcg,
    'vitamin_b12_mcg': vitaminB12Mcg,
    'calcium_mg': calciumMg,
    'iron_mg': ironMg,
    'potassium_mg': potassiumMg,
  };

  factory Micronutrients.fromMap(Map<String, dynamic>? m) {
    if (m == null) return Micronutrients.zero;
    double numVal(String k) {
      final v = m[k];
      if (v is num) return v.toDouble().clamp(0, 1000000);
      return double.tryParse('$v') ?? 0;
    }

    return Micronutrients(
      vitaminAMcg: numVal('vitamin_a_mcg'),
      vitaminCMg: numVal('vitamin_c_mg'),
      vitaminDMcg: numVal('vitamin_d_mcg'),
      vitaminB12Mcg: numVal('vitamin_b12_mcg'),
      calciumMg: numVal('calcium_mg'),
      ironMg: numVal('iron_mg'),
      potassiumMg: numVal('potassium_mg'),
    );
  }
}

class NutritionTargets {
  const NutritionTargets({
    required this.bmr,
    required this.tdee,
    required this.dailyCalories,
    required this.safetyFloorApplied,
    required this.bmi,
    required this.bmiCategory,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.sugarLimitG,
    required this.sodiumLimitMg,
    required this.microTargets,
  });

  final double bmr;
  final double tdee;
  final int dailyCalories;
  final bool safetyFloorApplied;
  final double bmi;
  final String bmiCategory;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final double sugarLimitG;
  final double sodiumLimitMg;
  final Micronutrients microTargets;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.gender,
    required this.birthDate,
    required this.heightCm,
    required this.currentWeightKg,
    this.bodyFatPct,
    required this.activityLevel,
    required this.exerciseDaysPerWeek,
    required this.bmrFormula,
    required this.goalType,
    required this.dailyCalorieTarget,
    required this.proteinTargetG,
    required this.carbsTargetG,
    required this.fatTargetG,
    required this.fiberTargetG,
    required this.sugarLimitG,
    required this.sodiumLimitMg,
    required this.updatedAt,
  });

  final String id;
  final String displayName;
  final Gender gender;
  final DateTime birthDate;
  final double heightCm;
  final double currentWeightKg;
  final double? bodyFatPct;
  final ActivityLevel activityLevel;
  final int exerciseDaysPerWeek;
  final BmrFormula bmrFormula;
  final GoalType goalType;
  final int dailyCalorieTarget;
  final double proteinTargetG;
  final double carbsTargetG;
  final double fatTargetG;
  final double fiberTargetG;
  final double sugarLimitG;
  final double sodiumLimitMg;
  final DateTime updatedAt;

  int ageAt([DateTime? now]) {
    final ref = now ?? DateTime.now();
    var age = ref.year - birthDate.year;
    if (ref.month < birthDate.month ||
        (ref.month == birthDate.month && ref.day < birthDate.day)) {
      age--;
    }
    return age.clamp(12, 100);
  }

  UserProfile copyWith({
    String? id,
    String? displayName,
    Gender? gender,
    DateTime? birthDate,
    double? heightCm,
    double? currentWeightKg,
    double? bodyFatPct,
    bool clearBodyFat = false,
    ActivityLevel? activityLevel,
    int? exerciseDaysPerWeek,
    BmrFormula? bmrFormula,
    GoalType? goalType,
    int? dailyCalorieTarget,
    double? proteinTargetG,
    double? carbsTargetG,
    double? fatTargetG,
    double? fiberTargetG,
    double? sugarLimitG,
    double? sodiumLimitMg,
    DateTime? updatedAt,
  }) => UserProfile(
    id: id ?? this.id,
    displayName: displayName ?? this.displayName,
    gender: gender ?? this.gender,
    birthDate: birthDate ?? this.birthDate,
    heightCm: heightCm ?? this.heightCm,
    currentWeightKg: currentWeightKg ?? this.currentWeightKg,
    bodyFatPct: clearBodyFat ? null : (bodyFatPct ?? this.bodyFatPct),
    activityLevel: activityLevel ?? this.activityLevel,
    exerciseDaysPerWeek: exerciseDaysPerWeek ?? this.exerciseDaysPerWeek,
    bmrFormula: bmrFormula ?? this.bmrFormula,
    goalType: goalType ?? this.goalType,
    dailyCalorieTarget: dailyCalorieTarget ?? this.dailyCalorieTarget,
    proteinTargetG: proteinTargetG ?? this.proteinTargetG,
    carbsTargetG: carbsTargetG ?? this.carbsTargetG,
    fatTargetG: fatTargetG ?? this.fatTargetG,
    fiberTargetG: fiberTargetG ?? this.fiberTargetG,
    sugarLimitG: sugarLimitG ?? this.sugarLimitG,
    sodiumLimitMg: sodiumLimitMg ?? this.sodiumLimitMg,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

class WeightLogRecord {
  const WeightLogRecord({
    required this.id,
    required this.loggedDate,
    required this.weightKg,
    this.bodyFatPct,
    this.note,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String loggedDate; // YYYY-MM-DD
  final double weightKg;
  final double? bodyFatPct;
  final String? note;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

class MealItemRecord {
  const MealItemRecord({
    required this.id,
    required this.mealId,
    required this.eatenDate,
    required this.foodName,
    this.foodCategory,
    required this.portionLabel,
    required this.grams,
    this.portionMultiplier = 1.0,
    this.barcode,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.sugarG,
    required this.sodiumMg,
    this.micros = Micronutrients.zero,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String mealId;
  final String eatenDate;
  final String foodName;
  final String? foodCategory;
  final String portionLabel;
  final double grams;
  final double portionMultiplier;
  final String? barcode;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final double sugarG;
  final double sodiumMg;
  final Micronutrients micros;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Scales all nutrition values proportionally from current multiplier to [newMultiplier].
  MealItemRecord withMultiplier(double newMultiplier) {
    final safeNew = newMultiplier.clamp(0.1, 50.0);
    final ratio = portionMultiplier > 0 ? safeNew / portionMultiplier : safeNew;
    final nextGrams = grams * ratio;
    final nextLabel = RegExp(r'^\d+g$').hasMatch(portionLabel.trim())
        ? '${nextGrams.round()}g'
        : portionLabel;
    return MealItemRecord(
      id: id,
      mealId: mealId,
      eatenDate: eatenDate,
      foodName: foodName,
      foodCategory: foodCategory,
      portionLabel: nextLabel,
      grams: nextGrams,
      portionMultiplier: safeNew,
      barcode: barcode,
      calories: calories * ratio,
      proteinG: proteinG * ratio,
      carbsG: carbsG * ratio,
      fatG: fatG * ratio,
      fiberG: fiberG * ratio,
      sugarG: sugarG * ratio,
      sodiumMg: sodiumMg * ratio,
      micros: micros.scale(ratio),
      updatedAt: DateTime.now().toUtc(),
      deletedAt: deletedAt,
    );
  }

  /// Scales nutrition proportionally when user edits grams directly.
  MealItemRecord withGrams(double newGrams) {
    final safeGrams = newGrams.clamp(1.0, 5000.0);
    final ratio = grams > 0 ? safeGrams / grams : 1.0;
    return MealItemRecord(
      id: id,
      mealId: mealId,
      eatenDate: eatenDate,
      foodName: foodName,
      foodCategory: foodCategory,
      portionLabel: '${safeGrams.round()}g',
      grams: safeGrams,
      portionMultiplier: (portionMultiplier * ratio).clamp(0.05, 50.0),
      barcode: barcode,
      calories: calories * ratio,
      proteinG: proteinG * ratio,
      carbsG: carbsG * ratio,
      fatG: fatG * ratio,
      fiberG: fiberG * ratio,
      sugarG: sugarG * ratio,
      sodiumMg: sodiumMg * ratio,
      micros: micros.scale(ratio),
      updatedAt: DateTime.now().toUtc(),
      deletedAt: deletedAt,
    );
  }
}

class MealRecord {
  const MealRecord({
    required this.id,
    required this.eatenDate,
    required this.eatenAt,
    required this.mealSlot,
    required this.title,
    required this.source,
    this.aiConfidence,
    this.aiNotes,
    this.localImagePath,
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
    required this.totalFiberG,
    required this.totalSugarG,
    required this.totalSodiumMg,
    this.items = const [],
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String eatenDate; // YYYY-MM-DD
  final DateTime eatenAt;
  final MealSlot mealSlot;
  final String title;
  final LogSource source;
  final AiConfidence? aiConfidence;
  final String? aiNotes;
  final String? localImagePath;
  final double totalCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatG;
  final double totalFiberG;
  final double totalSugarG;
  final double totalSodiumMg;
  final List<MealItemRecord> items;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Micronutrients get totalMicros => items.fold(
    Micronutrients.zero,
    (acc, item) => acc + item.micros,
  );
}

class FavoriteMealRecord {
  const FavoriteMealRecord({
    required this.id,
    required this.title,
    required this.defaultMealSlot,
    required this.totalCalories,
    required this.totalProteinG,
    required this.useCount,
    this.items = const [],
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String title;
  final MealSlot defaultMealSlot;
  final double totalCalories;
  final double totalProteinG;
  final int useCount;
  final List<MealItemRecord> items;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

class PackagedProductRecord {
  const PackagedProductRecord({
    required this.barcode,
    required this.productName,
    this.brand,
    required this.servingSizeG,
    required this.caloriesPerServing,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.sugarG,
    required this.sodiumMg,
    required this.source,
    required this.updatedAt,
  });

  final String barcode;
  final String productName;
  final String? brand;
  final double servingSizeG;
  final double caloriesPerServing;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final double sugarG;
  final double sodiumMg;
  final String source;
  final DateTime updatedAt;
}

class DailyNutritionSummary {
  const DailyNutritionSummary({
    required this.eatenDate,
    required this.mealsCount,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.sugarG,
    required this.sodiumMg,
    required this.micros,
  });

  final String eatenDate;
  final int mealsCount;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final double sugarG;
  final double sodiumMg;
  final Micronutrients micros;
}

class TopFoodStat {
  const TopFoodStat({
    required this.foodName,
    required this.timesEaten,
    required this.avgGrams,
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalSugarG,
  });

  final String foodName;
  final int timesEaten;
  final double avgGrams;
  final double totalCalories;
  final double totalProteinG;
  final double totalSugarG;
}
