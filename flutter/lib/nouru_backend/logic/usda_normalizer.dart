/// Normalizes USDA FoodData Central (FDC) JSON into [NormalizedFood].
///
/// FDC nutrients come in two shapes:
///   search results: {nutrientId, nutrientNumber, unitName, value}
///   food details:   {nutrient: {id, number, unitName}, amount}
/// Values are per 100 g (or 100 ml) for every data type, so we normalize to
/// per-100 g and scale to servings.
///
/// Target nutrients (with fallbacks for data types missing the primary id):
///   Energy kcal 1008 (-> 2047/2048 Atwater kcal -> 1062 kJ / 4.184)
///   Protein 1003, Total fat 1004, Carbohydrate 1005 (-> 1050),
///   Fiber 1079, Total sugars 2000 (-> 1063), Sodium 1093.
library;

import '../models/food.dart';
import '../models/nutrients.dart';

class _Spec {
  const _Spec(this.ids, this.numbers, this.unit);
  final List<int> ids;
  final List<String> numbers; // legacy SR nutrient numbers (search results)
  final String unit; // kcal | g | mg
}

const _specs = <String, _Spec>{
  'calories': _Spec([1008, 2047, 2048], ['208', '957', '958'], 'kcal'),
  'protein': _Spec([1003], ['203'], 'g'),
  'fat': _Spec([1004], ['204'], 'g'),
  'carbs': _Spec([1005, 1050], ['205', '205.2'], 'g'),
  'fiber': _Spec([1079], ['291'], 'g'),
  'sugar': _Spec([2000, 1063], ['269', '269.3'], 'g'),
  'sodium': _Spec([1093], ['307'], 'mg'),
};

const _energyKjId = 1062;
const _energyKjNumber = '268';
const _kjPerKcal = 4.184;

class _Flat {
  _Flat(this.id, this.number, this.unit, this.value);
  final int? id;
  final String? number;
  final String unit;
  final double value;
}

_Flat? _flatten(Object? raw) {
  if (raw is! Map) return null;
  final nested = raw['nutrient'];
  if (nested is Map) {
    final v = raw['amount'];
    if (v is! num || v.isNaN || v.isInfinite) return null;
    return _Flat((nested['id'] as num?)?.toInt(), nested['number']?.toString(),
        '${nested['unitName'] ?? ''}'.toLowerCase(), v.toDouble());
  }
  final v = raw['value'];
  if (v is! num || v.isNaN || v.isInfinite) return null;
  return _Flat((raw['nutrientId'] as num?)?.toInt(), raw['nutrientNumber']?.toString(),
      '${raw['unitName'] ?? ''}'.toLowerCase(), v.toDouble());
}

double _convert(double value, String fromUnit, String to) {
  final u = fromUnit.replaceAll('µ', 'u');
  switch (to) {
    case 'kcal':
      return u == 'kj' ? value / _kjPerKcal : value;
    case 'g':
      if (u == 'mg') return value / 1000;
      if (u == 'ug') return value / 1000000;
      return value;
    default: // mg
      if (u == 'g') return value * 1000;
      if (u == 'ug') return value / 1000;
      return value;
  }
}

class Per100g {
  const Per100g(this.nutrients, this.missing);
  final Nutrients nutrients;
  final List<String> missing;
}

/// Extracts the seven NOURU nutrients (per 100 g) from an FDC foodNutrients list.
Per100g extractPer100g(Object? foodNutrients) {
  final flat = (foodNutrients is List ? foodNutrients : const []).map(_flatten).whereType<_Flat>().toList();
  final values = <String, double>{};
  final missing = <String>[];

  for (final key in Nutrients.keys) {
    final spec = _specs[key]!;
    _Flat? found;
    for (final id in spec.ids) {
      found = flat.where((f) => f.id == id).firstOrNull;
      if (found != null) break;
    }
    if (found == null) {
      for (final n in spec.numbers) {
        found = flat.where((f) => f.number == n).firstOrNull;
        if (found != null) break;
      }
    }
    if (found == null && key == 'calories') {
      found = flat.where((f) => f.id == _energyKjId || f.number == _energyKjNumber).firstOrNull;
      if (found != null && found.unit.isEmpty) found = _Flat(found.id, found.number, 'kj', found.value);
    }
    if (found != null) {
      final v = _convert(found.value, found.unit, spec.unit);
      values[key] = v > 0 ? v : 0;
    } else {
      missing.add(key);
    }
  }
  return Per100g(Nutrients.fromMap(values), missing);
}

// ---------- text helpers ----------

/// "CHICKEN ADOBO, FROZEN" -> "Chicken Adobo, Frozen"; mixed case is left alone.
String prettifyDescription(String? text) {
  final t = (text ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
  if (t.isEmpty) return 'Unnamed food';
  if (t != t.toUpperCase()) return t;
  return t.toLowerCase().replaceAllMapped(
        RegExp(r'(^|[\s,(/-])([a-z])'),
        (m) => '${m[1]}${m[2]!.toUpperCase()}',
      );
}

/// Splits an ingredient label on top-level commas (ignores commas in parentheses).
List<String> splitIngredients(String? text) {
  if (text == null || text.isEmpty) return const [];
  final out = <String>[];
  var depth = 0;
  final current = StringBuffer();
  for (final ch in text.split('')) {
    if (ch == '(' || ch == '[') depth++;
    if ((ch == ')' || ch == ']') && depth > 0) depth--;
    if (ch == ',' && depth == 0) {
      out.add(current.toString());
      current.clear();
    } else {
      current.write(ch);
    }
  }
  out.add(current.toString());
  return out
      .map((s) => s.trim().replaceAll(RegExp(r'\.$'), ''))
      .where((s) => s.isNotEmpty)
      .map(prettifyDescription)
      .take(60)
      .toList();
}

// ---------- servings ----------

const _gramUnits = {'g', 'grm', 'gram', 'grams'};
const _mlUnits = {'ml', 'mlt', 'milliliter', 'milliliters'};

String _fmt(double v, int dp) {
  final r = roundTo(v, dp);
  return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
}

String _portionLabel(Map p, double grams) {
  final desc = '${p['portionDescription'] ?? ''}'.trim();
  String base;
  if (desc.isNotEmpty && !RegExp('quantity not specified', caseSensitive: false).hasMatch(desc)) {
    base = desc;
  } else {
    final mu = p['measureUnit'];
    final unitName = mu is Map ? '${mu['name'] ?? ''}' : '';
    final unit = unitName.isNotEmpty && unitName != 'undetermined' ? unitName : '';
    final amount = p['amount'] is num ? _fmt((p['amount'] as num).toDouble(), 2) : '1';
    base = [amount, unit, '${p['modifier'] ?? ''}'].map((s) => s.trim()).where((s) => s.isNotEmpty).join(' ');
  }
  return '$base (${_fmt(grams, 0)} g)';
}

/// Serving options ("100 g" always present); the first is the default.
List<ServingSize> buildServings(Map<String, dynamic> raw) {
  final servings = <ServingSize>[];
  final seen = <String>{};
  void push(ServingSize s) {
    final key = s.label.toLowerCase();
    if (s.grams != null && s.grams! > 0 && seen.add(key)) servings.add(s);
  }

  final unit = '${raw['servingSizeUnit'] ?? ''}'.toLowerCase();
  final size = raw['servingSize'];
  if (size is num && size > 0 && (_gramUnits.contains(unit) || _mlUnits.contains(unit))) {
    final s = roundTo(size.toDouble(), 1);
    final suffix = _mlUnits.contains(unit) ? 'ml' : 'g';
    final hh = '${raw['householdServingFullText'] ?? ''}'.trim();
    push(ServingSize(label: hh.isNotEmpty ? '$hh (${_fmt(s, 1)} $suffix)' : '${_fmt(s, 1)} $suffix', grams: s));
  }

  for (final p in (raw['foodPortions'] is List ? raw['foodPortions'] as List : const [])) {
    if (p is Map && p['gramWeight'] is num && (p['gramWeight'] as num) > 0) {
      final g = (p['gramWeight'] as num).toDouble();
      push(ServingSize(label: _portionLabel(p, g), grams: roundTo(g, 1)));
    }
  }

  push(const ServingSize(label: '100 g', grams: 100));
  return servings;
}

String? _category(Map<String, dynamic> raw) {
  final c = raw['foodCategory'];
  if (c is String) return c.isEmpty ? null : c;
  if (c is Map) return c['description'] as String?;
  return null;
}

String? _subtitle(Map<String, dynamic> raw) {
  final brand = (raw['brandName'] as String?)?.trim().isNotEmpty == true ? raw['brandName'] : raw['brandOwner'];
  if (brand is String && brand.trim().isNotEmpty) return prettifyDescription(brand);
  return _category(raw) ?? (raw['dataType'] != null ? 'USDA ${raw['dataType']}' : null);
}

/// Full normalization of one FDC record. Throws [FormatException] without an fdcId.
NormalizedFood normalizeUsdaFood(Map<String, dynamic> raw) {
  final fdcId = raw['fdcId'];
  if (fdcId is! num) throw const FormatException('FDC record has no fdcId');

  final per100 = extractPer100g(raw['foodNutrients']);
  final servings = buildServings(raw);
  final grams = servings.first.grams ?? 100;

  var ingredients = splitIngredients(raw['ingredients'] as String?);
  final inputFoods = raw['inputFoods'];
  if (ingredients.isEmpty && inputFoods is List && inputFoods.isNotEmpty) {
    ingredients = inputFoods
        .whereType<Map>()
        .map((f) => prettifyDescription((f['ingredientDescription'] ?? f['foodDescription']) as String?))
        .where((s) => s != 'Unnamed food')
        .toList();
  }

  return NormalizedFood(
    source: FoodSource.usda,
    refId: fdcId.toInt().toString(),
    name: prettifyDescription(raw['description'] as String?),
    subtitle: _subtitle(raw),
    category: _category(raw),
    servingSizes: servings,
    defaultServingIndex: 0,
    nutrientsPerServing: per100.nutrients.scale(grams / 100).rounded(),
    nutrientsPer100g: per100.nutrients.rounded(),
    ingredients: ingredients,
    missingNutrients: per100.missing,
  );
}

/// Search-row version (default serving only).
FoodSearchItem normalizeUsdaSearchItem(Map<String, dynamic> raw) => normalizeUsdaFood(raw).toSearchItem();
