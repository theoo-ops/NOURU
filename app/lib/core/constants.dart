import 'package:flutter/material.dart';

/// Spacing scale (logical pixels).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;

  /// Default padding for a scrolling page.
  static const EdgeInsets page = EdgeInsets.fromLTRB(20, 16, 20, 24);
}

/// Corner radii.
abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double card = 18;
}

/// Shared shadows.
abstract final class AppShadows {
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x0F5B2D43),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];
}

abstract final class AppStrings {
  static const String appName = 'NOURU';
  static const String fullName = 'Nutrition Organized for You';
  static const String tagline = 'Fuel Your Day,\nThe Healthy Way!';
}

abstract final class AppDurations {
  static const Duration splash = Duration(seconds: 2);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration chart = Duration(milliseconds: 700);
}

/// Image assets. Export these from Figma into `assets/images/`.
/// Every image has a fallback, so the app runs even when a file is missing.
abstract final class AppAssets {
  static const String logo = 'assets/images/nouru_logo.png';
  static const String chickenAdoboRice = 'assets/images/chicken_adobo_rice.jpg';
  static const String chickenAdobo = 'assets/images/chicken_adobo.jpg';
  static const String sinigangNaBaboy = 'assets/images/sinigang_na_baboy.jpg';
  static const String chickenTinola = 'assets/images/chicken_tinola.jpg';
  static const String pancitBihon = 'assets/images/pancit_bihon.jpg';
  static const String tortangTalong = 'assets/images/tortang_talong.jpg';
}

/// Water tracker: 8 glasses x 250 ml = 2 L.
abstract final class HydrationConfig {
  static const int totalGlasses = 8;
  static const int mlPerGlass = 250;
  static const int initialGlasses = 6; // 1.5 L, as in the design
}

/// Allowed ranges for the Nutritional goals screen.
abstract final class GoalLimits {
  static const int caloriesMin = 1000;
  static const int caloriesMax = 4000;
  static const int caloriesStep = 50;

  static const int proteinMin = 20;
  static const int proteinMax = 300;
  static const int carbsMin = 50;
  static const int carbsMax = 500;
  static const int fatMin = 20;
  static const int fatMax = 200;
}
