/**
 * Search keyword generation for the Pinoy catalog.
 *
 * Firestore has no full-text search, so each foods/{id} doc stores
 * `searchKeywords`: lowercased, accent-free prefixes of the name, local name
 * and aliases. A query matches with `array-contains <normalized query>`.
 *
 * For "Chicken Adobo with Rice" we index prefixes of every word suffix:
 *   "ch", "chi", ... "chicken adobo with rice", "ad", ... "adobo with rice", "ri", "ric", "rice"
 * so "adobo", "chicken ado" and "adobo w" all match.
 *
 * Pure module: no Firebase imports, unit-tested in test/keywords.test.ts.
 */

export const MIN_PREFIX = 2;
export const MAX_KEYWORD_LENGTH = 40;
export const MAX_KEYWORDS = 300;

/** Lowercase, strip accents (ñ -> n), keep letters/digits/spaces, collapse whitespace. */
export function normalizeSearchText(text: string): string {
  return text
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9\s]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

export function buildSearchKeywords(...phrases: Array<string | null | undefined>): string[] {
  const out = new Set<string>();
  for (const phrase of phrases) {
    if (!phrase) continue;
    const words = normalizeSearchText(phrase).split(" ").filter(Boolean);
    for (let i = 0; i < words.length; i++) {
      const tail = words.slice(i).join(" ").slice(0, MAX_KEYWORD_LENGTH);
      for (let len = MIN_PREFIX; len <= tail.length; len++) {
        const prefix = tail.slice(0, len);
        if (!prefix.endsWith(" ")) out.add(prefix);
      }
      // Single-letter words ("a") are still findable as a whole word.
      if (words[i].length < MIN_PREFIX) out.add(words[i]);
    }
  }
  return [...out].slice(0, MAX_KEYWORDS);
}
