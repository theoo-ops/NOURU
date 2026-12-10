
import '../core/formatters.dart';
import 'food_item.dart';
import 'nutrition_goal.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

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
    this.dateKey,
    this.servingUnit,
    this.source,
    this.foodRefId,
    this.nutrientsSnapshot,
  });

  final String id;
  final FoodItem food;
  final MealType type;
  final DateTime loggedAt;
  final double servings;

  /// Exact nutrient values stored in Firestore for this entry.
  /// These values represent the entire logged quantity, not one serving.
  final backend.Nutrients? nutrientsSnapshot;

  /// Local calendar date (YYYY-MM-DD) this entry belongs to.
  final String? dateKey;

  /// Exact serving unit stored on the log.
  final String? servingUnit;

  /// Firestore source ('pinoy', 'custom', 'usda', 'recipe').
  final String? source;

  /// Document ID in foods/ or users/{uid}/customFoods/.
  final String? foodRefId;

  String get effectiveSource => source ?? food.source;

  String get effectiveServingUnit =>
      (servingUnit != null && servingUnit!.isNotEmpty)
          ? servingUnit!
          : food.servingLabel;

  DateTime get calendarDate {
    if (dateKey != null && dateKey!.length == 10) {
      final parsed = DateTime.tryParse(dateKey!);
      if (parsed != null) {
        return DateTime(parsed.year, parsed.month, parsed.day);
      }
    }
    return Formatters.dateOnly(loggedAt);
  }

  double get calories =>
      nutrientsSnapshot?.calories ?? food.calories * servings;

  NutritionTotals get totals {
    final snapshot = nutrientsSnapshot;

    if (snapshot != null) {
      return NutritionTotals(
        calories: snapshot.calories,
        protein: snapshot.protein,
        carbs: snapshot.carbs,
        fat: snapshot.fat,
      );
    }

    return NutritionTotals(
      calories: food.calories * servings,
      protein: food.protein * servings,
      carbs: food.carbs * servings,
      fat: food.fat * servings,
    );
  }

  /// "1 plate" or "1.5 × 1 plate".
  String get servingText => servings == 1
      ? effectiveServingUnit
      : '${Formatters.decimal(servings, maxDigits: 2)} × $effectiveServingUnit';

  MealEntry copyWith({
    String? id,
    FoodItem? food,
    MealType? type,
    DateTime? loggedAt,
    double? servings,
    String? dateKey,
    String? servingUnit,
    String? source,
    String? foodRefId,
    backend.Nutrients? nutrientsSnapshot,
  }) {
    return MealEntry(
      id: id ?? this.id,
      food: food ?? this.food,
      type: type ?? this.type,
      loggedAt: loggedAt ?? this.loggedAt,
      servings: servings ?? this.servings,
      dateKey: dateKey ?? this.dateKey,
      servingUnit: servingUnit ?? this.servingUnit,
      source: source ?? this.source,
      foodRefId: foodRefId ?? this.foodRefId,
      nutrientsSnapshot: nutrientsSnapshot ?? this.nutrientsSnapshot,
    );
  }
}
