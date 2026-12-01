/// Daily summary aggregation used by FoodLogService.recomputeDay.
library;

import '../models/nutrients.dart';
import '../models/profile.dart';
import 'dates.dart';

class DayTotals {
  const DayTotals(this.totals, this.mealCount);
  final Nutrients totals;

  /// Distinct meal types with at least one entry (0..4).
  final int mealCount;
}

/// Sums the nutrientsSnapshot of every raw foodLogs map for one day.
/// Malformed snapshots count as 0 instead of breaking the total.
DayTotals aggregateDay(Iterable<Map<String, dynamic>> logs) {
  var totals = Nutrients.zero;
  final meals = <String>{};
  final valid = MealType.values.map((m) => m.name).toSet();
  for (final log in logs) {
    totals = totals + Nutrients.fromMap(log['nutrientsSnapshot']);
    final meal = log['mealType'];
    if (meal is String && valid.contains(meal)) meals.add(meal);
  }
  return DayTotals(totals.rounded(), meals.length);
}

/// Dates whose summary must be recomputed after a log write
/// (moving a log to another day affects both days).
List<String> affectedDates(String? before, String? after) =>
    {before, after}.where(isValidDateKey).cast<String>().toList();
