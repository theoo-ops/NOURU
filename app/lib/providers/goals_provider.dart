import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

import '../core/constants.dart';
import '../models/nutrition_goal.dart';

/// The saved daily goals, synced with `users/{uid}/goals/current`.
class GoalsProvider extends ChangeNotifier {
  GoalsProvider({this.useFirestore = false});

  final bool useFirestore;

  StreamSubscription<NutritionGoal>? _goalsSub;
  String? _userId;
  NutritionGoal _goal = NutritionGoal.zero;
  int _waterTargetGlasses = HydrationConfig.totalGlasses;
  bool _disposed = false;

  NutritionGoal get goal => _goal;

  /// Resets goals to zero and subscribes to [uid]'s Firestore goals doc.
  void syncUser(String? uid) {
    if (_userId == uid) return;
    _userId = uid;
    _goalsSub?.cancel();
    _goalsSub = null;

    _waterTargetGlasses = HydrationConfig.totalGlasses;
    if (_goal != NutritionGoal.zero) {
      _goal = NutritionGoal.zero;
      Future<void>.microtask(() {
        if (!_disposed) notifyListeners();
      });
    }

    if (useFirestore && uid != null) {
      final doc =
          backend.FirestoreRefs().user(uid).collection('goals').doc('current');
      _goalsSub = doc.snapshots().map((snap) {
        final data = snap.data();
        if (!snap.exists || data == null) {
          _waterTargetGlasses = HydrationConfig.totalGlasses;
          return NutritionGoal.zero;
        }
        final g = backend.Goals.fromMap(data);
        _waterTargetGlasses = g.waterTargetGlasses;
        return NutritionGoal(
          calories: g.calorieTarget,
          protein: g.proteinG,
          carbs: g.carbsG,
          fat: g.fatG,
        );
      }).listen(
        (next) {
          if (_disposed || _userId != uid || next == _goal) return;
          _goal = next;
          notifyListeners();
        },
        onError: (Object e) => debugPrint('goals stream error: $e'),
      );
    }
  }

  void updateGoal(NutritionGoal goal) {
    if (goal != _goal) {
      _goal = goal;
      notifyListeners();
    }
    if (useFirestore && _userId != null) {
      unawaited(_persistGoals(goal));
    }
  }

  Future<void> _persistGoals(NutritionGoal goal) async {
    try {
      await backend.ProfileService().saveGoals(
        backend.Goals(
          calorieTarget: goal.calories,
          proteinG: goal.protein,
          carbsG: goal.carbs,
          fatG: goal.fat,
          waterTargetGlasses: _waterTargetGlasses,
        ),
      );
    } catch (e) {
      debugPrint('Failed to save goals: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _goalsSub?.cancel();
    super.dispose();
  }
}
