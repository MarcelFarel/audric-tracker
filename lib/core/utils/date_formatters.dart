import 'package:intl/intl.dart';

String formatIsoDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String formatIdDateShort(DateTime dt) {
  const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  final dayName = days[dt.weekday - 1];
  final monthName = months[dt.month - 1];
  final now = DateTime.now();
  if (isSameDay(dt, now)) {
    return 'Hari Ini · $dayName ${dt.day} $monthName';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (isSameDay(dt, yesterday)) {
    return 'Kemarin · $dayName ${dt.day} $monthName';
  }
  return '$dayName, ${dt.day} $monthName ${dt.year}';
}

String formatTimeHm(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

String formatKcal(num value) =>
    NumberFormat('#,##0', 'id_ID').format(value.round());

String formatGram(double value) {
  if (value >= 100 || value == value.roundToDouble()) {
    return value.round().toString();
  }
  return value.toStringAsFixed(1);
}
