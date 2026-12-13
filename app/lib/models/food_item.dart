/// One serving choice for a food (e.g. "1 cup", 150 g).
class FoodServingOption {
  const FoodServingOption({required this.label, this.grams});

  final String label;
  final double? grams;

  String get displayLabel =>
      grams != null && grams! > 0 ? '$label (${grams!.round()} g)' : label;

  @override
  bool operator ==(Object other) =>
      other is FoodServingOption && other.label == label && other.grams == grams;

  @override
  int get hashCode => Object.hash(label, grams);
}

/// A dish in the Food Database (Pinoy catalog, custom food, USDA, or recipe).
/// Nutrients are per default serving.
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
    this.source = 'pinoy',
    this.fiber = 0,
    this.sugar = 0,
    this.sodium = 0,
    this.servingOptions = const [],
  });

  final String id;
  final String name;

  /// Firestore source name: 'pinoy', 'custom', 'usda', or 'recipe'.
  final String source;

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
  final double fiber; // g
  final double sugar; // g
  final double sodium; // mg

  final String ingredients;
  final String imagePath;

  /// Available serving choices (when loaded from Firestore `foods/`).
  final List<FoodServingOption> servingOptions;

  List<FoodServingOption> get effectiveServingOptions =>
      servingOptions.isNotEmpty
          ? servingOptions
          : [
              FoodServingOption(
                label: servingLabel,
                grams: servingGrams > 0 ? servingGrams.toDouble() : null,
              ),
            ];

  bool get isCustom => source == 'custom';
  bool get isHighProtein => protein >= 20;
  bool get isLowCalorie => calories <= 250;

  /// "1 bowl · 250 g" (omits grams if unknown).
  String get servingDetail =>
      servingGrams > 0 ? '$servingLabel · $servingGrams g' : servingLabel;

  /// "1 plate (300 g)" (omits grams if unknown).
  String get servingSize =>
      servingGrams > 0 ? '$servingLabel ($servingGrams g)' : servingLabel;

  /// Scales default serving nutrients to [option] (by grams when known) x [quantity].
  double scaleFactorFor(FoodServingOption? option, double quantity) {
    if (option == null) return quantity;
    final optGrams = option.grams;
    if (optGrams != null && optGrams > 0 && servingGrams > 0) {
      return (optGrams / servingGrams) * quantity;
    }
    return quantity;
  }

  /// [normalizedQuery] must already be trimmed and lower-cased.
  bool matches(String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    return name.toLowerCase().contains(normalizedQuery) ||
        category.toLowerCase().contains(normalizedQuery) ||
        description.toLowerCase().contains(normalizedQuery) ||
        ingredients.toLowerCase().contains(normalizedQuery);
  }
}
