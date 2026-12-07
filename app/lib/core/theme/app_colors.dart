import 'package:flutter/material.dart';

/// Central colour palette for NOURU.
///
/// Values were estimated from the Figma screenshots. Replace them with the
/// exact hex codes from Figma; every screen reads its colours from here.
abstract final class AppColors {
  // Brand
  static const Color primary = Color(0xFF5B2D43); // deep maroon / plum
  static const Color accent = Color(0xFFB84A6E); // rose / raspberry

  // Surfaces
  static const Color background = Color(0xFFFBF4F4); // pale blush page
  static const Color surface = Colors.white; // cards
  static const Color blush = Color(0xFFF6E1E7); // pills, secondary buttons
  static const Color ringTrack = Color(0xFFF3DDE3); // calorie ring + progress track
  static const Color splashBottom = Color(0xFFFBEEF1); // curved splash section
  static const Color divider = Color(0xFFF0E3E7);
  static const Color track = Color(0xFFF1E6E9); // macro bar background

  // Macros
  static const Color protein = Color(0xFFB84A6E);
  static const Color carbs = Color(0xFFD9A66B);
  static const Color fats = Color(0xFF7E9CBC);

  // Hydration
  static const Color hydrationBg = Color(0xFFE4EDF4);
  static const Color hydrationFilled = Color(0xFF8DA6BF);
  static const Color hydrationEmpty = Color(0xFFCAD7E3);

  // Charts
  static const Color chartBar = Color(0xFFE6B8C6);

  // Text
  static const Color textPrimary = Color(0xFF2E1A24);
  static const Color textSecondary = Color(0xFF8C7B82);
  static const Color textMuted = Color(0xFFB4A6AC);

  // Status
  static const Color success = Color(0xFF5E8C74);
  static const Color error = Color(0xFFC0392B);
}
