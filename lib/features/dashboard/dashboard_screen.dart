import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/nutrition/nutrition_calculator.dart';
import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import 'widgets/intraday_horizon_chart.dart';
import 'widgets/micronutrient_sheet.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({
    super.key,
    required this.profile,
    required this.onOpenQuickLog,
    required this.onEditMeal,
  });

  final UserProfile profile;
  final VoidCallback onOpenQuickLog;
  final void Function(MealRecord meal) onEditMeal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final selectedDate = ref.watch(selectedDateProvider);
    final mealsAsync = ref.watch(dailyMealsProvider);
    final summaryAsync = ref.watch(dailySummaryProvider);
    final microTargets = NutritionCalculator.defaultMicroTargets(profile.gender);

    final meals = mealsAsync.value ?? const <MealRecord>[];
    final summary = summaryAsync.value ??
        DailyNutritionSummary(
          eatenDate: formatIsoDate(selectedDate),
          mealsCount: 0,
          calories: 0,
          proteinG: 0,
          carbsG: 0,
          fatG: 0,
          fiberG: 0,
          sugarG: 0,
          sodiumMg: 0,
          micros: Micronutrients.zero,
        );

    final remaining = profile.dailyCalorieTarget - summary.calories.round();
    final isOverCal = remaining < 0;
    final calPct = profile.dailyCalorieTarget > 0
        ? ((summary.calories / profile.dailyCalorieTarget) * 100).round()
        : 0;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: t.heroShell,
          foregroundColor: t.heroOnShell,
          titleSpacing: 16,
          title: const Text(
            'AudricTracker',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          actions: [
            _DateNavPill(
              date: selectedDate,
              onPrev: () => ref.read(selectedDateProvider.notifier).setDate(
                    selectedDate.subtract(const Duration(days: 1)),
                  ),
              onNext: isSameDay(selectedDate, DateTime.now())
                  ? null
                  : () => ref.read(selectedDateProvider.notifier).setDate(
                        selectedDate.add(const Duration(days: 1)),
                      ),
              onPick: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDate,
                  firstDate: DateTime(2024),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  ref.read(selectedDateProvider.notifier).setDate(picked);
                }
              },
            ),
            const SizedBox(width: 8),
          ],
        ),

        // 1. Hero Energy Band (Deep Alpine Teal + Intraday Horizon)
        SliverToBoxAdapter(
          child: Container(
            color: t.heroShell,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: formatKcal(remaining.abs()),
                                  style: AppTheme.mono(
                                    fontSize: 38,
                                    fontWeight: FontWeight.w800,
                                    color: isOverCal
                                        ? const Color(0xFFFCA5A5)
                                        : t.heroOnShell,
                                  ),
                                ),
                                TextSpan(
                                  text: isOverCal ? ' kkal lebih' : ' kkal sisa',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: t.heroMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${profile.goalType.label} · ${profile.bmrFormula.label}',
                            style: TextStyle(fontSize: 12, color: t.heroMuted),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${formatKcal(summary.calories)} masuk',
                          style: AppTheme.mono(
                            fontSize: 11,
                            color: t.heroOnShell,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatKcal(profile.dailyCalorieTarget)} target',
                          style: AppTheme.mono(
                            fontSize: 11,
                            color: t.heroMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                IntradayHorizonChart(
                  meals: meals,
                  targetCalories: profile.dailyCalorieTarget,
                ),
              ],
            ),
          ),
        ),

        // 2. Macro & Fiber Band (2x2 tabular hairline band)
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: t.canvas,
              border: Border(bottom: BorderSide(color: t.hairline)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Makro & Serat',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'AKG · $calPct%',
                      style: AppTheme.mono(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _MacroBar(
                        label: 'Protein',
                        actual: summary.proteinG,
                        target: profile.proteinTargetG,
                        color: t.protein,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _MacroBar(
                        label: 'Karbo',
                        actual: summary.carbsG,
                        target: profile.carbsTargetG,
                        color: t.carbs,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _MacroBar(
                        label: 'Lemak',
                        actual: summary.fatG,
                        target: profile.fatTargetG,
                        color: t.fat,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _MacroBar(
                        label: 'Serat',
                        actual: summary.fiberG,
                        target: profile.fiberTargetG,
                        color: t.fiber,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // 3. WHO Limits + 7 Micronutrients Strip
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color: t.bandSubtle,
              border: Border(bottom: BorderSide(color: t.hairline)),
            ),
            child: Column(
              children: [
                _WhoLimitRow(
                  label: 'Gula WHO (<${profile.sugarLimitG.round()}g)',
                  valueText: '${formatGram(summary.sugarG)}g',
                  pct: profile.sugarLimitG > 0
                      ? ((summary.sugarG / profile.sugarLimitG) * 100).round()
                      : 0,
                ),
                const SizedBox(height: 6),
                _WhoLimitRow(
                  label: 'Natrium WHO (<${formatKcal(profile.sodiumLimitMg)}mg)',
                  valueText: '${formatKcal(summary.sodiumMg)}mg',
                  pct: profile.sodiumLimitMg > 0
                      ? ((summary.sodiumMg / profile.sodiumLimitMg) * 100).round()
                      : 0,
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => MicronutrientSheet(
                      actual: summary.micros,
                      target: microTargets,
                    ),
                  ),
                  borderRadius: BorderRadius.circular(10),
                  child: _MicronutrientRail(
                    actual: summary.micros,
                    target: microTargets,
                  ),
                ),
              ],
            ),
          ),
        ),

        // 4. Meal Log Header
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Catatan Makan',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${meals.length} sesi',
                  style: AppTheme.mono(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),

        // 5. Meal List or Clean Empty State
        if (meals.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: t.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.hairline),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.restaurant_menu_rounded,
                      size: 28,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada catatan makan.',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: onOpenQuickLog,
                      icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                      label: const Text('Catat Makanan'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            sliver: SliverList.separated(
              itemCount: meals.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, index) {
                final meal = meals[index];
                return _MealRowTile(
                  meal: meal,
                  onTap: () => onEditMeal(meal),
                  onDelete: () async {
                    final repo = ref.read(nutritionRepositoryProvider);
                    await repo.softDeleteMeal(meal.id);
                    ref.read(dataVersionProvider.notifier).bump();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..clearSnackBars()
                      ..showSnackBar(
                        SnackBar(
                          content: Text('${meal.title} dihapus.'),
                          action: SnackBarAction(
                            label: 'Urungkan',
                            onPressed: () async {
                              await repo.restoreMeal(meal.id);
                              ref.read(dataVersionProvider.notifier).bump();
                            },
                          ),
                        ),
                      );
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

class _DateNavPill extends StatelessWidget {
  const _DateNavPill({
    required this.date,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
  });

  final DateTime date;
  final VoidCallback onPrev;
  final VoidCallback? onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onPrev,
            icon: const Icon(Icons.chevron_left_rounded, size: 20),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
          ),
          InkWell(
            onTap: onPick,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 136),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(
                  formatIdDateShort(date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded, size: 20),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.actual,
    required this.target,
    required this.color,
  });

  final String label;
  final double actual;
  final double target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ratio = target > 0 ? (actual / target).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '${formatGram(actual)} / ${target.round()}g',
                  style: AppTheme.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: t.hairline,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _WhoLimitRow extends StatelessWidget {
  const _WhoLimitRow({
    required this.label,
    required this.valueText,
    required this.pct,
  });

  final String label;
  final String valueText;
  final int pct;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isWarn = pct >= 80;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: isWarn ? t.whoWarnBg : t.whoOkBg,
            borderRadius: BorderRadius.circular(6),
            border: isWarn ? Border.all(color: t.whoWarnBorder) : null,
          ),
          child: Text(
            '$valueText · $pct%',
            style: AppTheme.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isWarn ? t.whoWarnFg : t.whoOkFg,
            ),
          ),
        ),
      ],
    );
  }
}

class _MicronutrientRail extends StatelessWidget {
  const _MicronutrientRail({required this.actual, required this.target});

  final Micronutrients actual;
  final Micronutrients target;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;

    int pct(double a, double g) => g > 0 ? ((a / g) * 100).round() : 0;

    final cells = [
      ('Vit A', pct(actual.vitaminAMcg, target.vitaminAMcg)),
      ('Vit C', pct(actual.vitaminCMg, target.vitaminCMg)),
      ('Vit D', pct(actual.vitaminDMcg, target.vitaminDMcg)),
      ('B12', pct(actual.vitaminB12Mcg, target.vitaminB12Mcg)),
      ('Ca', pct(actual.calciumMg, target.calciumMg)),
      ('Fe', pct(actual.ironMg, target.ironMg)),
      ('K', pct(actual.potassiumMg, target.potassiumMg)),
    ];

    return Row(
      children: [
        for (int i = 0; i < cells.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              decoration: BoxDecoration(
                color: t.cardSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: t.hairline),
              ),
              child: Column(
                children: [
                  Text(
                    cells[i].$1,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${cells[i].$2}%',
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: AppTheme.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: cells[i].$2 >= 100
                          ? t.fiber
                          : (cells[i].$2 > 0 && cells[i].$2 < 50)
                          ? t.microLowFg
                          : cs.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MealRowTile extends StatelessWidget {
  const _MealRowTile({
    required this.meal,
    required this.onTap,
    required this.onDelete,
  });

  final MealRecord meal;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final hasPhoto =
        meal.localImagePath != null && File(meal.localImagePath!).existsSync();

    return Dismissible(
      key: ValueKey(meal.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: cs.error,
        child: Icon(Icons.delete_outline_rounded, color: cs.onError),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              // Natural untinted photo thumbnail OR clean Material icon tile
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: hasPhoto
                      ? Image.file(
                          File(meal.localImagePath!),
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: t.bandSubtle,
                          child: Icon(
                            _iconForSlot(meal.mealSlot),
                            size: 22,
                            color: cs.primary,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meal.title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${meal.mealSlot.label} · P ${formatGram(meal.totalProteinG)}g · Serat ${formatGram(meal.totalFiberG)}g · ${meal.source.label}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatKcal(meal.totalCalories),
                    style: AppTheme.mono(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
                  Text(
                    formatTimeHm(meal.eatenAt),
                    style: AppTheme.mono(
                      fontSize: 10,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconForSlot(MealSlot slot) => switch (slot) {
    MealSlot.sarapan => Icons.wb_sunny_outlined,
    MealSlot.makanSiang => Icons.restaurant_rounded,
    MealSlot.makanMalam => Icons.dinner_dining_rounded,
    MealSlot.cemilan => Icons.local_cafe_outlined,
  };
}
