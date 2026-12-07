import 'package:flutter/foundation.dart';

import '../data/mock_data.dart';
import '../models/nutrition_goal.dart';

/// The saved daily goals. The Goals screen edits a draft and calls
/// [updateGoal] on Save.
class GoalsProvider extends ChangeNotifier {
  NutritionGoal _goal = MockData.defaultGoal;

  NutritionGoal get goal => _goal;

  void updateGoal(NutritionGoal goal) {
    if (goal == _goal) return;
    _goal = goal;
    notifyListeners();
  }
}
