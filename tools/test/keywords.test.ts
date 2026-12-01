import assert from "node:assert/strict";
import { describe, test } from "node:test";
import { buildSearchKeywords, normalizeSearchText } from "../lib/keywords";

describe("normalizeSearchText", () => {
  test("lowercases, strips accents and punctuation", () => {
    assert.equal(normalizeSearchText("  Kare-Kare  "), "kare kare");
    assert.equal(normalizeSearchText("Piña Colada!"), "pina colada");
    assert.equal(normalizeSearchText("Halo-Halo"), "halo halo");
  });
});

describe("buildSearchKeywords", () => {
  const kw = buildSearchKeywords("Chicken Adobo with Rice", "Adobong Manok");

  test("matches prefixes of any word suffix", () => {
    for (const q of ["ch", "chicken", "chicken ado", "adobo", "adobo w", "rice", "adobong", "manok"]) {
      assert.ok(kw.includes(q), `missing ${q}`);
    }
  });

  test("does not index single characters, trailing spaces or mid-word fragments", () => {
    assert.ok(!kw.includes("c"));
    assert.ok(!kw.includes("chicken "));
    assert.ok(!kw.includes("dobo"));
  });

  test("normalized queries hit hyphenated names", () => {
    const k = buildSearchKeywords("Kare-Kare");
    assert.ok(k.includes(normalizeSearchText("kare-kare")));
  });
});
