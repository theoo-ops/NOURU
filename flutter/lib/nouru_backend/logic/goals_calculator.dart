/// Calorie and macro target suggestions.
///
///   BMR (Mifflin-St Jeor)  male:   10*kg + 6.25*cm - 5*age + 5
///                          female: 10*kg + 6.25*cm - 5*age - 161
///                          sex not set: midpoint (-78), flagged in notes
///   TDEE   = BMR x activity factor
///   Target = TDEE + goal adjustment (lose -500, maintain 0, gain +300),
///            rounded to 10 kcal, never below a safety floor
///   Protein: g/kg by goal, capped at 35% of calories
///   Fat: 30% of calories; carbs: the remainder
///   Water: 35 ml/kg in 250 ml glasses, clamped to 6..16
library;

import '../models/profile.dart';

const activityFactors = {
  ActivityLevel.sedentary: 1.2,
  ActivityLevel.light: 1.375,
  ActivityLevel.moderate: 1.55,
  ActivityLevel.active: 1.725,
  ActivityLevel.veryActive: 1.9,
};

const goalCalorieAdjustment = {GoalType.lose: -500, GoalType.maintain: 0, GoalType.gain: 300};

const proteinGramsPerKg = {GoalType.lose: 1.6, GoalType.maintain: 1.2, GoalType.gain: 1.6};

const fatCalorieShare = 0.3;
const maxProteinCalorieShare = 0.35;
const glassMl = 250;

/// Commonly cited minimum intakes for unsupervised calorie targets.
int minCaloriesFor(Sex? sex) => switch (sex) {
      Sex.male => 1500,
      Sex.female => 1200,
      null => 1350,
    };

class GoalInput {
  const GoalInput({
    required this.sex,
    required this.ageYears,
    required this.heightCm,
    required this.weightKg,
    required this.activityLevel,
    required this.goalType,
  });

  final Sex? sex;
  final int ageYears;
  final double heightCm;
  final double weightKg;
  final ActivityLevel activityLevel;
  final GoalType goalType;
}

class GoalSuggestion {
  const GoalSuggestion({
    required this.bmr,
    required this.tdee,
    required this.goals,
    required this.notes,
  });

  final int bmr;
  final int tdee;
  final Goals goals;

  /// Caveats to show under the suggestion.
  final List<String> notes;
}

void _checkRange(String name, num value, num min, num max) {
  if (value.isNaN || value < min || value > max) {
    throw RangeError('$name must be between $min and $max (got $value).');
  }
}

double mifflinStJeorBmr(Sex? sex, double weightKg, double heightCm, int ageYears) {
  final base = 10 * weightKg + 6.25 * heightCm - 5 * ageYears;
  final c = switch (sex) {
    Sex.male => 5,
    Sex.female => -161,
    null => -78,
  };
  return base + c;
}

/// Throws [RangeError] for ages under 18 or implausible height/weight.
GoalSuggestion calculateGoals(GoalInput input) {
  _checkRange('Age', input.ageYears, 18, 100);
  _checkRange('Height (cm)', input.heightCm, 120, 230);
  _checkRange('Weight (kg)', input.weightKg, 30, 300);

  final notes = <String>[];
  if (input.sex == null) notes.add('Sex not set: used the midpoint of the male and female formulas.');

  final bmr = mifflinStJeorBmr(input.sex, input.weightKg, input.heightCm, input.ageYears);
  final tdee = bmr * activityFactors[input.activityLevel]!;

  var calorieTarget = ((tdee + goalCalorieAdjustment[input.goalType]!) / 10).round() * 10;
  final floor = minCaloriesFor(input.sex);
  if (calorieTarget < floor) {
    calorieTarget = floor;
    notes.add('Raised to the $floor kcal minimum; consider a smaller deficit or more activity.');
  }

  var proteinG = (input.weightKg * proteinGramsPerKg[input.goalType]!).round();
  final maxProteinG = (calorieTarget * maxProteinCalorieShare / 4).floor();
  if (proteinG > maxProteinG) proteinG = maxProteinG;

  final fatG = (calorieTarget * fatCalorieShare / 9).round();
  final carbsRaw = ((calorieTarget - proteinG * 4 - fatG * 9) / 4).round();
  final carbsG = carbsRaw < 0 ? 0 : carbsRaw;

  final waterRaw = (input.weightKg * 35 / glassMl).round();
  final water = waterRaw < 6 ? 6 : (waterRaw > 16 ? 16 : waterRaw);

  return GoalSuggestion(
    bmr: bmr.round(),
    tdee: tdee.round(),
    goals: Goals(
      calorieTarget: calorieTarget,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      waterTargetGlasses: water,
    ),
    notes: notes,
  );
}
