/**
 * Converts a SeedFood into a foods/{id} Firestore document. Pure (no Firebase
 * imports) so it can be unit-tested. The shape matches what the Flutter app's
 * pinoyToFood() reads.
 */
import type { SeedFood } from "../data/pinoyFoods";
import { buildSearchKeywords } from "./keywords";

export interface FoodDoc {
  name: string;
  localName: string | null;
  aliases: string[];
  category: string;
  description: string | null;
  servingSizes: Array<{ label: string; grams: number | null }>;
  defaultServingIndex: number;
  nutrientsPerServing: SeedFood["nutrients"];
  ingredients: string[];
  imagePath: string | null;
  searchKeywords: string[];
}

export function buildFoodDoc(seed: SeedFood): FoodDoc {
  const servingSizes = [{ label: `${seed.serving.label} (${seed.serving.grams} g)`, grams: seed.serving.grams }];
  if (seed.serving.grams !== 100) servingSizes.push({ label: "100 g", grams: 100 });

  return {
    name: seed.name,
    localName: seed.localName,
    aliases: seed.aliases,
    category: seed.category,
    description: null,
    servingSizes,
    defaultServingIndex: 0,
    nutrientsPerServing: { ...seed.nutrients },
    ingredients: seed.ingredients,
    imagePath: null,
    searchKeywords: buildSearchKeywords(seed.name, seed.localName, ...seed.aliases),
  };
}
