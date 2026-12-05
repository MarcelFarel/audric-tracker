import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/nutrition/nutrition_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatters.dart';

/// Signature Move ("Almanak Elevasi Harian"):
/// Plots cumulative meal calories across 06:00–22:00 against the daily TDEE target horizon.
class IntradayHorizonChart extends StatelessWidget {
  const IntradayHorizonChart({
    super.key,
    required this.meals,
    required this.targetCalories,
  });

  final List<MealRecord> meals;
  final int targetCalories;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sorted = [...meals]..sort((a, b) => a.eatenAt.compareTo(b.eatenAt));

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: t.heroChartTrack,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'PROFIL ENERGI INTRADAY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: t.heroMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Target ${formatKcal(targetCalories)}',
                style: AppTheme.mono(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: t.heroMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 54,
            width: double.infinity,
            child: CustomPaint(
              painter: _HorizonPainter(
                meals: sorted,
                targetCalories: targetCalories.toDouble(),
                lineColor: t.heroChartLine,
                targetLineColor: t.heroMuted.withValues(alpha: 0.6),
                warnColor: const Color(0xFFFBBF24),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final tick in const ['06:00', '10:00', '14:00', '18:00', '22:00'])
                Text(
                  tick,
                  style: AppTheme.mono(
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                    color: t.heroMuted.withValues(alpha: 0.8),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HorizonPainter extends CustomPainter {
  _HorizonPainter({
    required this.meals,
    required this.targetCalories,
    required this.lineColor,
    required this.targetLineColor,
    required this.warnColor,
  });

  final List<MealRecord> meals;
  final double targetCalories;
  final Color lineColor;
  final Color targetLineColor;
  final Color warnColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const startMin = 6 * 60; // 06:00
    const endMin = 22 * 60; // 22:00
    const span = endMin - startMin;

    double total = 0;
    for (final m in meals) {
      total += m.totalCalories;
    }
    final maxY = math.max(targetCalories * 1.15, math.max(total * 1.1, 500));

    double yFor(double kcal) =>
        (h - 4) - ((kcal / maxY).clamp(0.0, 1.0) * (h - 10));

    double xFor(DateTime dt) {
      final mins = (dt.hour * 60 + dt.minute).clamp(startMin, endMin);
      return ((mins - startMin) / span) * w;
    }

    // Dashed target line
    final targetY = yFor(targetCalories);
    final dashPaint = Paint()
      ..color = targetLineColor
      ..strokeWidth = 1;
    for (double x = 0; x < w; x += 7) {
      canvas.drawLine(
        Offset(x, targetY),
        Offset(math.min(x + 3.5, w), targetY),
        dashPaint,
      );
    }

    if (meals.isEmpty) {
      final basePaint = Paint()
        ..color = lineColor.withValues(alpha: 0.35)
        ..strokeWidth = 1.5;
      canvas.drawLine(Offset(0, h - 4), Offset(w, h - 4), basePaint);
      return;
    }

    // Step-elevation path
    final strokePath = Path()..moveTo(0, yFor(0));
    final fillPath = Path()..moveTo(0, h)..lineTo(0, yFor(0));

    double cumulative = 0;
    double lastX = 0;
    final points = <({Offset pos, bool isHigh})>[];

    for (final m in meals) {
      final x = math.max(lastX, xFor(m.eatenAt));
      strokePath.lineTo(x, yFor(cumulative));
      fillPath.lineTo(x, yFor(cumulative));

      cumulative += m.totalCalories;
      final y = yFor(cumulative);
      strokePath.lineTo(x, y);
      fillPath.lineTo(x, y);

      points.add((pos: Offset(x, y), isHigh: cumulative >= targetCalories * 0.85));
      lastX = x;
    }

    strokePath.lineTo(w, yFor(cumulative));
    fillPath
      ..lineTo(w, yFor(cumulative))
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()..color = lineColor.withValues(alpha: 0.2),
    );
    canvas.drawPath(
      strokePath,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );

    for (final pt in points) {
      canvas.drawCircle(
        pt.pos,
        3.5,
        Paint()..color = pt.isHigh ? warnColor : Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HorizonPainter old) =>
      old.meals != meals || old.targetCalories != targetCalories;
}
