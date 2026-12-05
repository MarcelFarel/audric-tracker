import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({
    super.key,
    required this.profile,
    required this.onJumpToDate,
  });

  final UserProfile profile;
  final void Function(DateTime date) onJumpToDate;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  int _days = 7;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    ref.watch(dataVersionProvider);
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final repo = ref.watch(nutritionRepositoryProvider);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final from = today.subtract(Duration(days: _days - 1));

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          title: const Text(
            'Riwayat',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SegmentedButton<int>(
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected)
                        ? t.heroShell
                        : t.heroOnShell,
                  ),
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected)
                        ? t.heroOnShell
                        : Colors.white.withValues(alpha: 0.12),
                  ),
                  side: WidgetStatePropertyAll(
                    BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                  ),
                ),
                segments: const [
                  ButtonSegment(value: 7, label: Text('7H')),
                  ButtonSegment(value: 30, label: Text('30H')),
                ],
                selected: {_days},
                onSelectionChanged: (v) => setState(() => _days = v.first),
              ),
            ),
          ],
        ),

        // 1. Trend Chart + Averages
        SliverToBoxAdapter(
          child: FutureBuilder<List<DailyNutritionSummary>>(
            future: repo.getDailySummariesRange(from: from, to: today),
            builder: (context, snap) {
              final rows = snap.data ?? const <DailyNutritionSummary>[];
              final byDate = {for (final r in rows) r.eatenDate: r};
              final series = List.generate(_days, (i) {
                final d = from.add(Duration(days: i));
                final iso = formatIsoDate(d);
                return (date: d, summary: byDate[iso]);
              });

              final loggedDays = rows.length;
              double avg(double Function(DailyNutritionSummary) fn) =>
                  loggedDays == 0
                      ? 0
                      : rows.fold(0.0, (a, e) => a + fn(e)) / loggedDays;

              return Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                decoration: BoxDecoration(
                  color: t.cardSurface,
                  border: Border(bottom: BorderSide(color: t.hairline)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Tren Kalori $_days Hari',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '$loggedDays/$_days hari tercatat',
                          style: AppTheme.mono(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 110,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _TrendBarPainter(
                          values: series
                              .map((e) => e.summary?.calories ?? 0.0)
                              .toList(),
                          target: widget.profile.dailyCalorieTarget.toDouble(),
                          barColor: cs.primary,
                          overColor: t.whoWarnFg,
                          emptyColor: t.hairline,
                          targetLineColor: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _avgStat('Rata Kalori', formatKcal(avg((s) => s.calories))),
                        _avgStat('Protein', '${formatGram(avg((s) => s.proteinG))}g'),
                        _avgStat('Serat', '${formatGram(avg((s) => s.fiberG))}g'),
                        _avgStat('Gula', '${formatGram(avg((s) => s.sugarG))}g'),
                      ],
                    ),
                    if (rows.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      for (final r in rows.reversed.take(7))
                        InkWell(
                          onTap: () => widget.onJumpToDate(
                            DateTime.parse(r.eatenDate),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    formatIdDateShort(
                                      DateTime.parse(r.eatenDate),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  'P ${formatGram(r.proteinG)}g · S ${formatGram(r.fiberG)}g',
                                  style: AppTheme.mono(
                                    fontSize: 11,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: 68,
                                  child: Text(
                                    '${formatKcal(r.calories)} kkal',
                                    textAlign: TextAlign.right,
                                    style: AppTheme.mono(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: r.calories >
                                              widget.profile.dailyCalorieTarget
                                          ? t.whoWarnFg
                                          : cs.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),

        // 2. Top Foods
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Makanan Teratas',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari makanan',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
        ),

        SliverToBoxAdapter(
          child: FutureBuilder<List<TopFoodStat>>(
            future: repo.getTopFoods(limit: 15, query: _search),
            builder: (context, snap) {
              final items = snap.data ?? const <TopFoodStat>[];
              if (items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  child: Text(
                    'Belum ada riwayat makanan.',
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Column(
                  children: [
                    for (final item in items) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.foodName,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${item.timesEaten}x · rata ${item.avgGrams.round()}g · P ${formatGram(item.totalProteinG)}g',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${formatKcal(item.totalCalories)} kkal',
                              style: AppTheme.mono(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: cs.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(),
                    ],
                  ],
                ),
              );
            },
          ),
        ),

        // 3. Favorites Section
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            child: _FavoritesBlock(),
          ),
        ),
      ],
    );
  }

  Widget _avgStat(String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(value, style: AppTheme.mono(fontSize: 13, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _FavoritesBlock extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final favs = ref.watch(favoritesProvider).value ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Menu Favorit (${favs.length})',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        if (favs.isEmpty)
          Text(
            'Belum ada menu favorit.',
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
          )
        else
          for (final fav in favs) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                fav.title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                '${formatKcal(fav.totalCalories)} kkal · P ${formatGram(fav.totalProteinG)}g · ${fav.useCount}x',
                style: AppTheme.mono(fontSize: 11, color: cs.onSurfaceVariant),
              ),
              trailing: IconButton(
                onPressed: () async {
                  await ref
                      .read(nutritionRepositoryProvider)
                      .deleteFavorite(fav.id);
                  ref.read(dataVersionProvider.notifier).bump();
                },
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
            const Divider(),
          ],
      ],
    );
  }
}

class _TrendBarPainter extends CustomPainter {
  _TrendBarPainter({
    required this.values,
    required this.target,
    required this.barColor,
    required this.overColor,
    required this.emptyColor,
    required this.targetLineColor,
  });

  final List<double> values;
  final double target;
  final Color barColor;
  final Color overColor;
  final Color emptyColor;
  final Color targetLineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxVal = values.fold(target * 1.15, (a, b) => math.max(a, b * 1.1));
    final slotW = size.width / values.length;
    final barW = math.max(4.0, slotW * 0.62);

    // Target dashed line
    final targetY = size.height - ((target / maxVal) * size.height);
    final dashPaint = Paint()
      ..color = targetLineColor.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, targetY),
        Offset(math.min(x + 4, size.width), targetY),
        dashPaint,
      );
    }

    for (int i = 0; i < values.length; i++) {
      final v = values[i];
      final x = (i * slotW) + ((slotW - barW) / 2);
      final h = v <= 0 ? 4.0 : math.max(4.0, (v / maxVal) * size.height);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, size.height - h, barW, h),
        const Radius.circular(3),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = v <= 0
              ? emptyColor
              : v > target
              ? overColor
              : barColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendBarPainter old) =>
      old.values != values || old.target != target;
}
