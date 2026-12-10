
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

import '../core/constants.dart';

/// Water intake for today, synced with
/// users/{uid}/dailySummaries/{today}.
class HydrationProvider extends ChangeNotifier {
  HydrationProvider({this.useFirestore = false});

  final bool useFirestore;

  StreamSubscription<int>? _summarySub;

  String? _userId;
  int _filled = 0;
  bool _disposed = false;

  // Changes whenever the active user changes.
  // Prevents callbacks from an old account from updating the current state.
  int _userGeneration = 0;

  int get filledGlasses => _filled;

  int get totalGlasses => HydrationConfig.totalGlasses;

  double get litres =>
      _filled * HydrationConfig.mlPerGlass / 1000;

  double get goalLitres =>
      totalGlasses * HydrationConfig.mlPerGlass / 1000;

  /// Resets water intake and subscribes to the active user's daily summary.
  void syncUser(String? uid) {
    if (_disposed || _userId == uid) return;

    _userId = uid;
    final generation = ++_userGeneration;

    _summarySub?.cancel();
    _summarySub = null;

    if (_filled != 0) {
      _filled = 0;

      // Notify after the current provider update finishes.
      Future<void>.microtask(() {
        if (!_disposed && generation == _userGeneration) {
          notifyListeners();
        }
      });
    }

    if (!useFirestore || uid == null) return;

    final doc = backend.FirestoreRefs()
        .user(uid)
        .collection('dailySummaries')
        .doc(backend.dateKey());

    _summarySub = doc
        .snapshots()
        .map((snap) {
          final value = snap.data()?['waterGlasses'];
          final raw = value is num ? value.round() : 0;

          return raw.clamp(0, totalGlasses).toInt();
        })
        .listen(
          (glasses) {
            if (_disposed ||
                _userId != uid ||
                generation != _userGeneration ||
                glasses == _filled) {
              return;
            }

            _filled = glasses;
            notifyListeners();
          },
          onError: (Object error) {
            if (!_disposed &&
                _userId == uid &&
                generation == _userGeneration) {
              debugPrint('Hydration stream error: $error');
            }
          },
        );
  }

  /// Tapping a glass fills every glass up to it.
  /// Tapping the last filled glass removes one glass.
  void tapGlass(int index) {
    if (_disposed || index < 0 || index >= totalGlasses) return;

    final target = index + 1 == _filled ? index : index + 1;
    final delta = target - _filled;

    if (delta == 0) return;

    _filled = target;
    notifyListeners();

    _saveDeltaIfNeeded(delta);
  }

  /// Adds one glass.
  /// Returns false when the goal is already reached.
  bool addGlass() {
    if (_disposed || _filled >= totalGlasses) return false;

    _filled++;
    notifyListeners();

    _saveDeltaIfNeeded(1);

    return true;
  }

  void _saveDeltaIfNeeded(int delta) {
    if (!useFirestore || _userId == null) return;

    final uid = _userId!;
    final generation = _userGeneration;

    unawaited(_persistWaterDelta(delta, uid, generation));
  }

  /// Saves a water-intake change.
  ///
  /// If saving fails, reloads the server value so the UI can recover
  /// instead of keeping an unsaved optimistic value indefinitely.
  Future<void> _persistWaterDelta(
    int delta,
    String uid,
    int generation,
  ) async {
    try {
      await backend.TrackingService().logWater(delta);
    } catch (error) {
      debugPrint('Failed to save water intake: $error');

      if (_disposed ||
          _userId != uid ||
          generation != _userGeneration) {
        return;
      }

      await _refreshFromFirestore(uid, generation);
    }
  }

  /// Reloads the current user's water intake after a failed write.
  Future<void> _refreshFromFirestore(
    String uid,
    int generation,
  ) async {
    if (!useFirestore) return;

    try {
      final doc = backend.FirestoreRefs()
          .user(uid)
          .collection('dailySummaries')
          .doc(backend.dateKey());

      final snapshot = await doc.get();

      if (_disposed ||
          _userId != uid ||
          generation != _userGeneration) {
        return;
      }

      final value = snapshot.data()?['waterGlasses'];
      final raw = value is num ? value.round() : 0;
      final serverValue = raw.clamp(0, totalGlasses).toInt();

      if (_filled != serverValue) {
        _filled = serverValue;
        notifyListeners();
      }
    } catch (error) {
      debugPrint('Failed to refresh water intake: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _userGeneration++;

    _summarySub?.cancel();
    _summarySub = null;

    super.dispose();
  }
}
