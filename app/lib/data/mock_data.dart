import '../core/constants.dart';
import '../core/formatters.dart';
import '../models/food_item.dart';
import '../models/insights_data.dart';
import '../models/meal_entry.dart';
import '../models/nutrition_goal.dart';
import '../models/user_profile.dart';

/// All the local mock data for the prototype. No network, no database.
abstract final class MockData {
  // ---------------------------------------------------------------------------
  // Foods (macros other than Chicken adobo with rice are rough estimates)
  // ---------------------------------------------------------------------------

  static const FoodItem chickenAdoboWithRice = FoodItem(
    id: 'chicken-adobo-with-rice',
    name: 'Chicken adobo with rice',
    category: 'Filipino favorites',
    description: 'A comforting classic, made for balance.',
    servingLabel: '1 plate',
    servingGrams: 300,
    calories: 520,
    protein: 32,
    carbs: 53,
    fat: 20,
    ingredients:
        'Chicken, rice, soy sauce, vinegar, garlic, bay leaves and black pepper.',
    imagePath: AppAssets.chickenAdoboRice,
  );

  static const FoodItem chickenAdobo = FoodItem(
    id: 'chicken-adobo',
    name: 'Chicken adobo',
    category: 'Filipino favorites',
    description: 'Chicken braised in soy sauce, vinegar and garlic.',
    servingLabel: '1 serving',
    servingGrams: 180,
    calories: 320,
    protein: 28,
    carbs: 4,
    fat: 21,
    ingredients:
        'Chicken, soy sauce, vinegar, garlic, bay leaves and black peppercorns.',
    imagePath: AppAssets.chickenAdobo,
  );

  static const FoodItem sinigangNaBaboy = FoodItem(
    id: 'sinigang-na-baboy',
    name: 'Sinigang na baboy',
    category: 'Soups & stews',
    description: 'A sour tamarind soup that warms you up.',
    servingLabel: '1 bowl',
    servingGrams: 250,
    calories: 280,
    protein: 20,
    carbs: 10,
    fat: 18,
    ingredients:
        'Pork, tamarind, radish, kangkong, string beans, eggplant, tomato and onion.',
    imagePath: AppAssets.sinigangNaBaboy,
  );

  static const FoodItem chickenTinola = FoodItem(
    id: 'tinola',
    name: 'Chicken tinola',
    category: 'Soups & stews',
    description: 'A light ginger broth with chicken and greens.',
    servingLabel: '1 bowl',
    servingGrams: 250,
    calories: 210,
    protein: 22,
    carbs: 8,
    fat: 10,
    ingredients:
        'Chicken, ginger, green papaya, malunggay leaves, garlic, onion and fish sauce.',
    imagePath: AppAssets.chickenTinola,
  );

  static const FoodItem pancitBihon = FoodItem(
    id: 'pancit-bihon',
    name: 'Pancit bihon',
    category: 'Noodles',
    description: 'Stir-fried rice noodles for every celebration.',
    servingLabel: '1 plate',
    servingGrams: 200,
    calories: 290,
    protein: 12,
    carbs: 42,
    fat: 8,
    ingredients:
        'Rice noodles, chicken, cabbage, carrots, snow peas, soy sauce, garlic and calamansi.',
    imagePath: AppAssets.pancitBihon,
  );

  static const FoodItem tortangTalong = FoodItem(
    id: 'tortang-talong',
    name: 'Tortang talong',
    category: 'Breakfast',
    description: 'Grilled eggplant in a golden egg omelette.',
    servingLabel: '1 serving',
    servingGrams: 150,
    calories: 240,
    protein: 12,
    carbs: 10,
    fat: 17,
    ingredients: 'Eggplant, eggs, garlic, onion, salt and pepper.',
    imagePath: AppAssets.tortangTalong,
  );

  /// Shown on the Pinoy Food Database screen, in the design's order.
  static const List<FoodItem> pinoyFoods = [
    chickenAdobo,
    sinigangNaBaboy,
    chickenTinola,
    pancitBihon,
    tortangTalong,
  ];

  /// Every food that can open Food details.
  static const List<FoodItem> allFoods = [...pinoyFoods, chickenAdoboWithRice];

  static const Map<String, String> _assetByFoodId = {
    'chicken-adobo-with-rice': AppAssets.chickenAdoboRice,
    'chicken-adobo-rice': AppAssets.chickenAdoboRice,
    'chicken-adobo': AppAssets.chickenAdobo,
    'sinigang-na-baboy': AppAssets.sinigangNaBaboy,
    'tinola': AppAssets.chickenTinola,
    'chicken-tinola': AppAssets.chickenTinola,
    'pancit-bihon': AppAssets.pancitBihon,
    'tortang-talong': AppAssets.tortangTalong,
  };

  /// Returns a bundled Figma asset path for known Pinoy dishes, or '' if none.
  static String imageAssetFor(String id) => _assetByFoodId[id] ?? '';

  static FoodItem? foodById(String id) {
    final canonical = switch (id) {
      'chicken-adobo-rice' => 'chicken-adobo-with-rice',
      'chicken-tinola' => 'tinola',
      _ => id,
    };
    for (final food in allFoods) {
      if (food.id == canonical) return food;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Meal diary
  // ---------------------------------------------------------------------------

  /// Today's meals match the design; a couple of earlier days have meals
  /// so the diary's date arrows have something to show.
  static List<MealEntry> initialEntries(DateTime now) {
    DateTime at(int daysAgo, int hour, int minute) =>
        DateTime(now.year, now.month, now.day - daysAgo, hour, minute);

    return [
      MealEntry(
        id: 'seed-1',
        food: tortangTalong,
        type: MealType.breakfast,
        loggedAt: at(0, 7, 30),
      ),
      MealEntry(
        id: 'seed-2',
        food: chickenAdoboWithRice,
        type: MealType.lunch,
        loggedAt: at(0, 12, 15),
      ),
      MealEntry(
        id: 'seed-3',
        food: chickenTinola,
        type: MealType.dinner,
        loggedAt: at(0, 18, 30),
      ),
      MealEntry(
        id: 'seed-4',
        food: tortangTalong,
        type: MealType.breakfast,
        loggedAt: at(1, 8, 0),
      ),
      MealEntry(
        id: 'seed-5',
        food: pancitBihon,
        type: MealType.lunch,
        loggedAt: at(1, 12, 40),
      ),
      MealEntry(
        id: 'seed-6',
        food: sinigangNaBaboy,
        type: MealType.dinner,
        loggedAt: at(1, 19, 0),
      ),
      MealEntry(
        id: 'seed-7',
        food: chickenAdobo,
        type: MealType.lunch,
        loggedAt: at(2, 12, 30),
      ),
    ];
  }

  /// Today's totals at app start, exactly as in the design
  /// (1,240 kcal; 72 g protein, 154 g carbs, 38 g fat). Foods added in the
  /// app are added on top of these.
  static const NutritionTotals startingTotals = NutritionTotals(
    calories: 1240,
    protein: 72,
    carbs: 154,
    fat: 38,
  );

  // ---------------------------------------------------------------------------
  // Goals & profile
  // ---------------------------------------------------------------------------

  static const NutritionGoal defaultGoal = NutritionGoal(
    calories: 1800,
    protein: 100,
    carbs: 215,
    fat: 60,
  );

  static const UserProfile profile = UserProfile(
    name: 'Pwidi P. Dipindi',
    email: 'pwidipdipindi@email.com',
    currentWeightKg: 58.5,
    daysLogged: 24,
    dayStreak: 7,
    goalWeightKg: 57,
    goalTitle: 'A healthier, balanced me',
    goalNote: 'Steady & sustainable',
  );

  // ---------------------------------------------------------------------------
  // Insights
  // ---------------------------------------------------------------------------

  /// Last 7 days ending today (average 1,560 kcal/day).
  static const List<int> _weekCalories = [1500, 1610, 1540, 1720, 1480, 1590, 1480];

  /// Last 4 weeks (daily averages).
  static const List<int> _monthCalories = [1590, 1520, 1610, 1560];

  /// Last 12 months ending this month (daily averages).
  static const List<int> _yearCalories = [
    1650, 1620, 1580, 1600, 1540, 1570, 1610, 1590, 1560, 1530, 1550, 1560,
  ];

  static CalorieSeries calorieSeries(InsightsPeriod period, DateTime now) {
    final today = Formatters.dateOnly(now);
    switch (period) {
      case InsightsPeriod.week:
        final days = [
          for (var i = 6; i >= 0; i--)
            DateTime(today.year, today.month, today.day - i),
        ];
        return CalorieSeries(
          labels: [for (final d in days) Formatters.weekdayInitial(d)],
          values: _weekCalories,
          rangeLabel: Formatters.dayRange(days.first, days.last),
        );
      case InsightsPeriod.month:
        final start = DateTime(today.year, today.month, today.day - 27);
        return CalorieSeries(
          labels: const ['W1', 'W2', 'W3', 'W4'],
          values: _monthCalories,
          rangeLabel: Formatters.dayRange(start, today),
        );
      case InsightsPeriod.year:
        final months = [
          for (var i = 11; i >= 0; i--) DateTime(today.year, today.month - i),
        ];
        final start = months.first;
        return CalorieSeries(
          labels: [for (final m in months) Formatters.monthInitial(m)],
          values: _yearCalories,
          rangeLabel:
              '${Formatters.monthShort(start)} ${start.year} – ${Formatters.monthShort(today)} ${today.year}',
        );
    }
  }

  /// Weigh-ins over the last 30 days, oldest first (ends at 58.5 kg).
  static const List<double> weightTrend = [60.0, 59.7, 59.8, 59.4, 59.2, 59.3, 58.9, 58.5];

  static const List<MacroSlice> macroSplit = [
    MacroSlice(label: 'Carbs', percent: 50),
    MacroSlice(label: 'Protein', percent: 25),
    MacroSlice(label: 'Fats', percent: 25),
  ];
}
