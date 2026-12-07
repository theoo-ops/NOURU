/// User-created food document under `users/{uid}/customFoods/{id}`.
library;

import 'food.dart';
import 'nutrients.dart';

class CustomFood {
  const CustomFood({
    this.id,
    required this.name,
    required this.servingLabel,
    required this.nutrientsPerServing,
    this.brand,
    this.category,
    this.servingGrams,
    this.searchKeywords = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String? id;
  final String name;
  final String? brand;
  final String? category;
  final String servingLabel;
  final double? servingGrams;
  final Nutrients nutrientsPerServing;
  final List<String> searchKeywords;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  ServingSize get servingSize =>
      ServingSize(label: servingLabel, grams: servingGrams);

  NormalizedFood toNormalizedFood() {
    final g = servingGrams;
    final perServing = nutrientsPerServing.rounded();
    final subParts = <String>[
      if (brand != null && brand!.trim().isNotEmpty) brand!.trim(),
      if (category != null && category!.trim().isNotEmpty) category!.trim(),
    ];
    return NormalizedFood(
      source: FoodSource.custom,
      refId: id ?? '',
      name: name,
      subtitle: subParts.isEmpty ? 'Custom food' : subParts.join(' · '),
      category: (category != null && category!.trim().isNotEmpty)
          ? category!.trim()
          : 'Custom',
      servingSizes: [servingSize],
      defaultServingIndex: 0,
      nutrientsPerServing: perServing,
      nutrientsPer100g: g != null && g > 0 ? perServing.scale(100 / g).rounded() : null,
    );
  }

  FoodSearchItem toSearchItem() => toNormalizedFood().toSearchItem();

  /// Firestore payload without `createdAt` / `updatedAt` (services inject serverTimestamp).
  Map<String, Object?> toMap({required List<String> keywords}) => {
        'name': name.trim(),
        'brand': _cleanOptional(brand),
        'category': _cleanOptional(category),
        'servingLabel': servingLabel.trim(),
        'servingGrams': servingGrams,
        'nutrientsPerServing': nutrientsPerServing.rounded().toMap(),
        'searchKeywords': keywords,
      };

  factory CustomFood.fromMap(String id, Map<String, dynamic> m) {
    final g = m['servingGrams'];
    final created = m['createdAt'];
    final updated = m['updatedAt'];
    return CustomFood(
      id: id,
      name: (m['name'] as String?) ?? '',
      brand: m['brand'] as String?,
      category: m['category'] as String?,
      servingLabel: (m['servingLabel'] as String?) ?? '1 serving',
      servingGrams: g is num && g > 0 ? g.toDouble() : null,
      nutrientsPerServing: Nutrients.fromMap(m['nutrientsPerServing']),
      searchKeywords: (m['searchKeywords'] as List? ?? []).whereType<String>().toList(),
      createdAt: created == null ? null : (created as dynamic).toDate() as DateTime,
      updatedAt: updated == null ? null : (updated as dynamic).toDate() as DateTime,
    );
  }

  CustomFood copyWith({
    String? id,
    String? name,
    String? brand,
    String? category,
    String? servingLabel,
    double? servingGrams,
    bool clearServingGrams = false,
    Nutrients? nutrientsPerServing,
    List<String>? searchKeywords,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CustomFood(
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      category: category ?? this.category,
      servingLabel: servingLabel ?? this.servingLabel,
      servingGrams: clearServingGrams ? null : (servingGrams ?? this.servingGrams),
      nutrientsPerServing: nutrientsPerServing ?? this.nutrientsPerServing,
      searchKeywords: searchKeywords ?? this.searchKeywords,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static String? _cleanOptional(String? v) {
    final trimmed = v?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
