/// "Your nutrition story": Week / Month / Year aggregates for the Insights screen.
///
///   week  -> 7 daily points ending at endDate
///   month -> 30 daily points ending at endDate
///   year  -> 12 monthly points (average kcal per logged day)
library;

import '../models/logs.dart';
import '../models/nutrients.dart';
import 'dates.dart';

enum InsightPeriod { week, month, year }

class CaloriePoint {
  const CaloriePoint({required this.label, required this.date, required this.calories, required this.daysLogged});
  final String label;

  /// First day of the bucket.
  final String date;

  /// Day buckets: kcal that day. Month buckets: average kcal per logged day.
  final int calories;
  final int daysLogged;
}

class WeightPoint {
  const WeightPoint(this.date, this.weightKg);
  final String date;
  final double weightKg;
}

class Insights {
  const Insights({
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.caloriePoints,
    required this.averageDailyCalories,
    required this.calorieTarget,
    required this.daysLogged,
    required this.daysOnTarget,
    required this.weightPoints,
    required this.startKg,
    required this.latestKg,
    required this.changeKg,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.proteinPct,
    required this.carbsPct,
    required this.fatPct,
    required this.averageWaterGlasses,
  });

  final InsightPeriod period;
  final String startDate;
  final String endDate;
  final List<CaloriePoint> caloriePoints;
  final int averageDailyCalories;
  final int? calorieTarget;
  final int daysLogged;

  /// Logged days within +/-10% of the calorie target.
  final int daysOnTarget;
  final List<WeightPoint> weightPoints;
  final double? startKg;
  final double? latestKg;
  final double? changeKg;

  /// Average grams per logged day.
  final double proteinG;
  final double carbsG;
  final double fatG;

  /// Share of macro calories (4/4/9 kcal per g); always sums to 100.
  final int proteinPct;
  final int carbsPct;
  final int fatPct;
  final double averageWaterGlasses;
}

({String start, String end}) periodRange(InsightPeriod period, String endDate) {
  switch (period) {
    case InsightPeriod.week:
      return (start: addDays(endDate, -6), end: endDate);
    case InsightPeriod.month:
      return (start: addDays(endDate, -29), end: endDate);
    case InsightPeriod.year:
      final y = int.parse(endDate.substring(0, 4));
      final m = int.parse(endDate.substring(5, 7));
      final idx = y * 12 + (m - 1) - 11;
      final sy = idx ~/ 12;
      final sm = idx % 12 + 1;
      return (start: '$sy-${sm.toString().padLeft(2, '0')}-01', end: endDate);
  }
}

/// Integer percentages that always sum to 100 (largest remainder).
List<int> percentages(List<double> values) {
  final total = values.fold<double>(0, (a, b) => a + b);
  if (total <= 0) return List.filled(values.length, 0);
  final raw = values.map((v) => v / total * 100).toList();
  final floored = raw.map((v) => v.floor()).toList();
  var remainder = 100 - floored.fold<int>(0, (a, b) => a + b);
  // Largest fractional part first; ties keep their original order.
  final order = List.generate(raw.length, (i) => i)
    ..sort((a, b) {
      final byFrac = (raw[b] - raw[b].floor()).compareTo(raw[a] - raw[a].floor());
      return byFrac != 0 ? byFrac : a.compareTo(b);
    });
  for (final i in order) {
    if (remainder <= 0) break;
    floored[i] += 1;
    remainder -= 1;
  }
  return floored;
}

List<String> _monthStarts(String start, String end) {
  final out = <String>[];
  var y = int.parse(start.substring(0, 4));
  var m = int.parse(start.substring(5, 7));
  final endKey = monthKey(end);
  while (true) {
    final key = '$y-${m.toString().padLeft(2, '0')}';
    out.add('$key-01');
    if (key.compareTo(endKey) >= 0) break;
    m += 1;
    if (m > 12) {
      m = 1;
      y += 1;
    }
  }
  return out;
}

Insights buildInsights({
  required InsightPeriod period,
  required String endDate,
  required List<DailySummary> summaries,
  required List<WeightPoint> weights,
  required int? calorieTarget,
}) {
  final range = periodRange(period, endDate);
  bool inRange(String d) => d.compareTo(range.start) >= 0 && d.compareTo(range.end) <= 0;

  final byDate = <String, DailySummary>{for (final s in summaries) if (inRange(s.date)) s.date: s};
  final logged = byDate.values.where((s) => s.totals.calories > 0).toList();

  // Calorie points.
  final List<CaloriePoint> points;
  if (period == InsightPeriod.year) {
    points = _monthStarts(range.start, range.end).map((first) {
      final key = monthKey(first);
      final days = logged.where((s) => monthKey(s.date) == key).toList();
      final sum = days.fold<double>(0, (a, s) => a + s.totals.calories);
      return CaloriePoint(
        label: monthLabel(first),
        date: first,
        calories: days.isEmpty ? 0 : (sum / days.length).round(),
        daysLogged: days.length,
      );
    }).toList();
  } else {
    points = dateRange(range.start, range.end).map((d) {
      final kcal = byDate[d]?.totals.calories ?? 0;
      return CaloriePoint(
        label: period == InsightPeriod.week ? weekdayLabel(d) : int.parse(d.substring(8, 10)).toString(),
        date: d,
        calories: kcal.round(),
        daysLogged: kcal > 0 ? 1 : 0,
      );
    }).toList();
  }

  final daysLogged = logged.length;
  final kcalSum = logged.fold<double>(0, (a, s) => a + s.totals.calories);
  final target = calorieTarget;
  final daysOnTarget = target != null && target > 0
      ? logged.where((s) => (s.totals.calories - target).abs() <= target * 0.1).length
      : 0;

  final p = logged.fold<double>(0, (a, s) => a + s.totals.protein);
  final c = logged.fold<double>(0, (a, s) => a + s.totals.carbs);
  final f = logged.fold<double>(0, (a, s) => a + s.totals.fat);
  final pct = percentages([p * 4, c * 4, f * 9]);
  double avg(double x) => daysLogged == 0 ? 0 : roundTo(x / daysLogged, 1);

  final waterDays = byDate.values.where((s) => s.waterGlasses > 0 || s.totals.calories > 0).toList();
  final waterAvg = waterDays.isEmpty
      ? 0.0
      : roundTo(waterDays.fold<int>(0, (a, s) => a + s.waterGlasses) / waterDays.length, 1);

  final ws = weights.where((w) => inRange(w.date) && w.weightKg > 0).toList()..sort((a, b) => a.date.compareTo(b.date));
  List<WeightPoint> weightPoints;
  if (period == InsightPeriod.year) {
    final groups = <String, List<double>>{};
    for (final w in ws) {
      groups.putIfAbsent(monthKey(w.date), () => []).add(w.weightKg);
    }
    weightPoints = groups.entries
        .map((e) => WeightPoint('${e.key}-01', roundTo(e.value.reduce((a, b) => a + b) / e.value.length, 1)))
        .toList();
  } else {
    weightPoints = ws.map((w) => WeightPoint(w.date, roundTo(w.weightKg, 1))).toList();
  }
  final startKg = ws.isEmpty ? null : roundTo(ws.first.weightKg, 1);
  final latestKg = ws.isEmpty ? null : roundTo(ws.last.weightKg, 1);

  return Insights(
    period: period,
    startDate: range.start,
    endDate: range.end,
    caloriePoints: points,
    averageDailyCalories: daysLogged == 0 ? 0 : (kcalSum / daysLogged).round(),
    calorieTarget: calorieTarget,
    daysLogged: daysLogged,
    daysOnTarget: daysOnTarget,
    weightPoints: weightPoints,
    startKg: startKg,
    latestKg: latestKg,
    changeKg: startKg != null && latestKg != null ? roundTo(latestKg - startKg, 1) : null,
    proteinG: avg(p),
    carbsG: avg(c),
    fatG: avg(f),
    proteinPct: pct[0],
    carbsPct: pct[1],
    fatPct: pct[2],
    averageWaterGlasses: waterAvg,
  );
}
