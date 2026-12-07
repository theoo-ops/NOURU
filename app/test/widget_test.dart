// Logic tests for the prototype (no widgets pumped, so no font loading).
// Named widget_test.dart so `flutter create .` does not add its default
// counter-app test, which would not compile against this app.

import 'package:flutter_test/flutter_test.dart';
import 'package:nouru_app/core/formatters.dart';
import 'package:nouru_app/core/validators.dart';
import 'package:nouru_app/data/mock_data.dart';
import 'package:nouru_app/models/meal_entry.dart';
import 'package:nouru_app/providers/daily_log_provider.dart';
import 'package:nouru_app/providers/food_filter_provider.dart';
import 'package:nouru_app/providers/hydration_provider.dart';

void main() {
  group('Validators.intInRange', () {
    String? check(String v) =>
        Validators.intInRange(v, min: 20, max: 300, label: 'Protein');

    test('rejects empty, non-numeric and out-of-range values', () {
      expect(check('  '), 'Protein is required.');
      expect(check('abc'), 'Enter a whole number.');
      expect(check('10'), isNotNull);
      expect(check('301'), isNotNull);
    });

    test('accepts trimmed values in range', () {
      expect(check(' 100 '), isNull);
      expect(check('20'), isNull);
      expect(check('300'), isNull);
    });
  });

  group('Formatters', () {
    test('number adds thousands separators', () {
      expect(Formatters.number(1240), '1,240');
      expect(Formatters.number(560), '560');
      expect(Formatters.number(1234567), '1,234,567');
    });

    test('decimal trims trailing zeros', () {
      expect(Formatters.decimal(1.5), '1.5');
      expect(Formatters.decimal(2.0), '2');
    });

    test('time uses 12-hour clock', () {
      expect(Formatters.time(DateTime(2026, 6, 15, 7, 30)), '7:30 AM');
      expect(Formatters.time(DateTime(2026, 6, 15, 12, 15)), '12:15 PM');
      expect(Formatters.time(DateTime(2026, 6, 15, 18, 30)), '6:30 PM');
    });
  });

  group('HydrationProvider', () {
    test('starts at 1.5 of 2 L', () {
      final h = HydrationProvider();
      expect(h.litres, 1.5);
      expect(h.goalLitres, 2);
    });

    test('tapping fills up to a glass, tapping the last filled one empties it', () {
      final h = HydrationProvider();
      h.tapGlass(7);
      expect(h.filledGlasses, 8);
      h.tapGlass(7);
      expect(h.filledGlasses, 7);
      h.tapGlass(1);
      expect(h.filledGlasses, 2);
    });

    test('addGlass stops at the goal', () {
      final h = HydrationProvider();
      expect(h.addGlass(), isTrue);
      expect(h.addGlass(), isTrue);
      expect(h.addGlass(), isFalse);
      expect(h.filledGlasses, 8);
    });
  });

  group('DailyLogProvider', () {
    test('starts with the design totals and today\'s three meals', () {
      final log = DailyLogProvider();
      expect(log.todayTotals.calories, 1240);
      expect(log.entriesOn(DateTime.now()).length, 3);
    });

    test('adding a food updates totals and the diary', () {
      final log = DailyLogProvider();
      log.addFood(MockData.chickenAdobo, type: MealType.snack);
      expect(log.todayTotals.calories, 1240 + 320);
      expect(log.todayTotals.protein, 72 + 28);
      expect(
        log.entriesOn(DateTime.now(), type: MealType.snack).single.food.id,
        'chicken-adobo',
      );
    });
  });

  group('FoodFilterProvider', () {
    test('chips and search filter the food list', () {
      final f = FoodFilterProvider();
      expect(f.filterFoods(MockData.pinoyFoods).length, 5);

      f.setDbFilter(FoodDbFilter.lowCalorie);
      expect(
        f.filterFoods(MockData.pinoyFoods).map((e) => e.name),
        ['Chicken tinola', 'Tortang talong'],
      );

      f.setDbFilter(FoodDbFilter.all);
      f.setDbQuery('  ADOBO ');
      expect(f.filterFoods(MockData.pinoyFoods).single.name, 'Chicken adobo');

      f.setDbQuery('xyz');
      expect(f.filterFoods(MockData.pinoyFoods), isEmpty);
    });

    test('diary cannot move past today', () {
      final f = FoodFilterProvider();
      expect(f.canGoForward, isFalse);
      f.previousDay();
      expect(f.canGoForward, isTrue);
      f.nextDay();
      expect(f.canGoForward, isFalse);
    });
  });
}
