// Logic tests for the prototype (no widgets pumped, so no font loading).
// Named widget_test.dart so `flutter create .` does not add its default
// counter-app test, which would not compile against this app.

import 'package:flutter_test/flutter_test.dart';
import 'package:nouru_app/core/formatters.dart';
import 'package:nouru_app/core/validators.dart';
import 'package:nouru_app/data/mock_data.dart';
import 'package:nouru_app/models/food_item.dart';
import 'package:nouru_app/models/insights_data.dart';
import 'package:nouru_app/models/meal_entry.dart';
import 'package:nouru_app/models/nutrition_goal.dart';
import 'package:nouru_app/providers/auth_provider.dart';
import 'package:nouru_app/providers/daily_log_provider.dart';
import 'package:nouru_app/providers/food_catalog_provider.dart';
import 'package:nouru_app/providers/food_filter_provider.dart';
import 'package:nouru_app/providers/goals_provider.dart';
import 'package:nouru_app/providers/hydration_provider.dart';
import 'package:nouru_app/providers/profile_provider.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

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

  group('Auth Validators', () {
    test('displayName validates presence and max length', () {
      expect(Validators.displayName('  '), 'Full name is required.');
      expect(Validators.displayName('A' * 61), isNotNull);
      expect(Validators.displayName('Juan Dela Cruz'), isNull);
    });

    test('email validates format', () {
      expect(Validators.email(''), 'Email is required.');
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email(' user@nouru.app '), isNull);
    });

    test('password and confirmPassword validate length and match', () {
      expect(Validators.password(''), 'Password is required.');
      expect(Validators.password('12345'), isNotNull);
      expect(Validators.password('12345', requireMinLength: false), isNull);
      expect(Validators.password('123456'), isNull);
      expect(Validators.confirmPassword('12345', '123456'), isNotNull);
      expect(Validators.confirmPassword('123456', '123456'), isNull);
    });

    test('optionalDoubleInRange allows empty and validates numeric bounds', () {
      String? checkHeight(String? v) => Validators.optionalDoubleInRange(
            v,
            min: 50,
            max: 272,
            label: 'Height',
            unit: 'cm',
          );
      expect(checkHeight(null), isNull);
      expect(checkHeight('  '), isNull);
      expect(checkHeight('abc'), isNotNull);
      expect(checkHeight('49'), isNotNull);
      expect(checkHeight('273'), isNotNull);
      expect(checkHeight('165.5'), isNull);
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
    test('starts at 0 of 2 L', () {
      final h = HydrationProvider();
      expect(h.filledGlasses, 0);
      expect(h.litres, 0);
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

    test('addGlass stops at the goal and syncUser resets intake', () {
      final h = HydrationProvider();
      h.syncUser('user-a');
      for (var i = 0; i < 8; i++) {
        expect(h.addGlass(), isTrue);
      }
      expect(h.addGlass(), isFalse);
      expect(h.filledGlasses, 8);

      h.syncUser('user-a');
      expect(h.filledGlasses, 8);
      h.syncUser('user-b');
      expect(h.filledGlasses, 0);
    });
  });

  group('DailyLogProvider', () {
    test('starts empty for a new user', () {
      final log = DailyLogProvider();
      expect(log.todayTotals.calories, 0);
      expect(log.entriesOn(DateTime.now()), isEmpty);
      expect(log.daysLogged, 0);
      expect(log.dayStreak, 0);
      expect(log.calorieSeries(InsightsPeriod.week, DateTime.now()).average, 0);
      expect(
        log.macroSplit(InsightsPeriod.week, DateTime.now()).every((s) => s.percent == 0),
        isTrue,
      );
    });

    test('adding a food updates totals, diary, insights, and resets on syncUser', () {
      final log = DailyLogProvider();
      log.syncUser('user-a');
      log.addFood(MockData.chickenAdobo, type: MealType.snack);
      expect(log.todayTotals.calories, 320);
      expect(log.todayTotals.protein, 28);
      expect(log.daysLogged, 1);
      expect(log.dayStreak, 1);
      expect(
        log.entriesOn(DateTime.now(), type: MealType.snack).single.food.id,
        'chicken-adobo',
      );
      expect(
        log.calorieSeries(InsightsPeriod.week, DateTime.now()).values.last,
        320,
      );
      expect(
        log.macroSplit(InsightsPeriod.week, DateTime.now()).fold<int>(0, (s, e) => s + e.percent),
        100,
      );

      log.syncUser('user-b');
      expect(log.todayTotals.calories, 0);
      expect(log.entriesOn(DateTime.now()), isEmpty);
      expect(log.daysLogged, 0);
    });
  });

  group('GoalsProvider', () {
    test('starts at zero and resets edited goals when switching users', () {
      final goals = GoalsProvider();
      expect(goals.goal, NutritionGoal.zero);
      expect(goals.goal.isUnset, isTrue);

      goals.syncUser('user-a');
      goals.updateGoal(const NutritionGoal(calories: 2200, protein: 120, carbs: 250, fat: 70));
      expect(goals.goal.calories, 2200);
      expect(goals.goal.isUnset, isFalse);

      goals.syncUser('user-b');
      expect(goals.goal, NutritionGoal.zero);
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

  group('AuthProvider', () {
    test('starts signed out and toggles state on sign in and sign out', () async {
      final auth = AuthProvider.test(
        onSignIn: () async => AuthUser(
          uid: 'uid-123',
          displayName: MockData.profile.name,
          email: MockData.profile.email,
        ),
      );
      expect(auth.isSignedIn, isFalse);
      expect(auth.isLoading, isFalse);

      final ok = await auth.signInWithGoogle();
      expect(ok, isTrue);
      expect(auth.isSignedIn, isTrue);
      expect(auth.uid, 'uid-123');
      expect(auth.email, MockData.profile.email);

      await auth.signOut();
      expect(auth.isSignedIn, isFalse);
      expect(auth.email, isNull);
    });

    test('surfaces error message when sign in throws', () async {
      final auth = AuthProvider.test(
        onSignIn: () async => throw StateError('network'),
      );
      final ok = await auth.signInWithGoogle();
      expect(ok, isFalse);
      expect(auth.isSignedIn, isFalse);
      expect(auth.errorMessage, isNotNull);
    });

    test('supports email sign in, sign up, and password reset', () async {
      String? resetTarget;
      final auth = AuthProvider.test(
        onEmailSignIn: (email, password) async => AuthUser(
          uid: 'email-uid',
          displayName: 'Test User',
          email: email,
        ),
        onEmailSignUp: (name, email, password) async => AuthUser(
          uid: 'signup-uid',
          displayName: name,
          email: email,
        ),
        onPasswordReset: (email) async => resetTarget = email,
      );

      expect(
        await auth.signUpWithEmail(
          name: '  Maria Clara ',
          email: ' maria@nouru.app ',
          password: 'secret123',
        ),
        isTrue,
      );
      expect(auth.uid, 'signup-uid');
      expect(auth.displayName, 'Maria Clara');
      expect(auth.email, 'maria@nouru.app');

      await auth.signOut();
      expect(auth.isSignedIn, isFalse);

      expect(
        await auth.signInWithEmail(
          email: 'maria@nouru.app',
          password: 'secret123',
        ),
        isTrue,
      );
      expect(auth.uid, 'email-uid');

      expect(await auth.sendPasswordReset(' maria@nouru.app '), isTrue);
      expect(resetTarget, 'maria@nouru.app');
    });
  });

  group('ProfileProvider', () {
    test('starts null and safely resets on syncUser', () {
      final profiles = ProfileProvider();
      expect(profiles.profile, isNull);
      profiles.syncUser('user-a');
      expect(profiles.profile, isNull);
      profiles.syncUser(null);
      expect(profiles.profile, isNull);
    });
  });

  group('Stage 2: DailyLogProvider date-keyed logging, edit & delete', () {
    test('logs to a past date without polluting today, supports edit, delete & restore', () async {
      final log = DailyLogProvider();
      log.syncUser('user-a');

      final today = Formatters.dateOnly(DateTime.now());
      final yesterday = DateTime(today.year, today.month, today.day - 1);

      final added = await log.addFoodAsync(
        MockData.chickenAdobo,
        type: MealType.lunch,
        date: yesterday,
        servings: 1.5,
      );
      expect(added, isNotNull);
      expect(log.entriesOn(today), isEmpty);
      expect(log.entriesOn(yesterday).length, 1);
      expect(log.totalsOn(yesterday).calories, 480);

      // Edit servings and move to dinner today.
      final updated = await log.updateEntry(
        added!,
        type: MealType.dinner,
        date: today,
        servings: 2,
      );
      expect(updated, isTrue);
      expect(log.entriesOn(yesterday), isEmpty);
      final moved = log.entriesOn(today, type: MealType.dinner).single;
      expect(moved.servings, 2);
      expect(log.todayTotals.calories, 640);

      // Delete and undo via restoreEntry.
      expect(await log.deleteEntry(moved), isTrue);
      expect(log.entriesOn(today), isEmpty);
      expect(await log.restoreEntry(moved), isTrue);
      expect(log.entriesOn(today, type: MealType.dinner).length, 1);
      expect(log.todayTotals.calories, 640);
    });
  });

  group('Stage 2: FoodCatalogProvider custom foods & favorites', () {
    test('creates, updates, filters, favorites, and deletes custom foods', () async {
      final catalog = FoodCatalogProvider();
      catalog.syncUser('user-a');

      final created = await catalog.createCustomFood(
        const backend.CustomFood(
          name: 'Homemade Champorado',
          category: 'Breakfast',
          servingLabel: '1 bowl',
          servingGrams: 250,
          nutrientsPerServing: backend.Nutrients(
            calories: 320,
            protein: 8,
            carbs: 60,
            fat: 5,
          ),
        ),
      );
      expect(created, isNotNull);
      expect(catalog.visibleCustomFoods.length, 1);

      final item = catalog.visibleCustomFoods.single;
      expect(item.isCustom, isTrue);
      expect(await catalog.toggleFavorite(item), isTrue);
      expect(catalog.isFavorite(item.id), isTrue);
      expect(catalog.visibleFavorites.single.id, item.id);

      expect(
        await catalog.updateCustomFood(
          created!.id!,
          created.copyWith(name: 'Tuya Champorado'),
        ),
        isTrue,
      );
      expect(catalog.visibleCustomFoods.single.name, 'Tuya Champorado');

      expect(await catalog.deleteCustomFood(created.id!), isTrue);
      expect(catalog.visibleCustomFoods, isEmpty);
    });

    test('FoodItem scales nutrients across serving options', () {
      const food = FoodItem(
        id: 'rice',
        name: 'Steamed Rice',
        category: 'Rice',
        description: '',
        servingLabel: '1 cup',
        servingGrams: 150,
        calories: 200,
        protein: 4,
        carbs: 44,
        fat: 0,
        ingredients: '',
        imagePath: '',
        servingOptions: [
          FoodServingOption(label: '1 cup', grams: 150),
          FoodServingOption(label: '1/2 cup', grams: 75),
        ],
      );
      expect(food.scaleFactorFor(food.servingOptions[1], 1), 0.5);
      expect(food.scaleFactorFor(food.servingOptions[1], 2), 1.0);
    });
  });

  group('Stage 2: Custom food validators', () {
    test('requiredDoubleInRange and requiredText enforce bounds', () {
      expect(
        Validators.requiredDoubleInRange(
          '',
          min: 0,
          max: 10000,
          label: 'Calories',
          unit: 'kcal',
        ),
        'Calories is required.',
      );
      expect(
        Validators.requiredDoubleInRange(
          '-1',
          min: 0,
          max: 10000,
          label: 'Calories',
          unit: 'kcal',
        ),
        isNotNull,
      );
      expect(
        Validators.requiredDoubleInRange(
          '420.5',
          min: 0,
          max: 10000,
          label: 'Calories',
          unit: 'kcal',
        ),
        isNull,
      );
      expect(Validators.requiredText('  ', label: 'Food name'), isNotNull);
      expect(Validators.requiredText('Adobo', label: 'Food name'), isNull);
    });
  });
}
