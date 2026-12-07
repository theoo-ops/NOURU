import 'package:flutter/foundation.dart';

import '../core/formatters.dart';
import '../data/mock_data.dart';
import '../models/food_item.dart';
import '../models/meal_entry.dart';
import '../models/nutrition_goal.dart';

/// Holds the meal diary in memory and today's calorie/macro totals.
class DailyLogProvider extends ChangeNotifier {
  DailyLogProvider({DateTime? now})
      : _entries = MockData.initialEntries(now ?? DateTime.now());

  final List<MealEntry> _entries;
  NutritionTotals _addedToday = NutritionTotals.zero;
  int _nextId = 0;

  /// What Today shows: the design's starting values plus anything added.
  NutritionTotals get todayTotals => MockData.startingTotals + _addedToday;

  /// Entries logged on [day], optionally only one meal type, oldest first.
  List<MealEntry> entriesOn(DateTime day, {MealType? type}) {
    final result = _entries
        .where((e) => Formatters.isSameDay(e.loggedAt, day))
        .where((e) => type == null || e.type == type)
        .toList()
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    return result;
  }

  /// Adds [food] to today's log. Without a [type], the meal is guessed
  /// from the current time.
  MealEntry addFood(FoodItem food, {MealType? type, double servings = 1}) {
    final now = DateTime.now();
    final entry = MealEntry(
      id: 'added-${_nextId++}',
      food: food,
      type: type ?? MealType.forTime(now),
      loggedAt: now,
      servings: servings,
    );
    _entries.add(entry);
    _addedToday = _addedToday + entry.totals;
    notifyListeners();
    return entry;
  }
}
