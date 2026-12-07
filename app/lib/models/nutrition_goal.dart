/// Calories and macros eaten (or to be eaten). Grams may be fractional
/// when a food is logged with e.g. 1.5 servings.
class NutritionTotals {
  const NutritionTotals({
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  static const NutritionTotals zero = NutritionTotals();

  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  NutritionTotals operator +(NutritionTotals other) => NutritionTotals(
        calories: calories + other.calories,
        protein: protein + other.protein,
        carbs: carbs + other.carbs,
        fat: fat + other.fat,
      );
}

/// The user's daily targets.
class NutritionGoal {
  const NutritionGoal({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  static const NutritionGoal zero = NutritionGoal(
    calories: 0,
    protein: 0,
    carbs: 0,
    fat: 0,
  );

  bool get isUnset => calories <= 0;

  final int calories; // kcal
  final int protein; // g
  final int carbs; // g
  final int fat; // g

  static const int kcalPerGramProtein = 4;
  static const int kcalPerGramCarbs = 4;
  static const int kcalPerGramFat = 9;

  /// Share of the calorie budget that [grams] of a macro provides, in %.
  static int energyPercent(int grams, int kcalPerGram, int calories) {
    if (calories <= 0) return 0;
    return (grams * kcalPerGram * 100 / calories).round();
  }

  NutritionGoal copyWith({int? calories, int? protein, int? carbs, int? fat}) {
    return NutritionGoal(
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NutritionGoal &&
      other.calories == calories &&
      other.protein == protein &&
      other.carbs == carbs &&
      other.fat == fat;

  @override
  int get hashCode => Object.hash(calories, protein, carbs, fat);
}
