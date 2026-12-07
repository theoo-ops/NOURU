import '../core/formatters.dart';
import 'food_item.dart';
import 'nutrition_goal.dart';

enum MealType {
  breakfast('Breakfast'),
  lunch('Lunch'),
  dinner('Dinner'),
  snack('Snack');

  const MealType(this.label);

  final String label;

  /// Parses a route query value such as "snack". Returns null if unknown.
  static MealType? tryParse(String? value) {
    for (final type in MealType.values) {
      if (type.name == value) return type;
    }
    return null;
  }

  /// Best guess for a meal logged at [time].
  static MealType forTime(DateTime time) {
    final minutes = time.hour * 60 + time.minute;
    if (minutes < 10 * 60 + 30) return MealType.breakfast;
    if (minutes < 15 * 60) return MealType.lunch;
    if (minutes < 17 * 60 + 30) return MealType.snack;
    return MealType.dinner;
  }
}

/// One food logged in the meal diary.
class MealEntry {
  const MealEntry({
    required this.id,
    required this.food,
    required this.type,
    required this.loggedAt,
    this.servings = 1,
  });

  final String id;
  final FoodItem food;
  final MealType type;
  final DateTime loggedAt;
  final double servings;

  double get calories => food.calories * servings;

  NutritionTotals get totals => NutritionTotals(
        calories: food.calories * servings,
        protein: food.protein * servings,
        carbs: food.carbs * servings,
        fat: food.fat * servings,
      );

  /// "1 plate" or "1.5 × 1 plate".
  String get servingText => servings == 1
      ? food.servingLabel
      : '${Formatters.decimal(servings)} × ${food.servingLabel}';
}
