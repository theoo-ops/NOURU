/// Frontend-only input validation helpers.
abstract final class Validators {
  /// Returns an error message, or null when [value] is a whole number
  /// between [min] and [max] (inclusive).
  static String? intInRange(
    String? value, {
    required int min,
    required int max,
    required String label,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label is required.';
    final number = int.tryParse(text);
    if (number == null) return 'Enter a whole number.';
    if (number < min || number > max) {
      return '$label must be between $min and $max g.';
    }
    return null;
  }

  /// Returns an error message when [value] is non-empty and not a number
  /// between [min] and [max] (inclusive). Empty input is allowed.
  static String? optionalDoubleInRange(
    String? value, {
    required double min,
    required double max,
    required String label,
    required String unit,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final number = double.tryParse(text);
    if (number == null || number.isNaN || number.isInfinite) {
      return 'Enter a valid number.';
    }
    if (number < min || number > max) {
      return '$label must be between ${min.toStringAsFixed(0)} and ${max.toStringAsFixed(0)} $unit.';
    }
    return null;
  }

  /// Returns an error message when [value] is empty or not a number between
  /// [min] and [max] (inclusive).
  static String? requiredDoubleInRange(
    String? value, {
    required double min,
    required double max,
    required String label,
    required String unit,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label is required.';
    final number = double.tryParse(text);
    if (number == null || number.isNaN || number.isInfinite) {
      return 'Enter a valid number.';
    }
    if (number < min || number > max) {
      return '$label must be between ${min.toStringAsFixed(0)} and ${max.toStringAsFixed(0)} $unit.';
    }
    return null;
  }

  /// Validates required text length (trimmed).
  static String? requiredText(
    String? value, {
    required String label,
    int maxLength = 120,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label is required.';
    if (text.length > maxLength) {
      return '$label must be $maxLength characters or less.';
    }
    return null;
  }

  /// Validates optional text max length (trimmed).
  static String? optionalText(
    String? value, {
    required String label,
    required int maxLength,
  }) {
    final text = value?.trim() ?? '';
    if (text.length > maxLength) {
      return '$label must be $maxLength characters or less.';
    }
    return null;
  }

  /// Trims and lower-cases a search query so matching ignores case and
  /// stray spaces.
  static String normalizeQuery(String raw) => raw.trim().toLowerCase();

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? displayName(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Full name is required.';
    if (text.length > 60) return 'Name must be 60 characters or less.';
    return null;
  }

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Email is required.';
    if (!_emailPattern.hasMatch(text)) return 'Enter a valid email address.';
    return null;
  }

  static String? password(String? value, {bool requireMinLength = true}) {
    final text = value ?? '';
    if (text.isEmpty) return 'Password is required.';
    if (requireMinLength && text.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    final text = value ?? '';
    if (text.isEmpty) return 'Please confirm your password.';
    if (text != password) return 'Passwords do not match.';
    return null;
  }
}
