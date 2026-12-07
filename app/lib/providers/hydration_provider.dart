import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

import '../core/constants.dart';

/// Water intake for today, synced with `users/{uid}/dailySummaries/{today}`.
class HydrationProvider extends ChangeNotifier {
  HydrationProvider({this.useFirestore = false});

  final bool useFirestore;

  StreamSubscription<int>? _summarySub;
  String? _userId;
  int _filled = 0;
  bool _disposed = false;

  int get filledGlasses => _filled;
  int get totalGlasses => HydrationConfig.totalGlasses;

  double get litres => _filled * HydrationConfig.mlPerGlass / 1000;
  double get goalLitres => totalGlasses * HydrationConfig.mlPerGlass / 1000;

  /// Resets water intake and subscribes to [uid]'s today summary when active.
  void syncUser(String? uid) {
    if (_userId == uid) return;
    _userId = uid;
    _summarySub?.cancel();
    _summarySub = null;

    if (_filled != 0) {
      _filled = 0;
      Future<void>.microtask(() {
        if (!_disposed) notifyListeners();
      });
    }

    if (useFirestore && uid != null) {
      final doc = backend.FirestoreRefs()
          .user(uid)
          .collection('dailySummaries')
          .doc(backend.dateKey());
      _summarySub = doc.snapshots().map((snap) {
        final raw = (snap.data()?['waterGlasses'] as num?)?.round() ?? 0;
        return raw.clamp(0, totalGlasses).toInt();
      }).listen(
        (glasses) {
          if (_disposed || _userId != uid || glasses == _filled) return;
          _filled = glasses;
          notifyListeners();
        },
        onError: (Object e) => debugPrint('hydration stream error: $e'),
      );
    }
  }

  /// Tapping glass [index] fills every glass up to it. Tapping the last
  /// filled glass empties it, so a mistaken tap can be undone.
  void tapGlass(int index) {
    final target = (index + 1 == _filled ? index : index + 1).clamp(0, totalGlasses);
    final delta = target - _filled;
    if (delta == 0) return;
    _filled = target;
    notifyListeners();
    if (useFirestore && _userId != null) {
      unawaited(_persistWaterDelta(delta));
    }
  }

  /// Adds one glass. Returns false when the goal is already reached.
  bool addGlass() {
    if (_filled >= totalGlasses) return false;
    _filled++;
    notifyListeners();
    if (useFirestore && _userId != null) {
      unawaited(_persistWaterDelta(1));
    }
    return true;
  }

  Future<void> _persistWaterDelta(int delta) async {
    try {
      await backend.TrackingService().logWater(delta);
    } catch (e) {
      debugPrint('Failed to save water intake: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _summarySub?.cancel();
    super.dispose();
  }
}
