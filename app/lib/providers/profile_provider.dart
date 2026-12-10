
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

/// Live user profile backed by users/{uid} in Firestore.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider({this.useFirestore = false});

  final bool useFirestore;

  StreamSubscription<backend.UserProfile?>? _sub;

  String? _userId;
  backend.UserProfile? _profile;

  bool _disposed = false;
  int _userGeneration = 0;

  backend.UserProfile? get profile => _profile;

  /// Resets the profile and subscribes to the active user's document.
  void syncUser(String? uid) {
    if (_disposed || _userId == uid) return;

    _userId = uid;
    final generation = ++_userGeneration;

    _sub?.cancel();
    _sub = null;

    final hadProfile = _profile != null;
    _profile = null;

    if (hadProfile) {
      Future<void>.microtask(() {
        if (!_disposed && generation == _userGeneration) {
          notifyListeners();
        }
      });
    }

    if (!useFirestore || uid == null) return;

    _sub = backend.FirestoreRefs()
        .user(uid)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();

          if (!snapshot.exists || data == null) {
            return null;
          }

          return backend.UserProfile.fromMap(snapshot.id, data);
        })
        .listen(
          (next) {
            if (!_isCurrentUser(uid, generation)) return;

            _profile = next;
            notifyListeners();
          },
          onError: (Object error) {
            if (_isCurrentUser(uid, generation)) {
              debugPrint('Profile stream error: $error');
            }
          },
        );
  }

  /// Returns the active UID, or throws if nobody is signed in.
  String _requireActiveUid() {
    final uid = _userId ?? FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      throw StateError('Cannot update profile without a signed-in user.');
    }

    return uid;
  }

  /// Checks whether an asynchronous operation still belongs to
  /// the currently authenticated user.
  bool _isCurrentUser(String uid, int generation) {
    return !_disposed &&
        _userGeneration == generation &&
        _userId == uid &&
        FirebaseAuth.instance.currentUser?.uid == uid;
  }

  /// Ensures the profile document exists for the active user.
  Future<void> _ensureDocExists(
    String uid,
    int generation,
  ) async {
    if (!_isCurrentUser(uid, generation)) {
      throw StateError('The active account has changed.');
    }

    if (_profile != null) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null || user.uid != uid) {
      throw StateError('The active account is no longer available.');
    }

    await backend.ProfileService().ensureProfile(user);

    if (!_isCurrentUser(uid, generation)) {
      throw StateError('The active account changed during profile setup.');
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
    final uid = _requireActiveUid();
    final generation = _userGeneration;

    await _ensureDocExists(uid, generation);

    if (!_isCurrentUser(uid, generation)) {
      throw StateError('The active account has changed.');
    }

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

    if (!_isCurrentUser(uid, generation)) {
      throw StateError('The active account changed during profile update.');
    }

    if (displayName != null) {
      final user = FirebaseAuth.instance.currentUser;

      if (user != null && user.uid == uid) {
        await user.updateDisplayName(displayName.trim());
      }
    }
  }

  Future<void> logWeight(double kg) async {
    final uid = _requireActiveUid();
    final generation = _userGeneration;

    await _ensureDocExists(uid, generation);

    if (!_isCurrentUser(uid, generation)) {
      throw StateError('The active account has changed.');
    }

    await backend.TrackingService().logWeight(kg);

    if (!_isCurrentUser(uid, generation)) {
      debugPrint(
        'Weight logging completed after the active account changed.',
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _userGeneration++;

    _sub?.cancel();
    _sub = null;

    super.dispose();
  }
}
