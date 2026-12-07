import 'package:flutter/foundation.dart';

import '../core/constants.dart';

/// Water intake for today, counted in glasses.
class HydrationProvider extends ChangeNotifier {
  int _filled = HydrationConfig.initialGlasses;

  int get filledGlasses => _filled;
  int get totalGlasses => HydrationConfig.totalGlasses;

  double get litres => _filled * HydrationConfig.mlPerGlass / 1000;
  double get goalLitres => totalGlasses * HydrationConfig.mlPerGlass / 1000;

  /// Tapping glass [index] fills every glass up to it. Tapping the last
  /// filled glass empties it, so a mistaken tap can be undone.
  void tapGlass(int index) {
    final target = index + 1 == _filled ? index : index + 1;
    _filled = target.clamp(0, totalGlasses);
    notifyListeners();
  }

  /// Adds one glass. Returns false when the goal is already reached.
  bool addGlass() {
    if (_filled >= totalGlasses) return false;
    _filled++;
    notifyListeners();
    return true;
  }
}
