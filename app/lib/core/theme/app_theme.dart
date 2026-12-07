import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Text styles used across the app. The font (Inter) is set only here.
abstract final class AppTextStyles {
  static TextStyle get _base => GoogleFonts.inter(color: AppColors.textPrimary);

  /// "Food log & meals", "My profile"...
  static TextStyle get pageTitle => _base.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      );

  /// "Good morning!"
  static TextStyle get greeting => _base.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      );

  /// Title next to a back button ("Food details").
  static TextStyle get screenTitle =>
      _base.copyWith(fontSize: 18, fontWeight: FontWeight.w600);

  /// "Today's meals", "Your meal diary"...
  static TextStyle get sectionTitle =>
      _base.copyWith(fontSize: 15, fontWeight: FontWeight.w600);

  /// Card headings and list item titles.
  static TextStyle get cardTitle =>
      _base.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600);

  static TextStyle get body => _base.copyWith(fontSize: 13, height: 1.45);

  static TextStyle get subtitle => _base.copyWith(
        fontSize: 12,
        color: AppColors.textSecondary,
        height: 1.4,
      );

  static TextStyle get caption =>
      _base.copyWith(fontSize: 11, color: AppColors.textSecondary);

  /// Small uppercase labels ("BREAKFAST", "FILIPINO FAVORITES").
  static TextStyle get overline => _base.copyWith(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: AppColors.accent,
        letterSpacing: 0.8,
      );

  static TextStyle get bigNumber => _base.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      );

  static TextStyle get button =>
      _base.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

  /// "240 kcal" in rose under list items.
  static TextStyle get kcal => _base.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: AppColors.accent,
      );
}

/// Material 3 theme for the whole app.
abstract final class AppTheme {
  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
    );

    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primary,
        contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 13),
        actionTextColor: AppColors.blush,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.accent,
      ),
    );
  }
}
