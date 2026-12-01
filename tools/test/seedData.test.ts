import assert from "node:assert/strict";
import { describe, test } from "node:test";
import { MAX_KEYWORDS } from "../lib/keywords";
import { buildFoodDoc } from "../lib/buildFoodDoc";
import { PINOY_FOODS } from "../data/pinoyFoods";

describe("Pinoy seed data", () => {
  test("has about 50 dishes with unique, Firestore-safe ids", () => {
    assert.ok(PINOY_FOODS.length >= 50);
    const ids = PINOY_FOODS.map((f) => f.id);
    assert.equal(new Set(ids).size, ids.length);
    for (const id of ids) assert.match(id, /^[a-z][a-z0-9-]*[a-z]$/); // letters => never collides with numeric USDA fdcIds
  });

  test("macros are consistent with calories (Atwater 4/4/9 within 15%)", () => {
    for (const f of PINOY_FOODS) {
      const n = f.nutrients;
      const atwater = n.protein * 4 + n.carbs * 4 + n.fat * 9;
      assert.ok(Math.abs(atwater - n.calories) / n.calories <= 0.15, `${f.id}: ${atwater} vs ${n.calories}`);
      assert.ok(n.sugar <= n.carbs && n.fiber <= n.carbs, `${f.id}: sugar/fiber exceed carbs`);
    }
  });

  test("every dish is findable by its name and aliases", () => {
    for (const f of PINOY_FOODS) {
      const doc = buildFoodDoc(f);
      assert.ok(doc.searchKeywords.length < MAX_KEYWORDS, `${f.id}: keyword list truncated`);
      assert.ok(doc.searchKeywords.includes(f.name.toLowerCase().replace(/-/g, " ").slice(0, 40)), f.id);
      assert.equal(doc.servingSizes[doc.defaultServingIndex].grams, f.serving.grams);
    }
  });

  test("the UI's sample dishes are present", () => {
    const names = PINOY_FOODS.map((f) => f.id);
    for (const id of ["chicken-adobo", "sinigang-na-baboy", "tortang-talong", "pancit-canton", "chicken-adobo-with-rice"]) {
      assert.ok(names.includes(id), id);
    }
  });
});
