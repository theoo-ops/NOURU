import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

/// Live user profile backed by `users/{uid}` in Firestore.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider({this.useFirestore = false});

  final bool useFirestore;

  StreamSubscription<backend.UserProfile?>? _sub;
  String? _userId;
  backend.UserProfile? _profile;
  bool _disposed = false;

  backend.UserProfile? get profile => _profile;

  void syncUser(String? uid) {
    if (_userId == uid) return;
    _userId = uid;
    _sub?.cancel();
    _sub = null;

    if (_profile != null) {
      _profile = null;
      Future<void>.microtask(() {
        if (!_disposed) notifyListeners();
      });
    }

    if (useFirestore && uid != null) {
      _sub = backend.FirestoreRefs().user(uid).snapshots().map((snap) {
        final data = snap.data();
        if (!snap.exists || data == null) return null;
        return backend.UserProfile.fromMap(snap.id, data);
      }).listen(
        (next) {
          if (_disposed || _userId != uid) return;
          _profile = next;
          notifyListeners();
        },
        onError: (Object e) => debugPrint('profile stream error: $e'),
      );
    }
  }

  Future<void> _ensureDocExists() async {
    if (_profile != null) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await backend.ProfileService().ensureProfile(user);
    }
  }

  Future<void> updateProfile({
    String? displayName,
    String? birthDate,
    backend.Sex? sex,
    double? heightCm,
    backend.ActivityLevel? activityLevel,
    backend.GoalType? goalType,
    backend.Units? units,
    String? timezone,
    backend.ReminderSettings? reminderSettings,
    bool clearBirthDate = false,
    bool clearSex = false,
    bool clearHeight = false,
  }) async {
    await _ensureDocExists();
    await backend.ProfileService().updateProfile(
      displayName: displayName,
      birthDate: birthDate,
      sex: sex,
      heightCm: heightCm,
      activityLevel: activityLevel,
      goalType: goalType,
      units: units,
      timezone: timezone,
      reminderSettings: reminderSettings,
      clearBirthDate: clearBirthDate,
      clearSex: clearSex,
      clearHeight: clearHeight,
    );
    if (displayName != null) {
      await FirebaseAuth.instance.currentUser
          ?.updateDisplayName(displayName.trim());
    }
  }

  Future<void> logWeight(double kg) async {
    await _ensureDocExists();
    await backend.TrackingService().logWeight(kg);
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
