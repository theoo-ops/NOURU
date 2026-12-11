
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

import '../core/formatters.dart';
import '../data/mock_data.dart';
import '../models/food_item.dart';
import '../models/insights_data.dart';
import '../models/meal_entry.dart';
import '../models/nutrition_goal.dart';

/// Holds the current user's meal diary and syncs it with Firestore.
///
/// In Firestore mode:
/// - Subscribes to today's foodLogs and the active diary date's foodLogs.
/// - Subscribes to dailySummaries for streaks, days logged, and insights.
class DailyLogProvider extends ChangeNotifier {
  DailyLogProvider({this.useFirestore = false});

  final bool useFirestore;

  // Local storage.
  final List<MealEntry> _localEntries = [];

  // Firestore date-keyed storage.
  final Map<String, List<MealEntry>> _entriesByDate = {};
  final Map<String, backend.DailySummary> _summariesByDate = {};

  StreamSubscription<List<backend.FoodLog>>? _todaySub;
  StreamSubscription<List<backend.FoodLog>>? _activeDateSub;
  StreamSubscription<List<backend.DailySummary>>? _summariesSub;

  String? _userId;
  String? _todayKey;
  String? _activeDateKey;
  String? _lastError;

  int _nextId = 0;
  bool _disposed = false;

  String? get lastError => _lastError;

  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    notifyListeners();
  }

  /// Clears local entries and subscribes to [uid]'s Firestore streams.
  void syncUser(String? uid) {
    if (_userId == uid) return;

    _userId = uid;
    _cancelSubscriptions();

    final hadData = _localEntries.isNotEmpty ||
        _entriesByDate.isNotEmpty ||
        _summariesByDate.isNotEmpty ||
        _lastError != null;

    _localEntries.clear();
    _entriesByDate.clear();
    _summariesByDate.clear();

    _todayKey = null;
    _activeDateKey = null;
    _lastError = null;
    _nextId = 0;

    if (hadData) {
      Future<void>.microtask(() {
        if (!_disposed) notifyListeners();
      });
    }

    if (useFirestore && uid != null) {
      final today = backend.dateKey();
      _todayKey = today;
      _activeDateKey = today;

      final logService = backend.FoodLogService();

      _todaySub = logService.watchDay(today).listen(
        (logs) {
          if (_disposed || _userId != uid) return;

          _entriesByDate[today] = logs.map(_toMealEntry).toList();
          notifyListeners();
        },
        onError: (Object e) {
          if (_disposed || _userId != uid) return;

          debugPrint('today foodLogs stream error: $e');
          _setError("Could not load today's meals.");
        },
      );

      final summariesQuery = backend.FirestoreRefs()
          .user(uid)
          .collection('dailySummaries')
          .orderBy('date', descending: true)
          .limit(366);

      _summariesSub = summariesQuery.snapshots().map((snap) {
        return snap.docs
            .map((d) => backend.DailySummary.fromMap(d.id, d.data()))
            .toList();
      }).listen(
        (summaries) {
          if (_disposed || _userId != uid) return;

          _summariesByDate
            ..clear()
            ..addEntries(summaries.map((s) => MapEntry(s.date, s)));

          notifyListeners();
        },
        onError: (Object e) {
          if (_disposed || _userId != uid) return;
          debugPrint('dailySummaries stream error: $e');
        },
      );
    }
  }

  /// Subscribes to [date]'s foodLogs when browsing a date other than today.
  void setActiveDate(DateTime date) {
    if (!useFirestore || _userId == null) return;

    final key = backend.dateKey(date);
    if (key == _activeDateKey) return;

    _activeDateKey = key;
    _activeDateSub?.cancel();
    _activeDateSub = null;

    if (key == _todayKey) return;

    final uid = _userId;

    _activeDateSub = backend.FoodLogService().watchDay(key).listen(
      (logs) {
        if (_disposed || _userId != uid || _activeDateKey != key) return;

        _entriesByDate[key] = logs.map(_toMealEntry).toList();
        notifyListeners();
      },
      onError: (Object e) {
        if (_disposed || _userId != uid || _activeDateKey != key) return;

        debugPrint('activeDate ($key) foodLogs stream error: $e');
        _setError('Could not load meals for $key.');
      },
    );
  }

  /// Sum of today's logged meals.
  NutritionTotals get todayTotals {
    if (useFirestore) {
      final today = backend.dateKey();
      final todayEntries = _entriesByDate[today];

      if (todayEntries != null) return _sumEntries(todayEntries);

      final summary = _summariesByDate[today];
      if (summary != null) {
        return _totalsFromNutrients(summary.totals);
      }

      return NutritionTotals.zero;
    }

    return _sumEntries(entriesOn(DateTime.now()));
  }

  /// Totals for a specific calendar day.
  NutritionTotals totalsOn(DateTime day) {
    if (useFirestore) {
      final key = backend.dateKey(day);
      final dayEntries = _entriesByDate[key];

      if (dayEntries != null) return _sumEntries(dayEntries);

      final summary = _summariesByDate[key];
      if (summary != null) {
        return _totalsFromNutrients(summary.totals);
      }

      return NutritionTotals.zero;
    }

    return _sumEntries(entriesOn(day));
  }

  /// Number of distinct calendar days with at least one logged meal.
  int get daysLogged {
    if (useFirestore) {
      final keys = <String>{
        for (final s in _summariesByDate.values)
          if (s.mealCount > 0 || s.totals.calories > 0) s.date,
        for (final entry in _entriesByDate.entries)
          if (entry.value.isNotEmpty) entry.key,
      };

      return keys.length;
    }

    return {for (final e in _localEntries) e.calendarDate}.length;
  }

  /// Consecutive days with at least one logged meal ending today.
  int get dayStreak {
    final days = useFirestore
        ? <String>{
            for (final s in _summariesByDate.values)
              if (s.mealCount > 0 || s.totals.calories > 0) s.date,
            for (final entry in _entriesByDate.entries)
              if (entry.value.isNotEmpty) entry.key,
          }
        : {for (final e in _localEntries) backend.dateKey(e.calendarDate)};

    var cursor = Formatters.dateOnly(DateTime.now());
    var streak = 0;

    while (days.contains(backend.dateKey(cursor))) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }

    return streak;
  }

  /// Entries logged for [day], optionally filtered to one meal type.
  List<MealEntry> entriesOn(DateTime day, {MealType? type}) {
    if (useFirestore) {
      final key = backend.dateKey(day);

      if (_userId != null && key != _todayKey && key != _activeDateKey) {
        Future<void>.microtask(() {
          if (!_disposed) setActiveDate(day);
        });
      }

      final dayList = _entriesByDate[key] ?? const <MealEntry>[];

      final result = dayList
          .where((e) => type == null || e.type == type)
          .toList()
        ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));

      return result;
    }

    final result = _localEntries
        .where((e) => Formatters.isSameDay(e.calendarDate, day))
        .where((e) => type == null || e.type == type)
        .toList()
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));

    return result;
  }

  /// Synchronous convenience wrapper for unit tests and quick-add.
  MealEntry addFood(
    FoodItem food, {
    MealType? type,
    DateTime? date,
    double servings = 1,
    FoodServingOption? servingOption,
  }) {
    final now = DateTime.now();
    final targetDate = Formatters.dateOnly(date ?? now);
    final mealType = type ?? MealType.forTime(now);

    final built = _buildEntryAndLog(
      food: food,
      mealType: mealType,
      targetDate: targetDate,
      now: now,
      servings: servings,
      servingOption: servingOption,
    );

    if (useFirestore && _userId != null) {
      unawaited(_persistAdd(built.log));
    } else {
      _localEntries.add(built.entry);
      notifyListeners();
    }

    return built.entry;
  }

  /// Persists a meal entry and returns the created entry,
  /// or null if the write failed.
  Future<MealEntry?> addFoodAsync(
    FoodItem food, {
    MealType? type,
    DateTime? date,
    double servings = 1,
    FoodServingOption? servingOption,
    backend.Nutrients? nutrientsSnapshot,
  }) async {
    _lastError = null;

    final now = DateTime.now();
    final targetDate = Formatters.dateOnly(date ?? now);
    final mealType = type ?? MealType.forTime(now);

    final built = _buildEntryAndLog(
      food: food,
      mealType: mealType,
      targetDate: targetDate,
      now: now,
      servings: servings,
      servingOption: servingOption,
      nutrientsSnapshot: nutrientsSnapshot,
    );

    if (!useFirestore) {
      _localEntries.add(built.entry);
      notifyListeners();
      return built.entry;
    }

    if (_userId == null) {
      _setError('Sign in to log meals.');
      return null;
    }

    try {
      final docId = await backend.FoodLogService().addLog(built.log);
      return built.entry.copyWith(id: docId);
    } catch (e) {
      debugPrint('Failed to save food log: $e');
      _setError(
        'Could not save meal. Please check your connection and try again.',
      );
      return null;
    }
  }

  /// Updates an existing logged meal.
  Future<bool> updateEntry(
    MealEntry entry, {
    MealType? type,
    DateTime? date,
    double? servings,
    String? servingUnit,
  }) async {
    _lastError = null;

    final nextType = type ?? entry.type;
    final nextDate = Formatters.dateOnly(date ?? entry.calendarDate);
    final nextDateKey = backend.dateKey(nextDate);

    final nextServings =
        (servings ?? entry.servings).clamp(0.25, 100.0).toDouble();

    final nextUnit =
        (servingUnit != null && servingUnit.trim().isNotEmpty)
            ? servingUnit.trim()
            : entry.effectiveServingUnit;

    if (!useFirestore) {
      final idx = _localEntries.indexWhere((e) => e.id == entry.id);
      if (idx == -1) return false;

      final originalSnapshot = entry.nutrientsSnapshot;
      final safeOriginalServings =
          entry.servings > 0 ? entry.servings : 1.0;

      final updatedSnapshot = originalSnapshot?.scale(
        nextServings / safeOriginalServings,
      );

      _localEntries[idx] = entry.copyWith(
        type: nextType,
        dateKey: nextDateKey,
        servings: nextServings,
        servingUnit: nextUnit,
        nutrientsSnapshot: updatedSnapshot,
      );

      notifyListeners();
      return true;
    }

    if (_userId == null || entry.id.isEmpty) {
      _setError('Cannot update this meal entry.');
      return false;
    }

    final originalSnapshot = entry.nutrientsSnapshot;
    final safeOriginalServings =
        entry.servings > 0 ? entry.servings : 1.0;

    final updatedNutrients = originalSnapshot != null
        ? originalSnapshot.scale(nextServings / safeOriginalServings)
        : backend.Nutrients(
            calories: entry.food.calories * nextServings,
            protein: entry.food.protein * nextServings,
            carbs: entry.food.carbs * nextServings,
            fat: entry.food.fat * nextServings,
            fiber: entry.food.fiber * nextServings,
            sugar: entry.food.sugar * nextServings,
            sodium: entry.food.sodium * nextServings,
          );

    final updatedLog = backend.FoodLog(
      id: entry.id,
      date: nextDateKey,
      mealType: _toBackendMealType(nextType),
      source: backend.foodSourceFrom(entry.effectiveSource),
      foodRefId: entry.foodRefId ?? entry.food.id,
      name: entry.food.name,
      quantity: nextServings,
      servingUnit: nextUnit,
      nutrientsSnapshot: updatedNutrients,
      loggedAt: entry.loggedAt,
    );

    try {
      await backend.FoodLogService().updateLog(entry.id, updatedLog);
      return true;
    } catch (e) {
      debugPrint('Failed to update food log (${entry.id}): $e');
      _setError('Could not update meal. Please try again.');
      return false;
    }
  }

  /// Deletes a logged meal. Pair with [restoreEntry] for undo.
  Future<bool> deleteEntry(MealEntry entry) async {
    _lastError = null;

    if (!useFirestore) {
      final before = _localEntries.length;
      _localEntries.removeWhere((e) => e.id == entry.id);
      if (_localEntries.length == before) return false;
      notifyListeners();
      return true;
    }

    if (_userId == null || entry.id.isEmpty) {
      _setError('Cannot delete this meal entry.');
      return false;
    }

    try {
      await backend.FoodLogService().deleteLog(entry.id);
      return true;
    } catch (e) {
      debugPrint('Failed to delete food log (${entry.id}): $e');
      _setError('Could not delete meal. Please try again.');
      return false;
    }
  }

  /// Re-adds a previously deleted entry using its original nutrient values.
  Future<bool> restoreEntry(MealEntry entry) async {
    final restored = await addFoodAsync(
      entry.food,
      type: entry.type,
      date: entry.calendarDate,
      servings: entry.servings,
      servingOption: FoodServingOption(
        label: entry.effectiveServingUnit,
        grams: entry.food.servingGrams > 0
            ? entry.food.servingGrams.toDouble()
            : null,
      ),
      nutrientsSnapshot: entry.nutrientsSnapshot,
    );

    return restored != null;
  }

  /// Builds a meal entry and its corresponding Firestore log.
  ///
  /// If [nutrientsSnapshot] is supplied, it is preserved exactly.
  /// This is important when restoring an entry because FoodItem values
  /// may have been rounded for display.
  ({
    MealEntry entry,
    backend.FoodLog log,
  }) _buildEntryAndLog({
    required FoodItem food,
    required MealType mealType,
    required DateTime targetDate,
    required DateTime now,
    required double servings,
    FoodServingOption? servingOption,
    backend.Nutrients? nutrientsSnapshot,
  }) {
    final safeServings = servings.clamp(0.25, 100.0).toDouble();
    final unitScale = food.scaleFactorFor(servingOption, 1.0);
    final totalScale = unitScale * safeServings;
    final unitLabel = servingOption?.label ?? food.servingLabel;
    final dateStr = backend.dateKey(targetDate);

    // Adjust the per-unit FoodItem for an alternate serving size.
    final unitFood = unitScale == 1.0
        ? food
        : FoodItem(
            id: food.id,
            source: food.source,
            name: food.name,
            category: food.category,
            description: food.description,
            servingLabel: unitLabel,
            servingGrams:
                servingOption?.grams?.round() ?? food.servingGrams,
            calories: (food.calories * unitScale).round(),
            protein: (food.protein * unitScale).round(),
            carbs: (food.carbs * unitScale).round(),
            fat: (food.fat * unitScale).round(),
            fiber: food.fiber * unitScale,
            sugar: food.sugar * unitScale,
            sodium: food.sodium * unitScale,
            ingredients: food.ingredients,
            imagePath: food.imagePath,
            servingOptions: food.servingOptions,
          );

    // Use the original snapshot when restoring an entry.
    // Otherwise, calculate nutrient values from the selected food and quantity.
    final entryNutrients = nutrientsSnapshot ??
        backend.Nutrients(
          calories: food.calories * totalScale,
          protein: food.protein * totalScale,
          carbs: food.carbs * totalScale,
          fat: food.fat * totalScale,
          fiber: food.fiber * totalScale,
          sugar: food.sugar * totalScale,
          sodium: food.sodium * totalScale,
        );

    final entry = MealEntry(
      id: 'added-${_nextId++}',
      food: unitFood,
      type: mealType,
      loggedAt: now,
      servings: safeServings,
      dateKey: dateStr,
      servingUnit: unitLabel,
      source: food.source,
      foodRefId: food.id,
      nutrientsSnapshot: entryNutrients,
    );

    final log = backend.FoodLog(
      date: dateStr,
      mealType: _toBackendMealType(mealType),
      source: backend.foodSourceFrom(food.source),
      foodRefId: food.id,
      name: food.name,
      quantity: safeServings,
      servingUnit:
          unitLabel.length > 60 ? unitLabel.substring(0, 60) : unitLabel,
      nutrientsSnapshot: entryNutrients,
    );

    return (entry: entry, log: log);
  }

  Future<void> _persistAdd(backend.FoodLog log) async {
    try {
      await backend.FoodLogService().addLog(log);
    } catch (e) {
      debugPrint('Failed to save food log: $e');
      _setError('Could not save meal. Please try again.');
    }
  }

  void _setError(String message) {
    _lastError = message;
    if (!_disposed) notifyListeners();
  }

  void _cancelSubscriptions() {
    _todaySub?.cancel();
    _todaySub = null;

    _activeDateSub?.cancel();
    _activeDateSub = null;

    _summariesSub?.cancel();
    _summariesSub = null;
  }

  static backend.MealType _toBackendMealType(MealType type) =>
      backend.MealType.values.firstWhere(
        (m) => m.name == type.name,
        orElse: () => backend.MealType.snack,
      );

  static MealEntry _toMealEntry(backend.FoodLog log) {
    final servings = log.quantity > 0 ? log.quantity : 1.0;

    final perCal = (log.nutrientsSnapshot.calories / servings).round();
    final perPro = (log.nutrientsSnapshot.protein / servings).round();
    final perCarb = (log.nutrientsSnapshot.carbs / servings).round();
    final perFat = (log.nutrientsSnapshot.fat / servings).round();

    final food = FoodItem(
      id: log.foodRefId ?? log.id ?? log.name,
      source: log.source.name,
      name: log.name,
      category:
          log.source == backend.FoodSource.custom ? 'Custom' : 'Logged meal',
      description: '',
      servingLabel: log.servingUnit.isEmpty ? '1 serving' : log.servingUnit,
      servingGrams: 0,
      calories: perCal,
      protein: perPro,
      carbs: perCarb,
      fat: perFat,
      fiber: log.nutrientsSnapshot.fiber / servings,
      sugar: log.nutrientsSnapshot.sugar / servings,
      sodium: log.nutrientsSnapshot.sodium / servings,
      ingredients: '',
      imagePath: log.foodRefId != null
          ? MockData.imageAssetFor(log.foodRefId!)
          : '',
    );

    final mealType =
        MealType.tryParse(log.mealType.name) ?? MealType.snack;

    final loggedAt = log.loggedAt ?? _parseDateFallback(log.date);

    return MealEntry(
      id: log.id ?? '',
      food: food,
      type: mealType,
      loggedAt: loggedAt,
      servings: servings,
      dateKey: log.date.isNotEmpty
          ? log.date
          : backend.dateKey(loggedAt),
      servingUnit: log.servingUnit,
      source: log.source.name,
      foodRefId: log.foodRefId,
      nutrientsSnapshot: log.nutrientsSnapshot,
    );
  }

  static DateTime _parseDateFallback(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    final now = DateTime.now();

    if (parsed == null) return now;

    return DateTime(
      parsed.year,
      parsed.month,
      parsed.day,
      now.hour,
      now.minute,
      now.second,
    );
  }

  static NutritionTotals _totalsFromNutrients(backend.Nutrients n) =>
      NutritionTotals(
        calories: n.calories,
        protein: n.protein,
        carbs: n.carbs,
        fat: n.fat,
      );

  CalorieSeries calorieSeries(InsightsPeriod period, DateTime now) {
    final today = Formatters.dateOnly(now);

    switch (period) {
      case InsightsPeriod.week:
        final days = [
          for (var i = 6; i >= 0; i--)
            DateTime(today.year, today.month, today.day - i),
        ];

        return CalorieSeries(
          labels: [for (final d in days) Formatters.weekdayInitial(d)],
          values: [for (final d in days) _dayTotals(d).calories.round()],
          rangeLabel: Formatters.dayRange(days.first, days.last),
        );

      case InsightsPeriod.month:
        final start = DateTime(today.year, today.month, today.day - 27);
        final values = <int>[];

        for (var b = 0; b < 4; b++) {
          final bucketStart =
              DateTime(start.year, start.month, start.day + b * 7);

          final bucketEnd = DateTime(
            bucketStart.year,
            bucketStart.month,
            bucketStart.day + 6,
          );

          final kcal = _totalsInRange(bucketStart, bucketEnd).calories;
          values.add((kcal / 7).round());
        }

        return CalorieSeries(
          labels: const ['W1', 'W2', 'W3', 'W4'],
          values: values,
          rangeLabel: Formatters.dayRange(start, today),
        );

      case InsightsPeriod.year:
        final months = [
          for (var i = 11; i >= 0; i--)
            DateTime(today.year, today.month - i),
        ];

        final values = <int>[];

        for (final m in months) {
          final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
          final monthStart = DateTime(m.year, m.month, 1);
          final monthEnd = DateTime(m.year, m.month, daysInMonth);

          final kcal = _totalsInRange(monthStart, monthEnd).calories;
          values.add((kcal / daysInMonth).round());
        }

        final first = months.first;

        return CalorieSeries(
          labels: [for (final m in months) Formatters.monthInitial(m)],
          values: values,
          rangeLabel:
              '${Formatters.monthShort(first)} ${first.year} – '
              '${Formatters.monthShort(today)} ${today.year}',
        );
    }
  }

  List<MacroSlice> macroSplit(InsightsPeriod period, DateTime now) {
    final today = Formatters.dateOnly(now);

    final start = switch (period) {
      InsightsPeriod.week =>
        DateTime(today.year, today.month, today.day - 6),
      InsightsPeriod.month =>
        DateTime(today.year, today.month, today.day - 27),
      InsightsPeriod.year => DateTime(today.year, today.month - 11, 1),
    };

    final totals = _totalsInRange(start, today);

    final kcalValues = [
      totals.carbs * NutritionGoal.kcalPerGramCarbs,
      totals.protein * NutritionGoal.kcalPerGramProtein,
      totals.fat * NutritionGoal.kcalPerGramFat,
    ];

    final sum = kcalValues.fold<double>(0, (a, b) => a + b);

    if (sum <= 0) {
      return const [
        MacroSlice(label: 'Carbs', percent: 0),
        MacroSlice(label: 'Protein', percent: 0),
        MacroSlice(label: 'Fats', percent: 0),
      ];
    }

    final pcts = [for (final v in kcalValues) (v * 100 / sum).round()];
    final diff = 100 - pcts.reduce((a, b) => a + b);

    if (diff != 0) {
      var largestIdx = 0;

      for (var i = 1; i < kcalValues.length; i++) {
        if (kcalValues[i] > kcalValues[largestIdx]) {
          largestIdx = i;
        }
      }

      pcts[largestIdx] += diff;
    }

    return [
      MacroSlice(label: 'Carbs', percent: pcts[0]),
      MacroSlice(label: 'Protein', percent: pcts[1]),
      MacroSlice(label: 'Fats', percent: pcts[2]),
    ];
  }

  NutritionTotals _dayTotals(DateTime day) {
    if (useFirestore) {
      final key = backend.dateKey(day);
      final summary = _summariesByDate[key];

      if (summary != null) {
        return _totalsFromNutrients(summary.totals);
      }

      final dayEntries = _entriesByDate[key];
      if (dayEntries != null) return _sumEntries(dayEntries);

      return NutritionTotals.zero;
    }

    return _sumEntries(entriesOn(day));
  }

  NutritionTotals _totalsInRange(DateTime start, DateTime end) {
    if (useFirestore) {
      final startKey = backend.dateKey(start);
      final endKey = backend.dateKey(end);

      var total = NutritionTotals.zero;

      for (final s in _summariesByDate.values) {
        if (s.date.compareTo(startKey) >= 0 &&
            s.date.compareTo(endKey) <= 0) {
          total = total + _totalsFromNutrients(s.totals);
        }
      }

      return total;
    }

    return _sumEntries(
      _localEntries.where((e) {
        final day = e.calendarDate;
        return !day.isBefore(start) && !day.isAfter(end);
      }),
    );
  }

  static NutritionTotals _sumEntries(Iterable<MealEntry> entries) {
    var total = NutritionTotals.zero;

    for (final entry in entries) {
      total = total + entry.totals;
    }

    return total;
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelSubscriptions();
    super.dispose();
  }
}
