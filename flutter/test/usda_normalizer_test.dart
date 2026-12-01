import 'package:flutter_test/flutter_test.dart';

import '../lib/nouru_backend/logic/usda_normalizer.dart';
import '../lib/nouru_backend/models/nutrients.dart';

final searchRice = <String, dynamic>{
  'fdcId': 168878,
  'description': 'Rice, white, long-grain, regular, enriched, cooked',
  'dataType': 'SR Legacy',
  'foodCategory': 'Cereal Grains and Pasta',
  'foodNutrients': [
    {'nutrientId': 1008, 'nutrientNumber': '208', 'unitName': 'KCAL', 'value': 130},
    {'nutrientId': 1003, 'nutrientNumber': '203', 'unitName': 'G', 'value': 2.69},
    {'nutrientId': 1004, 'nutrientNumber': '204', 'unitName': 'G', 'value': 0.28},
    {'nutrientId': 1005, 'nutrientNumber': '205', 'unitName': 'G', 'value': 28.2},
    {'nutrientId': 1079, 'nutrientNumber': '291', 'unitName': 'G', 'value': 0.4},
    {'nutrientId': 2000, 'nutrientNumber': '269', 'unitName': 'G', 'value': 0.05},
    {'nutrientId': 1093, 'nutrientNumber': '307', 'unitName': 'MG', 'value': 1},
    {'nutrientId': 1087, 'nutrientNumber': '301', 'unitName': 'MG', 'value': 10},
  ],
};

final detailRice = <String, dynamic>{
  ...searchRice,
  'foodNutrients': [
    {'nutrient': {'id': 1008, 'number': '208', 'unitName': 'kcal'}, 'amount': 130},
    {'nutrient': {'id': 1003, 'number': '203', 'unitName': 'g'}, 'amount': 2.69},
    {'nutrient': {'id': 1004, 'number': '204', 'unitName': 'g'}, 'amount': 0.28},
    {'nutrient': {'id': 1005, 'number': '205', 'unitName': 'g'}, 'amount': 28.2},
    {'nutrient': {'id': 1079, 'number': '291', 'unitName': 'g'}, 'amount': 0.4},
    {'nutrient': {'id': 2000, 'number': '269', 'unitName': 'g'}, 'amount': 0.05},
    {'nutrient': {'id': 1093, 'number': '307', 'unitName': 'mg'}, 'amount': 1},
  ],
  'foodPortions': [
    {'amount': 1, 'modifier': 'cup', 'gramWeight': 158, 'measureUnit': {'name': 'undetermined'}},
    {'portionDescription': 'Quantity not specified', 'amount': 1, 'modifier': '', 'gramWeight': 200},
  ],
};

void main() {
  group('extractPer100g', () {
    test('reads search-result nutrients', () {
      final r = extractPer100g(searchRice['foodNutrients']);
      expect(r.nutrients, const Nutrients(calories: 130, protein: 2.69, fat: 0.28, carbs: 28.2, fiber: 0.4, sugar: 0.05, sodium: 1));
      expect(r.missing, isEmpty);
    });

    test('detail shape gives the same result', () {
      expect(extractPer100g(detailRice['foodNutrients']).nutrients, extractPer100g(searchRice['foodNutrients']).nutrients);
    });

    test('falls back to 2047 energy, 1050 carbs, 1063 sugars', () {
      final r = extractPer100g([
        {'nutrient': {'id': 2047, 'unitName': 'kcal'}, 'amount': 52},
        {'nutrient': {'id': 1050, 'unitName': 'g'}, 'amount': 13.8},
        {'nutrient': {'id': 1063, 'unitName': 'g'}, 'amount': 10.4},
      ]);
      expect(r.nutrients.calories, 52);
      expect(r.nutrients.carbs, 13.8);
      expect(r.nutrients.sugar, 10.4);
      expect(r.missing..sort(), ['fat', 'fiber', 'protein', 'sodium']);
    });

    test('converts kJ-only energy and mismatched units', () {
      expect(extractPer100g([{'nutrientId': 1062, 'unitName': 'kJ', 'value': 418.4}]).nutrients.calories.round(), 100);
      final r = extractPer100g([
        {'nutrientId': 1093, 'unitName': 'G', 'value': 0.5},
        {'nutrientId': 1003, 'unitName': 'MG', 'value': 2500},
      ]);
      expect(r.nutrients.sodium, 500);
      expect(r.nutrients.protein, 2.5);
    });

    test('prefers the primary id and ignores bad values', () {
      final r = extractPer100g([
        {'nutrientId': 2047, 'unitName': 'KCAL', 'value': 999},
        {'nutrientId': 1008, 'unitName': 'KCAL', 'value': 120},
        {'nutrientId': 1003, 'unitName': 'G', 'value': double.nan},
        {'nutrientId': 1004, 'unitName': 'G', 'value': -3},
      ]);
      expect(r.nutrients.calories, 120);
      expect(r.nutrients.protein, 0);
      expect(r.nutrients.fat, 0);
    });

    test('missing list: everything missing for null input', () {
      expect(extractPer100g(null).missing.length, 7);
    });
  });

  group('normalizeUsdaFood', () {
    test('servings and scaling to the default portion', () {
      final f = normalizeUsdaFood(detailRice);
      expect(f.refId, '168878');
      expect(f.subtitle, 'Cereal Grains and Pasta');
      expect(f.servingSizes.map((s) => s.label).toList(), ['1 cup (158 g)', '1 (200 g)', '100 g']);
      expect(f.nutrientsPerServing.calories, 205);
      expect(f.nutrientsPerServing.carbs, 44.6);
      expect(f.nutrientsPer100g!.calories, 130);
    });

    test('branded: label serving, brand, ingredients, title case', () {
      final f = normalizeUsdaFood({
        'fdcId': 2001234,
        'description': 'CHICKEN ADOBO WITH RICE',
        'dataType': 'Branded',
        'brandOwner': 'SAMPLE FOODS INC.',
        'servingSize': 283,
        'servingSizeUnit': 'GRM',
        'householdServingFullText': '1 tray',
        'ingredients': 'COOKED RICE, CHICKEN, SOY SAUCE (WATER, SOYBEANS, SALT), VINEGAR, GARLIC.',
        'foodNutrients': [
          {'nutrientId': 1008, 'unitName': 'KCAL', 'value': 150},
          {'nutrientId': 1003, 'unitName': 'G', 'value': 8},
        ],
      });
      expect(f.name, 'Chicken Adobo With Rice');
      expect(f.subtitle, 'Sample Foods Inc.');
      expect(f.servingSizes.first.label, '1 tray (283 g)');
      expect(f.nutrientsPerServing.calories, 425);
      expect(f.ingredients, ['Cooked Rice', 'Chicken', 'Soy Sauce (Water, Soybeans, Salt)', 'Vinegar', 'Garlic']);
      expect(f.missingNutrients, contains('sodium'));
    });

    test('defaults to 100 g and rejects records without fdcId', () {
      expect(normalizeUsdaFood({'fdcId': 1, 'description': 'Mystery'}).servingSizes.single.label, '100 g');
      expect(() => normalizeUsdaFood({}), throwsFormatException);
    });

    test('nutrientsFor scales by grams and quantity', () {
      final f = normalizeUsdaFood(detailRice);
      expect(f.nutrientsFor(f.servingSizes[2], 2).calories, 260); // 2 x 100 g
    });
  });

  test('text helpers', () {
    expect(prettifyDescription('Rice, white, cooked'), 'Rice, white, cooked');
    expect(splitIngredients('water, sugar (cane, beet), salt'), ['water', 'sugar (cane, beet)', 'salt']);
  });
}
