import 'package:flutter_test/flutter_test.dart';

import '../lib/nouru_backend/logic/goals_calculator.dart';
import '../lib/nouru_backend/models/profile.dart';

GoalInput input({
  Sex? sex = Sex.male,
  int age = 30,
  double height = 175,
  double weight = 70,
  ActivityLevel activity = ActivityLevel.moderate,
  GoalType goal = GoalType.maintain,
}) =>
    GoalInput(sex: sex, ageYears: age, heightCm: height, weightKg: weight, activityLevel: activity, goalType: goal);

void main() {
  group('mifflinStJeorBmr', () {
    test('male and female formulas', () {
      expect(mifflinStJeorBmr(Sex.male, 70, 175, 30), 1648.75);
      expect(mifflinStJeorBmr(Sex.female, 55, 160, 25), 1264);
    });

    test('unspecified sex uses the midpoint', () {
      final m = mifflinStJeorBmr(Sex.male, 60, 165, 40);
      final f = mifflinStJeorBmr(Sex.female, 60, 165, 40);
      expect(mifflinStJeorBmr(null, 60, 165, 40), (m + f) / 2);
    });
  });

  group('calculateGoals', () {
    test('maintenance for a moderately active man', () {
      final g = calculateGoals(input());
      expect(g.bmr, 1649);
      expect(g.tdee, 2556);
      expect(g.goals.calorieTarget, 2560);
      expect(g.goals.proteinG, 84);
      expect(g.goals.fatG, 85);
      expect(g.goals.carbsG, 365);
      expect(g.goals.waterTargetGlasses, 10);
      expect(g.notes, isEmpty);
    });

    test('lose applies -500 kcal and 1.6 g/kg protein', () {
      final g = calculateGoals(input(goal: GoalType.lose));
      expect(g.goals.calorieTarget, 2060);
      expect(g.goals.proteinG, 112);
    });

    test('gain adds 300 kcal', () {
      final g = calculateGoals(input(sex: Sex.female, age: 28, height: 158, weight: 50, activity: ActivityLevel.light, goal: GoalType.gain));
      expect(g.goals.calorieTarget, 1930);
    });

    test('never below the safety floor, and says so', () {
      final g = calculateGoals(input(sex: Sex.female, age: 25, height: 160, weight: 55, activity: ActivityLevel.sedentary, goal: GoalType.lose));
      expect(g.goals.calorieTarget, 1200);
      expect(g.notes.any((n) => n.contains('1200')), isTrue);
    });

    test('macro calories add back up to the target', () {
      for (final goal in GoalType.values) {
        for (final activity in ActivityLevel.values) {
          final g = calculateGoals(input(sex: Sex.female, age: 35, height: 162, weight: 68, activity: activity, goal: goal)).goals;
          final kcal = g.proteinG * 4 + g.carbsG * 4 + g.fatG * 9;
          expect((kcal - g.calorieTarget).abs(), lessThanOrEqualTo(8), reason: '$goal/$activity');
        }
      }
    });

    test('water is clamped to 6..16 glasses', () {
      expect(calculateGoals(input(sex: Sex.female, height: 150, weight: 35, activity: ActivityLevel.light)).goals.waterTargetGlasses, 6);
      expect(calculateGoals(input(height: 200, weight: 200, activity: ActivityLevel.light)).goals.waterTargetGlasses, 16);
    });

    test('rejects minors and implausible values', () {
      expect(() => calculateGoals(input(age: 15)), throwsRangeError);
      expect(() => calculateGoals(input(height: 90)), throwsRangeError);
      expect(() => calculateGoals(input(weight: double.nan)), throwsRangeError);
    });
  });
}
