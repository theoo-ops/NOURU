/// Search text normalization. Must match tools/lib/keywords.ts, which builds
/// the searchKeywords stored on each foods/{id} document.
library;

const _accents = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ñ': 'n', 'ç': 'c',
};

/// Lowercase, strip accents (ñ -> n), keep a-z/0-9, collapse spaces.
String normalizeSearchText(String text) {
  final lower = text.toLowerCase();
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    buf.write(_accents[ch] ?? ch);
  }
  return buf
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Builds accent-free lowercase prefixes for Firestore `array-contains` search,
/// capped at [maxKeywords] (60 for `customFoods` per `firestore.rules`).
///
/// Mirrors `tools/lib/keywords.ts`. Adds whole words first so multi-word names
/// remain searchable by every word even when truncated.
List<String> buildSearchKeywords(
  Iterable<String?> phrases, {
  int minPrefix = 2,
  int maxKeywordLength = 40,
  int maxKeywords = 60,
}) {
  final out = <String>{};
  final normalizedPhrases = <List<String>>[];

  for (final phrase in phrases) {
    if (phrase == null || phrase.trim().isEmpty) continue;
    final words = normalizeSearchText(phrase)
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) continue;
    normalizedPhrases.add(words);
    for (final w in words) {
      if (out.length >= maxKeywords) return out.toList();
      out.add(w.length > maxKeywordLength ? w.substring(0, maxKeywordLength) : w);
    }
  }

  for (final words in normalizedPhrases) {
    for (var i = 0; i < words.length; i++) {
      final joined = words.sublist(i).join(' ');
      final tail = joined.length > maxKeywordLength
          ? joined.substring(0, maxKeywordLength)
          : joined;
      for (var len = minPrefix; len <= tail.length; len++) {
        if (out.length >= maxKeywords) return out.toList();
        final prefix = tail.substring(0, len);
        if (!prefix.endsWith(' ')) out.add(prefix);
      }
      if (words[i].length < minPrefix && out.length < maxKeywords) {
        out.add(words[i]);
      }
    }
  }
  return out.toList();
}
