
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

import '../core/constants.dart';
import '../models/nutrition_goal.dart';

/// The saved daily goals, synced with users/{uid}/goals/current.
class GoalsProvider extends ChangeNotifier {
  GoalsProvider({this.useFirestore = false});

  final bool useFirestore;

  StreamSubscription<({NutritionGoal goal, int waterTarget})>? _goalsSub;

  String? _userId;
  NutritionGoal _goal = NutritionGoal.zero;
  int _waterTargetGlasses = HydrationConfig.totalGlasses;

  bool _disposed = false;
  int _userGeneration = 0;

  // Keeps goal writes in order.
  Future<void> _saveQueue = Future<void>.value();

  NutritionGoal get goal => _goal;

  int get waterTargetGlasses => _waterTargetGlasses;

  /// Resets goals and subscribes to the active user's Firestore goals doc.
  void syncUser(String? uid) {
    if (_disposed || _userId == uid) return;

    _userId = uid;
    final generation = ++_userGeneration;

    _goalsSub?.cancel();
    _goalsSub = null;

    final hadChanges =
        _goal != NutritionGoal.zero ||
        _waterTargetGlasses != HydrationConfig.totalGlasses;

    _goal = NutritionGoal.zero;
    _waterTargetGlasses = HydrationConfig.totalGlasses;

    if (hadChanges) {
      Future<void>.microtask(() {
        if (!_disposed && generation == _userGeneration) {
          notifyListeners();
        }
      });
    }

    if (!useFirestore || uid == null) return;

    final doc =
        backend.FirestoreRefs().user(uid).collection('goals').doc('current');

    _goalsSub = doc.snapshots().map((snapshot) {
      final data = snapshot.data();

      if (!snapshot.exists || data == null) {
        return (
          goal: NutritionGoal.zero,
          waterTarget: HydrationConfig.totalGlasses,
        );
      }

      final savedGoals = backend.Goals.fromMap(data);

      return (
        goal: NutritionGoal(
          calories: savedGoals.calorieTarget,
          protein: savedGoals.proteinG,
          carbs: savedGoals.carbsG,
          fat: savedGoals.fatG,
        ),
        waterTarget: savedGoals.waterTargetGlasses
            .clamp(1, 30)
            .toInt(),
      );
    }).listen(
      (result) {
        if (_disposed ||
            _userId != uid ||
            generation != _userGeneration) {
          return;
        }

        final goalChanged = result.goal != _goal;
        final waterChanged = result.waterTarget != _waterTargetGlasses;

        if (!goalChanged && !waterChanged) return;

        _goal = result.goal;
        _waterTargetGlasses = result.waterTarget;

        notifyListeners();
      },
      onError: (Object error) {
        if (!_disposed &&
            _userId == uid &&
            generation == _userGeneration) {
          debugPrint('Goals stream error: $error');
        }
      },
    );
  }

  /// Updates the nutrition goals.
  void updateGoal(NutritionGoal goal) {
    if (_disposed) return;

    if (goal != _goal) {
      _goal = goal;
      notifyListeners();
    }

    if (useFirestore && _userId != null) {
      _queueSave();
    }
  }

  /// Updates the daily water target.
  ///
  /// Firestore rules allow values from 1 to 30 glasses.
  void updateWaterTargetGlasses(int glasses) {
    if (_disposed) return;

    final next = glasses.clamp(1, 30).toInt();

    if (next == _waterTargetGlasses) return;

    _waterTargetGlasses = next;
    notifyListeners();

    if (useFirestore && _userId != null) {
      _queueSave();
    }
  }

  /// Queues the latest goal values for saving.
  ///
  /// Capturing the values prevents a later UI change from modifying
  /// a save that is already waiting in the queue.
  void _queueSave() {
    final uid = _userId;
    if (uid == null || _disposed) return;

    final generation = _userGeneration;
    final goalToSave = _goal;
    final waterTargetToSave = _waterTargetGlasses;

    _saveQueue = _saveQueue.then((_) async {
      if (_disposed ||
          _userId != uid ||
          generation != _userGeneration) {
        return;
      }

      try {
        await backend.ProfileService().saveGoals(
          backend.Goals(
            calorieTarget: goalToSave.calories,
            proteinG: goalToSave.protein,
            carbsG: goalToSave.carbs,
            fatG: goalToSave.fat,
            waterTargetGlasses: waterTargetToSave,
          ),
        );
      } catch (error) {
        debugPrint('Failed to save goals: $error');
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _userGeneration++;

    _goalsSub?.cancel();
    _goalsSub = null;

    super.dispose();
  }
}
