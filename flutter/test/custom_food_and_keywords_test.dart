import 'package:flutter_test/flutter_test.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart';

void main() {
  group('buildSearchKeywords', () {
    test('indexes accent-free prefixes and caps at maxKeywords', () {
      final kw = buildSearchKeywords(['Piña Colada Shake', 'Homemade']);
      expect(kw, containsAll(['pina', 'colada', 'shake', 'homemade', 'pi', 'pin', 'co', 'sh']));
      expect(kw.length, lessThanOrEqualTo(60));
    });

    test('preserves every whole word even for long names', () {
      final kw = buildSearchKeywords(
        ['Super Long Homemade Filipino Breakfast Special With Garlic Rice'],
        maxKeywords: 25,
      );
      expect(kw, containsAll(['super', 'long', 'homemade', 'filipino', 'breakfast', 'special', 'garlic', 'rice']));
      expect(kw.length, lessThanOrEqualTo(25));
    });
  });

  group('CustomFood', () {
    test('converts to NormalizedFood with per-100g nutrients when grams provided', () {
      const food = CustomFood(
        id: 'cf-1',
        name: 'Homemade Champorado',
        brand: 'Kitchen',
        category: 'Breakfast',
        servingLabel: '1 bowl',
        servingGrams: 250,
        nutrientsPerServing: Nutrients(calories: 320, protein: 8, carbs: 60, fat: 5),
      );

      final normalized = food.toNormalizedFood();
      expect(normalized.source, FoodSource.custom);
      expect(normalized.refId, 'cf-1');
      expect(normalized.defaultServing.label, '1 bowl');
      expect(normalized.defaultServing.grams, 250);
      expect(normalized.nutrientsPer100g?.calories, 128);

      final scaled = normalized.nutrientsFor(normalized.defaultServing, 1.5);
      expect(scaled.calories, 480);
      expect(scaled.protein, 12);
    });
  });
}
