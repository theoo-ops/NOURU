/// A dish in the (mock) Pinoy Food Database. Nutrients are per serving.
class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.servingLabel,
    required this.servingGrams,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.ingredients,
    required this.imagePath,
  });

  final String id;
  final String name;

  /// Shown as the small uppercase label on Food details.
  final String category;
  final String description;

  /// e.g. "1 plate", "1 bowl", "1 serving".
  final String servingLabel;
  final int servingGrams;

  final int calories;
  final int protein; // g
  final int carbs; // g
  final int fat; // g

  final String ingredients;
  final String imagePath;

  bool get isHighProtein => protein >= 20;
  bool get isLowCalorie => calories <= 250;

  /// "1 bowl · 250 g"
  String get servingDetail => '$servingLabel · $servingGrams g';

  /// "1 plate (300 g)"
  String get servingSize => '$servingLabel ($servingGrams g)';

  /// [normalizedQuery] must already be trimmed and lower-cased.
  bool matches(String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    return name.toLowerCase().contains(normalizedQuery) ||
        ingredients.toLowerCase().contains(normalizedQuery);
  }
}
