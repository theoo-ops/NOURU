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

  /// Trims and lower-cases a search query so matching ignores case and
  /// stray spaces.
  static String normalizeQuery(String raw) => raw.trim().toLowerCase();
}
