import 'package:material_ui/material_ui.dart';

import '../../../core/nutrition/nutrition_models.dart';
import '../../../core/theme/app_theme.dart';

class MicronutrientSheet extends StatelessWidget {
  const MicronutrientSheet({
    super.key,
    required this.actual,
    required this.target,
  });

  final Micronutrients actual;
  final Micronutrients target;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;

    final rows = [
      ('Vitamin A', actual.vitaminAMcg, target.vitaminAMcg, 'mcg'),
      ('Vitamin C', actual.vitaminCMg, target.vitaminCMg, 'mg'),
      ('Vitamin D', actual.vitaminDMcg, target.vitaminDMcg, 'mcg'),
      ('Vitamin B12', actual.vitaminB12Mcg, target.vitaminB12Mcg, 'mcg'),
      ('Kalsium', actual.calciumMg, target.calciumMg, 'mg'),
      ('Zat Besi', actual.ironMg, target.ironMg, 'mg'),
      ('Kalium', actual.potassiumMg, target.potassiumMg, 'mg'),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: t.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Mikronutrisi AKG',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '7 Indikator',
                  style: AppTheme.mono(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            for (final (name, val, goal, unit) in rows) ...[
              _MicroDetailRow(
                name: name,
                actual: val,
                target: goal,
                unit: unit,
              ),
              const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}

class _MicroDetailRow extends StatelessWidget {
  const _MicroDetailRow({
    required this.name,
    required this.actual,
    required this.target,
    required this.unit,
  });

  final String name;
  final double actual;
  final double target;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final ratio = target > 0 ? (actual / target) : 0.0;
    final pct = (ratio * 100).round();
    final isLow = pct < 50;
    final barColor = pct >= 100
        ? t.fiber
        : isLow
        ? t.microLowFg
        : cs.primary;

    String fmt(double v) =>
        v >= 100 ? v.round().toString() : v.toStringAsFixed(1);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${fmt(actual)} / ${fmt(target)} $unit',
                style: AppTheme.mono(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 44,
                child: Text(
                  '$pct%',
                  textAlign: TextAlign.right,
                  style: AppTheme.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: barColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: t.hairline,
              color: barColor,
            ),
          ),
        ],
      ),
    );
  }
}
