/// User profile, goals, reminder settings and the enums they use.
library;

enum MealType { breakfast, lunch, dinner, snack }

enum ActivityLevel { sedentary, light, moderate, active, veryActive }

enum GoalType { lose, maintain, gain }

enum Sex { male, female }

enum Units { metric, imperial }

T _enumFrom<T extends Enum>(List<T> values, Object? v, T fallback) =>
    values.firstWhere((e) => e.name == v, orElse: () => fallback);

MealType mealTypeFrom(Object? v) => _enumFrom(MealType.values, v, MealType.snack);

/// Firestore stores 'very_active' (snake_case) for this one value.
ActivityLevel activityLevelFrom(Object? v) =>
    v == 'very_active' ? ActivityLevel.veryActive : _enumFrom(ActivityLevel.values, v, ActivityLevel.light);

String activityLevelToString(ActivityLevel a) => a == ActivityLevel.veryActive ? 'very_active' : a.name;

GoalType goalTypeFrom(Object? v) => _enumFrom(GoalType.values, v, GoalType.maintain);

Sex? sexFrom(Object? v) => v == 'male'
    ? Sex.male
    : v == 'female'
        ? Sex.female
        : null;

class ReminderSlot {
  const ReminderSlot({required this.enabled, required this.time});

  final bool enabled;

  /// Local "HH:MM", 24-hour.
  final String time;

  Map<String, Object> toMap() => {'enabled': enabled, 'time': time};

  factory ReminderSlot.fromMap(Object? m, ReminderSlot fallback) {
    if (m is! Map) return fallback;
    final t = m['time'];
    return ReminderSlot(
      enabled: m['enabled'] == true,
      time: t is String && RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(t) ? t : fallback.time,
    );
  }
}

class ReminderSettings {
  const ReminderSettings({required this.enabled, required this.meals});

  final bool enabled;
  final Map<MealType, ReminderSlot> meals;

  static const defaults = ReminderSettings(enabled: true, meals: {
    MealType.breakfast: ReminderSlot(enabled: true, time: '07:30'),
    MealType.lunch: ReminderSlot(enabled: true, time: '12:00'),
    MealType.dinner: ReminderSlot(enabled: true, time: '18:30'),
    MealType.snack: ReminderSlot(enabled: false, time: '15:30'),
  });

  Map<String, Object> toMap() => {
        'enabled': enabled,
        'meals': {for (final m in MealType.values) m.name: (meals[m] ?? defaults.meals[m]!).toMap()},
      };

  factory ReminderSettings.fromMap(Object? m) {
    if (m is! Map) return defaults;
    final meals = m['meals'] is Map ? m['meals'] as Map : const {};
    return ReminderSettings(
      enabled: m['enabled'] == true,
      meals: {for (final t in MealType.values) t: ReminderSlot.fromMap(meals[t.name], defaults.meals[t]!)},
    );
  }
}

/// users/{uid}
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    this.email,
    this.photoId,
    this.birthDate,
    this.sex,
    this.heightCm,
    this.currentWeightKg,
    this.activityLevel = ActivityLevel.light,
    this.goalType = GoalType.maintain,
    this.units = Units.metric,
    this.timezone = 'Asia/Manila',
    this.reminderSettings = ReminderSettings.defaults,
  });

  final String uid;
  final String displayName;
  final String? email;

  /// Id of a users/{uid}/images document (avatar thumbnail).
  final String? photoId;
  final String? birthDate; // YYYY-MM-DD
  final Sex? sex;
  final double? heightCm;
  final double? currentWeightKg;
  final ActivityLevel activityLevel;
  final GoalType goalType;
  final Units units;
  final String timezone;
  final ReminderSettings reminderSettings;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> m) => UserProfile(
        uid: uid,
        displayName: (m['displayName'] as String?) ?? 'NOURU user',
        email: m['email'] as String?,
        photoId: m['photoId'] as String?,
        birthDate: m['birthDate'] as String?,
        sex: sexFrom(m['sex']),
        heightCm: (m['heightCm'] as num?)?.toDouble(),
        currentWeightKg: (m['currentWeightKg'] as num?)?.toDouble(),
        activityLevel: activityLevelFrom(m['activityLevel']),
        goalType: goalTypeFrom(m['goalType']),
        units: m['units'] == 'imperial' ? Units.imperial : Units.metric,
        timezone: (m['timezone'] as String?) ?? 'Asia/Manila',
        reminderSettings: ReminderSettings.fromMap(m['reminderSettings']),
      );
}

/// users/{uid}/goals/current
class Goals {
  const Goals({
    required this.calorieTarget,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.waterTargetGlasses,
  });

  final int calorieTarget;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final int waterTargetGlasses;

  /// Starting goals until the user runs the calculator or edits them.
  static const defaults = Goals(calorieTarget: 2000, proteinG: 100, carbsG: 250, fatG: 67, waterTargetGlasses: 8);

  /// Without updatedAt; services add FieldValue.serverTimestamp().
  Map<String, Object> toMap() => {
        'calorieTarget': calorieTarget,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'waterTargetGlasses': waterTargetGlasses,
      };

  factory Goals.fromMap(Map<String, dynamic>? m) {
    if (m == null) return defaults;
    int i(String k, int d) => (m[k] as num?)?.round() ?? d;
    return Goals(
      calorieTarget: i('calorieTarget', defaults.calorieTarget),
      proteinG: i('proteinG', defaults.proteinG),
      carbsG: i('carbsG', defaults.carbsG),
      fatG: i('fatG', defaults.fatG),
      waterTargetGlasses: i('waterTargetGlasses', defaults.waterTargetGlasses),
    );
  }
}
