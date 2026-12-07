/// Profile and goals. Replaces the createUserProfile and calculateGoals functions.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../logic/dates.dart';
import '../logic/goals_calculator.dart';
import '../models/profile.dart';
import 'firestore_refs.dart';

class MissingProfileDataException implements Exception {
  MissingProfileDataException(this.fields);
  final List<String> fields;
  @override
  String toString() => 'Add your ${fields.join(', ')} to get goal suggestions.';
}

class ProfileService {
  ProfileService([FirestoreRefs? refs]) : refs = refs ?? FirestoreRefs();
  final FirestoreRefs refs;

  /// Call right after sign-up / sign-in. Creates users/{uid} and
  /// users/{uid}/goals/current (with [Goals.defaults]) if either is missing,
  /// so the Today/Dashboard screens always have targets to compare against.
  /// Safe to call every launch (2 reads, writes only when something is missing).
  Future<void> ensureProfile(User user, {String timezone = 'Asia/Manila'}) async {
    final ref = refs.user(user.uid);
    final goalsRef = ref.collection('goals').doc('current');
    final snap = await ref.get();
    if (snap.exists) {
      final goalsSnap = await goalsRef.get();
      if (!goalsSnap.exists) await _writeDefaultGoals(goalsRef);
      return;
    }

    final displayName = (user.displayName?.trim().isNotEmpty ?? false)
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'NOURU user');

    await ref.set({
      'displayName': displayName.length > 60 ? displayName.substring(0, 60) : displayName,
      'email': user.email,
      'photoId': null,
      'birthDate': null,
      'sex': null,
      'heightCm': null,
      'currentWeightKg': null,
      'activityLevel': 'light',
      'goalType': 'maintain',
      'units': 'metric',
      'timezone': timezone,
      'reminderSettings': ReminderSettings.defaults.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _writeDefaultGoals(goalsRef);
  }

  Future<void> _writeDefaultGoals(DocumentReference<Map<String, dynamic>> goalsRef) =>
      goalsRef.set({...Goals.defaults.toMap(), 'updatedAt': FieldValue.serverTimestamp()});

  Stream<UserProfile?> watchProfile() => refs.user().snapshots().map(
        (s) => s.exists ? UserProfile.fromMap(s.id, s.data()!) : null,
      );

  Stream<Goals> watchGoals() => refs.goals().snapshots().map((s) => Goals.fromMap(s.data()));

  Future<UserProfile?> getProfile() async {
    final s = await refs.user().get();
    return s.exists ? UserProfile.fromMap(s.id, s.data()!) : null;
  }

  /// Updates editable profile fields. Pass only what changed, e.g.
  /// `updateProfile(heightCm: 160, activityLevel: ActivityLevel.moderate)`.
  /// Use [clearBirthDate]/[clearSex]/[clearHeight] to set a field back to null.
  Future<void> updateProfile({
    String? displayName,
    String? birthDate,
    Sex? sex,
    double? heightCm,
    ActivityLevel? activityLevel,
    GoalType? goalType,
    Units? units,
    String? timezone,
    ReminderSettings? reminderSettings,
    bool clearBirthDate = false,
    bool clearSex = false,
    bool clearHeight = false,
  }) async {
    if (birthDate != null && !isValidDateKey(birthDate)) {
      throw ArgumentError.value(birthDate, 'birthDate', 'Use YYYY-MM-DD');
    }
    final changes = <String, Object?>{
      if (displayName != null) 'displayName': displayName.trim(),
      if (birthDate != null || clearBirthDate) 'birthDate': clearBirthDate ? null : birthDate,
      if (sex != null || clearSex) 'sex': clearSex ? null : sex!.name,
      if (heightCm != null || clearHeight) 'heightCm': clearHeight ? null : heightCm,
      if (activityLevel != null) 'activityLevel': activityLevelToString(activityLevel),
      if (goalType != null) 'goalType': goalType.name,
      if (units != null) 'units': units.name,
      'timezone': ?timezone,
      if (reminderSettings != null) 'reminderSettings': reminderSettings.toMap(),
    };
    if (changes.isNotEmpty) await refs.user().update(changes);
  }

  /// Saves goals from the Nutritional goals screen.
  Future<void> saveGoals(Goals goals) =>
      refs.goals().set({...goals.toMap(), 'updatedAt': FieldValue.serverTimestamp()});

  /// Suggests goals from the profile (any field can be overridden, e.g.
  /// during onboarding). With [save] the suggestion is written to goals/current.
  /// Throws [MissingProfileDataException] or [RangeError] (under 18, bad values).
  Future<GoalSuggestion> suggestGoals({
    Sex? sex,
    String? birthDate,
    double? heightCm,
    double? weightKg,
    ActivityLevel? activityLevel,
    GoalType? goalType,
    bool save = false,
  }) async {
    final p = await getProfile();
    final bd = birthDate ?? p?.birthDate;
    final h = heightCm ?? p?.heightCm;
    final w = weightKg ?? p?.currentWeightKg;
    final missing = [if (bd == null) 'birth date', if (h == null) 'height', if (w == null) 'weight'];
    if (missing.isNotEmpty) throw MissingProfileDataException(missing);

    final suggestion = calculateGoals(GoalInput(
      sex: sex ?? p?.sex,
      ageYears: ageOn(bd!, dateKey()),
      heightCm: h!,
      weightKg: w!,
      activityLevel: activityLevel ?? p?.activityLevel ?? ActivityLevel.light,
      goalType: goalType ?? p?.goalType ?? GoalType.maintain,
    ));
    if (save) await saveGoals(suggestion.goals);
    return suggestion;
  }
}
