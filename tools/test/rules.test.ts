/**
 * Firestore security rules tests (Stage 2: foods, customFoods, foodLogs,
 * dailySummaries, goals). Runs against the Firestore emulator:
 *
 *   npm run test:rules        (starts the emulator, runs this file, stops it)
 */
import { after, before, beforeEach, describe, test } from "node:test";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import { doc, getDoc, serverTimestamp, setDoc, updateDoc, deleteDoc, increment } from "firebase/firestore";

const PROJECT_ID = "demo-nouru-rules";
let env: RulesTestEnvironment;

const nutrients = (calories = 300) => ({
  calories,
  protein: 20,
  carbs: 30,
  fat: 10,
  fiber: 0,
  sugar: 0,
  sodium: 0,
});

const customFood = () => ({
  name: "Homemade champorado",
  servingLabel: "1 bowl",
  servingGrams: 250,
  nutrientsPerServing: nutrients(320),
  searchKeywords: ["champorado", "homemade"],
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
});

const foodLog = (over: Record<string, unknown> = {}) => ({
  date: "2026-12-08",
  mealType: "breakfast",
  source: "custom",
  foodRefId: "food1",
  name: "Homemade champorado",
  quantity: 1.5,
  servingUnit: "1 bowl",
  nutrientsSnapshot: nutrients(480),
  photoId: null,
  loggedAt: serverTimestamp(),
  ...over,
});

const alice = () => env.authenticatedContext("alice").firestore();
const bob = () => env.authenticatedContext("bob").firestore();
const guest = () => env.unauthenticatedContext().firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(resolve(process.cwd(), "../firestore.rules"), "utf8") },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), "foods/chicken-adobo"), { name: "Chicken Adobo", popularity: 5 });
  });
});

after(async () => {
  await env?.cleanup();
});

describe("foods (shared catalog)", () => {
  test("signed-in users can read, guests cannot", async () => {
    await assertSucceeds(getDoc(doc(alice(), "foods/chicken-adobo")));
    await assertFails(getDoc(doc(guest(), "foods/chicken-adobo")));
  });

  test("clients cannot create foods or edit nutrients", async () => {
    await assertFails(setDoc(doc(alice(), "foods/new-dish"), { name: "x", popularity: 0 }));
    await assertFails(updateDoc(doc(alice(), "foods/chicken-adobo"), { name: "Hacked" }));
  });

  test("popularity may only go up by exactly 1", async () => {
    await assertSucceeds(updateDoc(doc(alice(), "foods/chicken-adobo"), { popularity: increment(1) }));
    await assertFails(updateDoc(doc(alice(), "foods/chicken-adobo"), { popularity: increment(5) }));
  });
});

describe("customFoods", () => {
  test("owner can create, read, update and delete", async () => {
    const ref = doc(alice(), "users/alice/customFoods/food1");
    await assertSucceeds(setDoc(ref, customFood()));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(
      updateDoc(ref, { nutrientsPerServing: nutrients(350), updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  test("other users and guests are denied", async () => {
    await assertSucceeds(setDoc(doc(alice(), "users/alice/customFoods/food1"), customFood()));
    await assertFails(getDoc(doc(bob(), "users/alice/customFoods/food1")));
    await assertFails(setDoc(doc(bob(), "users/alice/customFoods/food2"), customFood()));
    await assertFails(getDoc(doc(guest(), "users/alice/customFoods/food1")));
  });

  test("rejects invalid payloads", async () => {
    const ref = doc(alice(), "users/alice/customFoods/food1");
    await assertFails(setDoc(ref, { ...customFood(), name: "" }));
    await assertFails(setDoc(ref, { ...customFood(), nutrientsPerServing: { calories: 100 } }));
    await assertFails(setDoc(ref, { ...customFood(), nutrientsPerServing: nutrients(-5) }));
    await assertFails(setDoc(ref, { ...customFood(), extra: true }));
    await assertFails(setDoc(ref, { ...customFood(), servingGrams: 0 }));
  });

  test("createdAt cannot be changed on update", async () => {
    const ref = doc(alice(), "users/alice/customFoods/food1");
    await assertSucceeds(setDoc(ref, customFood()));
    await assertFails(setDoc(ref, customFood())); // rewrites createdAt to a new server time
  });
});

describe("foodLogs", () => {
  test("owner can log a custom food and Pinoy food", async () => {
    await assertSucceeds(setDoc(doc(alice(), "users/alice/foodLogs/l1"), foodLog()));
    await assertSucceeds(
      setDoc(
        doc(alice(), "users/alice/foodLogs/l2"),
        foodLog({ source: "pinoy", foodRefId: "chicken-adobo", mealType: "lunch" }),
      ),
    );
  });

  test("rejects bad date, meal type, quantity and missing foodRefId for catalog foods", async () => {
    const ref = doc(alice(), "users/alice/foodLogs/l1");
    await assertFails(setDoc(ref, foodLog({ date: "2026-13-01" })));
    await assertFails(setDoc(ref, foodLog({ mealType: "brunch" })));
    await assertFails(setDoc(ref, foodLog({ quantity: 0 })));
    await assertFails(setDoc(ref, foodLog({ quantity: 101 })));
    await assertFails(setDoc(ref, foodLog({ source: "pinoy", foodRefId: null })));
  });

  test("other users cannot read or write", async () => {
    await assertSucceeds(setDoc(doc(alice(), "users/alice/foodLogs/l1"), foodLog()));
    await assertFails(getDoc(doc(bob(), "users/alice/foodLogs/l1")));
    await assertFails(setDoc(doc(bob(), "users/alice/foodLogs/l2"), foodLog()));
    await assertFails(deleteDoc(doc(bob(), "users/alice/foodLogs/l1")));
  });
});

describe("recentFoods / favorites accept custom foods", () => {
  test("recentFoods with source custom", async () => {
    await assertSucceeds(
      setDoc(doc(alice(), "users/alice/recentFoods/food1"), {
        source: "custom",
        refId: "food1",
        name: "Homemade champorado",
        servingUnit: "1 bowl",
        lastQuantity: 1,
        nutrientsPerUnit: nutrients(320),
        useCount: 1,
        lastUsedAt: serverTimestamp(),
      }),
    );
  });

  test("favorites with source custom", async () => {
    await assertSucceeds(
      setDoc(doc(alice(), "users/alice/favorites/food1"), {
        source: "custom",
        name: "Homemade champorado",
        servingLabel: "1 bowl",
        nutrients: nutrients(320),
        addedAt: serverTimestamp(),
      }),
    );
  });
});

describe("goals and dailySummaries (Stage 3 inputs)", () => {
  test("default goals doc can be created by the owner", async () => {
    await assertSucceeds(
      setDoc(doc(alice(), "users/alice/goals/current"), {
        calorieTarget: 2000,
        proteinG: 100,
        carbsG: 250,
        fatG: 67,
        waterTargetGlasses: 8,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test("summary doc id must equal its date", async () => {
    const summary = (date: string) => ({
      date,
      totals: nutrients(480),
      waterGlasses: 0,
      mealCount: 1,
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(setDoc(doc(alice(), "users/alice/dailySummaries/2026-12-08"), summary("2026-12-08")));
    await assertFails(setDoc(doc(alice(), "users/alice/dailySummaries/2026-12-08"), summary("2026-12-09")));
  });
});
