import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

import '../core/formatters.dart';
import '../data/mock_data.dart';
import '../models/food_item.dart';
import '../models/insights_data.dart';
import '../models/meal_entry.dart';
import '../models/nutrition_goal.dart';

/// Holds the current user's meal diary and syncs it with `users/{uid}/foodLogs`.
class DailyLogProvider extends ChangeNotifier {
  DailyLogProvider({this.useFirestore = false});

  final bool useFirestore;

  final List<MealEntry> _entries = [];
  StreamSubscription<List<MealEntry>>? _logsSub;
  String? _userId;
  int _nextId = 0;
  bool _disposed = false;

  /// Clears local entries and subscribes to [uid]'s Firestore logs when active.
  void syncUser(String? uid) {
    if (_userId == uid) return;
    _userId = uid;
    _logsSub?.cancel();
    _logsSub = null;

    if (_entries.isNotEmpty) {
      _entries.clear();
      _nextId = 0;
      Future<void>.microtask(() {
        if (!_disposed) notifyListeners();
      });
    }

    if (useFirestore && uid != null) {
      final query = backend.FirestoreRefs()
          .user(uid)
          .collection('foodLogs')
          .orderBy('loggedAt');
      _logsSub = query.snapshots().map((snap) {
        return snap.docs
            .map((d) => _toMealEntry(backend.FoodLog.fromMap(d.id, d.data())))
            .toList();
      }).listen(
        (entries) {
          if (_disposed || _userId != uid) return;
          _entries
            ..clear()
            ..addAll(entries);
          notifyListeners();
        },
        onError: (Object e) => debugPrint('foodLogs stream error: $e'),
      );
    }
  }

  /// Sum of today's logged meals (`NutritionTotals.zero` for a fresh user).
  NutritionTotals get todayTotals => _sumEntries(entriesOn(DateTime.now()));

  /// Number of distinct calendar days that have at least one logged meal.
  int get daysLogged =>
      {for (final e in _entries) Formatters.dateOnly(e.loggedAt)}.length;

  /// Consecutive days with at least one logged meal ending today.
  int get dayStreak {
    final days = {for (final e in _entries) Formatters.dateOnly(e.loggedAt)};
    var cursor = Formatters.dateOnly(DateTime.now());
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  /// Entries logged on [day], optionally only one meal type, oldest first.
  List<MealEntry> entriesOn(DateTime day, {MealType? type}) {
    final result = _entries
        .where((e) => Formatters.isSameDay(e.loggedAt, day))
        .where((e) => type == null || e.type == type)
        .toList()
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    return result;
  }

  /// Adds [food] to today's log. Without a [type], the meal is guessed
  /// from the current time.
  MealEntry addFood(FoodItem food, {MealType? type, double servings = 1}) {
    final now = DateTime.now();
    final mealType = type ?? MealType.forTime(now);
    final entry = MealEntry(
      id: 'added-${_nextId++}',
      food: food,
      type: mealType,
      loggedAt: now,
      servings: servings,
    );

    if (useFirestore && _userId != null) {
      final log = backend.FoodLog(
        date: backend.dateKey(now),
        mealType: _toBackendMealType(mealType),
        source: backend.FoodSource.pinoy,
        foodRefId: food.id,
        name: food.name,
        quantity: servings,
        servingUnit: food.servingSize,
        nutrientsSnapshot: backend.Nutrients(
          calories: food.calories * servings,
          protein: food.protein * servings,
          carbs: food.carbs * servings,
          fat: food.fat * servings,
        ),
      );
      unawaited(_persistLog(log));
    } else {
      _entries.add(entry);
      notifyListeners();
    }
    return entry;
  }

  Future<void> _persistLog(backend.FoodLog log) async {
    try {
      await backend.FoodLogService().addLog(log);
    } catch (e) {
      debugPrint('Failed to save food log: $e');
    }
  }

  static backend.MealType _toBackendMealType(MealType type) =>
      backend.MealType.values.firstWhere(
        (m) => m.name == type.name,
        orElse: () => backend.MealType.snack,
      );

  static MealEntry _toMealEntry(backend.FoodLog log) {
    final servings = log.quantity > 0 ? log.quantity : 1.0;
    final catalogFood =
        log.foodRefId == null ? null : MockData.foodById(log.foodRefId!);
    final food = catalogFood ??
        FoodItem(
          id: log.foodRefId ?? log.id ?? log.name,
          name: log.name,
          category: 'Logged meal',
          description: '',
          servingLabel: log.servingUnit.isEmpty ? '1 serving' : log.servingUnit,
          servingGrams: 100,
          calories: (log.nutrientsSnapshot.calories / servings).round(),
          protein: (log.nutrientsSnapshot.protein / servings).round(),
          carbs: (log.nutrientsSnapshot.carbs / servings).round(),
          fat: (log.nutrientsSnapshot.fat / servings).round(),
          ingredients: '',
          imagePath: '',
        );

    final mealType = MealType.tryParse(log.mealType.name) ?? MealType.snack;
    final loggedAt = log.loggedAt ?? _parseDateFallback(log.date);
    return MealEntry(
      id: log.id ?? '',
      food: food,
      type: mealType,
      loggedAt: loggedAt,
      servings: servings,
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
          values: [
            for (final d in days) _sumEntries(entriesOn(d)).calories.round(),
          ],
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
          final kcal = _entriesInRange(bucketStart, bucketEnd)
              .fold<double>(0, (s, e) => s + e.totals.calories);
          values.add((kcal / 7).round());
        }
        return CalorieSeries(
          labels: const ['W1', 'W2', 'W3', 'W4'],
          values: values,
          rangeLabel: Formatters.dayRange(start, today),
        );
      case InsightsPeriod.year:
        final months = [
          for (var i = 11; i >= 0; i--) DateTime(today.year, today.month - i),
        ];
        final values = <int>[];
        for (final m in months) {
          final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
          final kcal = _entries
              .where(
                (e) => e.loggedAt.year == m.year && e.loggedAt.month == m.month,
              )
              .fold<double>(0, (s, e) => s + e.totals.calories);
          values.add((kcal / daysInMonth).round());
        }
        final first = months.first;
        return CalorieSeries(
          labels: [for (final m in months) Formatters.monthInitial(m)],
          values: values,
          rangeLabel:
              '${Formatters.monthShort(first)} ${first.year} – ${Formatters.monthShort(today)} ${today.year}',
        );
    }
  }

  List<MacroSlice> macroSplit(InsightsPeriod period, DateTime now) {
    final today = Formatters.dateOnly(now);
    final start = switch (period) {
      InsightsPeriod.week => DateTime(today.year, today.month, today.day - 6),
      InsightsPeriod.month => DateTime(today.year, today.month, today.day - 27),
      InsightsPeriod.year => DateTime(today.year, today.month - 11, 1),
    };

    final totals = _sumEntries(_entriesInRange(start, today));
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
        if (kcalValues[i] > kcalValues[largestIdx]) largestIdx = i;
      }
      pcts[largestIdx] += diff;
    }

    return [
      MacroSlice(label: 'Carbs', percent: pcts[0]),
      MacroSlice(label: 'Protein', percent: pcts[1]),
      MacroSlice(label: 'Fats', percent: pcts[2]),
    ];
  }

  Iterable<MealEntry> _entriesInRange(DateTime start, DateTime end) {
    return _entries.where((e) {
      final day = Formatters.dateOnly(e.loggedAt);
      return !day.isBefore(start) && !day.isAfter(end);
    });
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
    _logsSub?.cancel();
    super.dispose();
  }
}
