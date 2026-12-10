import 'package:flutter/foundation.dart';

import '../core/formatters.dart';
import '../core/validators.dart';
import '../models/food_item.dart';
import '../models/meal_entry.dart';

/// Filter chips on the Pinoy Food Database.
enum FoodDbFilter {
  all('All dishes'),
  highProtein('High protein'),
  lowCalorie('Low calorie');

  const FoodDbFilter(this.label);

  final String label;

  bool accepts(FoodItem food) => switch (this) {
        FoodDbFilter.all => true,
        FoodDbFilter.highProtein => food.isHighProtein,
        FoodDbFilter.lowCalorie => food.isLowCalorie,
      };
}

/// UI filter state shared between screens: the meal diary's date and meal
/// chip, and the food database's search text and chip.
class FoodFilterProvider extends ChangeNotifier {
  FoodFilterProvider({DateTime? today})
      : _diaryDate = Formatters.dateOnly(today ?? DateTime.now());

  // Meal diary
  String? _userId;
  MealType? _mealFilter; // null = "All"
  DateTime _diaryDate;

  // Food database
  String _dbQuery = '';
  FoodDbFilter _dbFilter = FoodDbFilter.all;
  bool _disposed = false;

  MealType? get mealFilter => _mealFilter;
  DateTime get diaryDate => _diaryDate;
  String get dbQuery => _dbQuery;
  FoodDbFilter get dbFilter => _dbFilter;

  /// The diary cannot move past today.
  bool get canGoForward =>
      _diaryDate.isBefore(Formatters.dateOnly(DateTime.now()));

DateTime get earliestDiaryDate {
  final today = Formatters.dateOnly(DateTime.now());
  return DateTime(today.year, today.month, today.day - 365);
}
  /// Resets filters whenever the signed-in user changes or signs out.
  void syncUser(String? uid) {
    if (_userId == uid) return;
    _userId = uid;
    final today = Formatters.dateOnly(DateTime.now());
    final changed = _mealFilter != null ||
        _diaryDate != today ||
        _dbQuery.isNotEmpty ||
        _dbFilter != FoodDbFilter.all;
    if (!changed) return;

    _mealFilter = null;
    _diaryDate = today;
    _dbQuery = '';
    _dbFilter = FoodDbFilter.all;
    Future<void>.microtask(() {
      if (!_disposed) notifyListeners();
    });
  }

  void setMealFilter(MealType? type) {
    if (type == _mealFilter) return;
    _mealFilter = type;
    notifyListeners();
  }

 void previousDay() {
   final previous = DateTime(
     _diaryDate.year,
     _diaryDate.month,
     _diaryDate.day - 1,
   );

   if (previous.isBefore(earliestDiaryDate)) return;

   _diaryDate = previous;
   notifyListeners();
 }

  void nextDay() {
    if (!canGoForward) return;
    _diaryDate = DateTime(_diaryDate.year, _diaryDate.month, _diaryDate.day + 1);
    notifyListeners();
  }

  /// Jumps directly to [date] (clamped so it never passes today).
  void setDiaryDate(DateTime date) {
    final today = Formatters.dateOnly(DateTime.now());
    final candidate = Formatters.dateOnly(date);
    final next = candidate.isAfter(today) ? today : candidate;
    if (next == _diaryDate) return;
    _diaryDate = next;
    notifyListeners();
  }

  /// Resets the diary to today with the "All" chip.
  void showToday() {
    _diaryDate = Formatters.dateOnly(DateTime.now());
    _mealFilter = null;
    notifyListeners();
  }

  /// Stores the trimmed, lower-cased query.
  void setDbQuery(String raw) {
    final query = Validators.normalizeQuery(raw);
    if (query == _dbQuery) return;
    _dbQuery = query;
    notifyListeners();
  }

  void setDbFilter(FoodDbFilter filter) {
    if (filter == _dbFilter) return;
    _dbFilter = filter;
    notifyListeners();
  }

  List<FoodItem> filterFoods(List<FoodItem> foods) => foods
      .where((f) => f.matches(_dbQuery) && _dbFilter.accepts(f))
      .toList();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
