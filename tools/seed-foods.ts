/**
 * Seeds the Pinoy Food Database (foods/) with 57 common Filipino dishes.
 * Uses the Admin SDK from your computer: no Cloud Functions, works on Spark.
 *
 * Usage (from tools/):
 *   npm run seed:emulator                                   # local Firestore emulator
 *   npm run seed -- --project <id> --key <service-account.json>  # real project
 *   npm run seed:dry-run                                    # print, write nothing
 *
 * Get the key: Firebase console -> Project settings -> Service accounts ->
 * Generate new private key. Keep it OUT of git (it's in .gitignore) and delete
 * it when you're done seeding.
 *
 * Re-running is safe: dish content is updated in place, but existing
 * `popularity` counts (built up from real logs) are never reset.
 */
import { cert, initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { readFileSync } from "node:fs";
import { PINOY_FOODS } from "./data/pinoyFoods";
import { buildFoodDoc } from "./lib/buildFoodDoc";

function arg(name: string): string | undefined {
  const i = process.argv.indexOf(name);
  return i >= 0 ? process.argv[i + 1] : undefined;
}

async function main(): Promise<void> {
  const dryRun = process.argv.includes("--dry-run");
  const useEmulator = process.argv.includes("--emulator");
  let projectId = arg("--project");
  const keyPath = arg("--key");

  const docs = PINOY_FOODS.map((f) => ({ id: f.id, popularity: f.popularity, content: buildFoodDoc(f) }));
  if (dryRun) {
    console.log(JSON.stringify(docs.slice(0, 2), null, 2));
    console.log(`Dry run: ${docs.length} dishes would be written.`);
    return;
  }

  if (useEmulator) {
    process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
    projectId ??= "demo-nouru";
    initializeApp({ projectId });
  } else {
    if (!projectId || !keyPath) {
      console.error("Refusing to seed: pass --emulator, or both --project <id> and --key <service-account.json>.");
      process.exit(1);
    }
    initializeApp({ projectId, credential: cert(JSON.parse(readFileSync(keyPath, "utf8"))) });
  }

  const db = getFirestore();
  const col = db.collection("foods");
  const existing = new Set((await col.select().get()).docs.map((d) => d.id));

  const batch = db.batch(); // 57 docs, under the 500-write batch limit
  let created = 0;
  for (const d of docs) {
    const isNew = !existing.has(d.id);
    if (isNew) created += 1;
    batch.set(
      col.doc(d.id),
      {
        ...d.content,
        ...(isNew ? { popularity: d.popularity, createdAt: FieldValue.serverTimestamp() } : {}),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
  }
  await batch.commit();

  const target = useEmulator ? `emulator ${process.env.FIRESTORE_EMULATOR_HOST}` : projectId;
  console.log(`Seeded ${docs.length} dishes into foods/ (${target}); ${created} new.`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
