/// Unified food shapes shared by the Pinoy catalog, USDA results and recipes.
library;

import 'nutrients.dart';

enum FoodSource { pinoy, usda, custom, recipe }

FoodSource foodSourceFrom(Object? v) =>
    FoodSource.values.firstWhere((s) => s.name == v, orElse: () => FoodSource.custom);

/// A serving option. [grams] is null when the weight is unknown (e.g. recipes).
class ServingSize {
  const ServingSize({required this.label, this.grams});

  final String label;
  final double? grams;

  factory ServingSize.fromMap(Object? m) {
    if (m is! Map) return const ServingSize(label: '1 serving');
    final g = m['grams'];
    return ServingSize(
      label: (m['label'] as String?) ?? '1 serving',
      grams: g is num && g > 0 ? g.toDouble() : null,
    );
  }

  Map<String, Object?> toMap() => {'label': label, 'grams': grams};

  @override
  bool operator ==(Object other) => other is ServingSize && other.label == label && other.grams == grams;

  @override
  int get hashCode => Object.hash(label, grams);

  @override
  String toString() => 'ServingSize($label, $grams g)';
}

/// Lightweight row for search results.
class FoodSearchItem {
  const FoodSearchItem({
    required this.source,
    required this.refId,
    required this.name,
    required this.serving,
    required this.nutrients,
    this.subtitle,
    this.imageId,
  });

  final FoodSource source;
  final String refId;
  final String name;
  final String? subtitle;
  final ServingSize serving;

  /// Nutrients for [serving].
  final Nutrients nutrients;
  final String? imageId;
}

/// Full detail for the Food details screen.
class NormalizedFood {
  const NormalizedFood({
    required this.source,
    required this.refId,
    required this.name,
    required this.servingSizes,
    required this.nutrientsPerServing,
    this.defaultServingIndex = 0,
    this.subtitle,
    this.category,
    this.nutrientsPer100g,
    this.ingredients = const [],
    this.imageId,
    this.missingNutrients = const [],
  });

  final FoodSource source;
  final String refId;
  final String name;
  final String? subtitle;
  final String? category;
  final List<ServingSize> servingSizes;
  final int defaultServingIndex;

  /// Nutrients for servingSizes[defaultServingIndex].
  final Nutrients nutrientsPerServing;
  final Nutrients? nutrientsPer100g;
  final List<String> ingredients;
  final String? imageId;

  /// Nutrients the source did not report (shown as 0).
  final List<String> missingNutrients;

  ServingSize get defaultServing => servingSizes[defaultServingIndex];

  /// Nutrients for [quantity] x [serving]. Uses per-100 g data when the
  /// serving weight is known, otherwise scales the default serving.
  Nutrients nutrientsFor(ServingSize serving, double quantity) {
    final grams = serving.grams;
    final defaultGrams = defaultServing.grams;
    Nutrients base;
    if (grams != null && nutrientsPer100g != null) {
      base = nutrientsPer100g!.scale(grams / 100);
    } else if (grams != null && defaultGrams != null && defaultGrams > 0) {
      base = nutrientsPerServing.scale(grams / defaultGrams);
    } else {
      base = nutrientsPerServing;
    }
    return base.scale(quantity).rounded();
  }

  FoodSearchItem toSearchItem() => FoodSearchItem(
        source: source,
        refId: refId,
        name: name,
        subtitle: subtitle,
        serving: defaultServing,
        nutrients: nutrientsPerServing,
        imageId: imageId,
      );

  Map<String, Object?> toJson() => {
        'source': source.name,
        'refId': refId,
        'name': name,
        'subtitle': subtitle,
        'category': category,
        'servingSizes': servingSizes.map((s) => s.toMap()).toList(),
        'defaultServingIndex': defaultServingIndex,
        'nutrientsPerServing': nutrientsPerServing.toMap(),
        'nutrientsPer100g': nutrientsPer100g?.toMap(),
        'ingredients': ingredients,
        'imageId': imageId,
        'missingNutrients': missingNutrients,
      };

  factory NormalizedFood.fromJson(Map<String, Object?> j) {
    final sizes = (j['servingSizes'] as List? ?? []).map(ServingSize.fromMap).toList();
    final safeSizes = sizes.isEmpty ? const [ServingSize(label: '1 serving')] : sizes;
    final idx = j['defaultServingIndex'];
    return NormalizedFood(
      source: foodSourceFrom(j['source']),
      refId: '${j['refId']}',
      name: (j['name'] as String?) ?? 'Food',
      subtitle: j['subtitle'] as String?,
      category: j['category'] as String?,
      servingSizes: safeSizes,
      defaultServingIndex: idx is int && idx >= 0 && idx < safeSizes.length ? idx : 0,
      nutrientsPerServing: Nutrients.fromMap(j['nutrientsPerServing']),
      nutrientsPer100g: j['nutrientsPer100g'] == null ? null : Nutrients.fromMap(j['nutrientsPer100g']),
      ingredients: (j['ingredients'] as List? ?? []).whereType<String>().toList(),
      imageId: j['imageId'] as String?,
      missingNutrients: (j['missingNutrients'] as List? ?? []).whereType<String>().toList(),
    );
  }
}
