# NOURU Backend — Firebase Spark (free) plan

**N**utrition **O**rganized for **You**: the data layer for the NOURU Flutter app, built to run entirely on Firebase's **free Spark plan**.

On Spark there are no Cloud Functions and no Cloud Storage. So the Flutter app does the server work itself, and **Firestore security rules** are the only server-side protection. Every write is checked there.

| Feature | How it works on Spark |
|---|---|
| Sign-up / profile | `ProfileService.ensureProfile()` creates `users/{uid}` and default goals after sign-in |
| Daily totals | `FoodLogService` recomputes `dailySummaries/{date}` from that day's logs after every add/edit/delete |
| Goal suggestions | Mifflin-St Jeor calculator runs in Dart (`ProfileService.suggestGoals`) |
| Food search | Pinoy catalog (Firestore) + USDA FoodData Central called from the app, cached on the device |
| Insights | Built in Dart from `dailySummaries` + `weightEntries` |
| Meal reminders | **Local** scheduled notifications (no FCM); today's reminder is cancelled once that meal is logged |
| Photos | Compressed to ≤ 480 px / ≤ 150 KB JPEG and stored as base64 in `users/{uid}/images` |
| Delete account | `AccountService.deleteAccount()` removes every doc, then the Auth account |

---

## Contents

1. [Project structure](#1-project-structure)
2. [Prerequisites](#2-prerequisites)
3. [Run locally with the emulators](#3-run-locally-with-the-emulators)
4. [Add the Dart code to your Flutter app](#4-add-the-dart-code-to-your-flutter-app)
5. [Set up the real Firebase project (free)](#5-set-up-the-real-firebase-project-free)
6. [Data model](#6-data-model)
7. [Using the services (Dart API)](#7-using-the-services-dart-api)
8. [Security model](#8-security-model)
9. [Free-tier budget](#9-free-tier-budget)
10. [Testing](#10-testing)
11. [Trade-offs vs. the Blaze version](#11-trade-offs-vs-the-blaze-version)

---

## 1. Project structure

```
NOURU/
├── firebase.json              # Firestore rules/indexes + Auth & Firestore emulators
├── .firebaserc                # default project: demo-nouru (emulators)
├── firestore.rules            # All server-side validation lives here
├── firestore.indexes.json     # Composite indexes
├── tools/                     # Node admin tool, run on YOUR computer (not deployed)
│   ├── seed-foods.ts          # Loads the Pinoy Food Database into foods/
│   ├── data/pinoyFoods.ts     # 57 Filipino dishes with per-serving nutrients
│   ├── lib/                   # search keyword builder, doc builder
│   └── test/                  # seed data tests
└── flutter/                   # Flutter package `nouru_backend` (path dependency for your app)
    ├── lib/nouru_backend/
    │   ├── nouru_backend.dart     # Import this one file
    │   ├── config.dart            # USDA key via --dart-define, limits
    │   ├── models/                # Nutrients, food, profile/goals, logs
    │   ├── logic/                 # Pure Dart: goals, USDA normalizer, insights, summaries, dates
    │   └── services/              # Firestore, USDA, images, reminders, account deletion
    └── test/                      # flutter test unit tests for the logic
```

## 2. Prerequisites

| Tool | Notes |
|---|---|
| Flutter (Dart ≥ 3.8) | Your app |
| Node.js 20+ | For the emulators and the seed tool |
| Firebase CLI | `npm install -g firebase-tools` |
| Java JDK 11+ | Required by the Firestore emulator |
| USDA API key (free) | <https://fdc.nal.usda.gov/api-key-signup> |

## 3. Run locally with the emulators

```powershell
cd C:\Users\asus\Projects\NOURU
firebase emulators:start                 # Auth :9099, Firestore :8080, UI http://127.0.0.1:4000
```

In a second terminal:

```powershell
cd C:\Users\asus\Projects\NOURU\tools
npm install
npm test                                 # seed data checks
npm run seed:emulator                    # -> "Seeded 57 dishes into foods/"
```

Point the app at the emulators (Android emulator reaches your PC at `10.0.2.2`):

```dart
await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
if (kDebugMode) {
  FirebaseAuth.instance.useAuthEmulator('10.0.2.2', 9099);
  FirebaseFirestore.instance.useFirestoreEmulator('10.0.2.2', 8080);
}
```

## 4. Add the Dart code to your Flutter app

`NOURU/flutter` is a standalone Flutter package (`nouru_backend`), so you can test it before your app exists:

```powershell
cd C:\Users\asus\Projects\NOURU\flutter
flutter pub get
flutter analyze
flutter test
```

**When you create the app**, add the package as a path dependency instead of copying files:

1. Create the app next to NOURU:
   ```powershell
   cd C:\Users\asus\Projects
   flutter create --org com.nouru --platforms android,ios nouru_app
   ```
2. In `nouru_app/pubspec.yaml`, under `dependencies:`, add:
   ```yaml
   nouru_backend:
     path: ../NOURU/flutter
   ```
3. Add the app's own packages:
   ```powershell
   flutter pub add firebase_core firebase_auth cloud_firestore flutter_timezone
   ```
4. Import the package with `import 'package:nouru_backend/nouru_backend/nouru_backend.dart';`.
5. Run with your USDA key. It's injected at build time, so it never sits in your source code:
   ```powershell
   flutter run --dart-define=USDA_API_KEY=your-key
   ```
   In VS Code / Android Studio, add `--dart-define=USDA_API_KEY=...` to the run configuration's arguments.
6. **Android notifications:** follow the flutter_local_notifications README for `AndroidManifest.xml`. You need the `POST_NOTIFICATIONS` permission and the scheduled-notification receivers, and core library desugaring must be enabled in `build.gradle`.

Wire-up at startup:

```dart
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart';

final profiles = ProfileService();
final reminders = ReminderService();

Future<void> onSignedIn(User user) async {
  final tz = await FlutterTimezone.getLocalTimezone(); // newer versions return an object: use .identifier
  await profiles.ensureProfile(user, timezone: tz.toString());
  await reminders.init(tz.toString());
  await reminders.requestPermission();
  final profile = await profiles.getProfile();
  if (profile != null) await reminders.reschedule(profile.reminderSettings);
}
```

## 5. Set up the real Firebase project (free)

1. **Create the project** at console.firebase.google.com. Stay on **Spark**; no card is needed.
2. **Authentication** → Get started → enable **Email/Password** (and Google if used).
3. **Firestore** → Create database → location **asia-southeast1** (Singapore). This can't be changed later.
4. **Connect the app:** `dart pub global activate flutterfire_cli`, then `flutterfire configure` in your Flutter project.
5. **App Check (recommended, free):** register Play Integrity / App Attest and enforce App Check for **Firestore**. This blocks scripts that aren't your app.
6. **Deploy the rules and indexes:**
   ```powershell
   cd C:\Users\asus\Projects\NOURU
   firebase login
   firebase use --add          # choose your project, alias: prod
   firebase deploy --only firestore:rules,firestore:indexes
   ```
7. **Seed the Pinoy catalog:**
   1. In the console, open **Project settings → Service accounts → Generate new private key** and save the JSON somewhere outside the repo.
   2. Run:
      ```powershell
      cd tools
      npm run seed -- --project <your-project-id> --key C:\path\to\key.json
      ```
   3. Delete the key file afterwards. It grants full admin access.

## 6. Data model

| Path | Fields | Notes |
|---|---|---|
| `users/{uid}` | `displayName, email, photoId, birthDate, sex, heightCm, currentWeightKg, activityLevel, goalType, units, timezone, reminderSettings, createdAt` | `email`/`createdAt` fixed after creation |
| `users/{uid}/goals/current` | `calorieTarget, proteinG, carbsG, fatG, waterTargetGlasses (int), updatedAt` | |
| `users/{uid}/foodLogs/{id}` | `date, mealType, source, foodRefId, name, quantity, servingUnit, nutrientsSnapshot{7}, photoId?, loggedAt` | |
| `users/{uid}/dailySummaries/{YYYY-MM-DD}` | `date, totals{7}, waterGlasses (int), mealCount (int 0–4), updatedAt` | written by the app, recomputed from logs |
| `users/{uid}/weightEntries/{YYYY-MM-DD}` | `date, weightKg, updatedAt` | one per day |
| `users/{uid}/recipes/{id}` | `name, ingredients[], servings, nutrientsPerServing, photoId?, createdAt, updatedAt` | |
| `users/{uid}/favorites/{foodRefId}` | `source, name, servingLabel, nutrients, addedAt` | |
| `users/{uid}/recentFoods/{foodRefId}` | `source, refId, name, servingUnit, lastQuantity, nutrientsPerUnit, useCount, lastUsedAt` | |
| `users/{uid}/images/{id}` | `kind (avatar/meal/recipe), mimeType, data (base64 ≤ 200k chars), width, height, createdAt` | immutable |
| `foods/{id}` | `name, localName, aliases[], category, servingSizes[], defaultServingIndex, nutrientsPerServing, ingredients[], searchKeywords[], popularity` | seeded by `tools/`; clients may only do `popularity + 1` |

**Changes from the Blaze version:**
- `photoPath` (Storage path) became `photoId` (an `images` doc ID).
- `fcmTokens` and `usdaCache` were removed: there's no FCM, and the USDA cache now lives on the device.

**Conventions:**
- Units are kcal, grams, and sodium in mg. Weight is stored in kg, height in cm.
- `date` is the phone's local calendar date.
- `mealCount` = number of distinct meal types logged that day.

## 7. Using the services (Dart API)

All services use the signed-in user and throw `NotSignedInException` if there isn't one.

| Service | Main methods |
|---|---|
| `ProfileService` | `ensureProfile(user, timezone:)`, `watchProfile()`, `watchGoals()`, `updateProfile(...)`, `saveGoals(goals)`, `suggestGoals(save: true)` |
| `FoodSearchService` | `search(query, scope:, pageSize:, cursor:)` → `SearchPage(items, next, warnings)`; `getFoodDetails(source, refId)` |
| `FoodLogService` | `addLog(log)`, `updateLog(id, log)`, `deleteLog(id)`, `watchDay(date, meal:)`, `watchSummary(date)`, `history(...)`, `recentFoods()`, `recomputeDay(date)` |
| `TrackingService` | `logWater(delta, date:)`, `logWeight(kg, date:)`, `deleteWeight(date)`, `weights(start, end)` |
| `InsightsService` | `getInsights(InsightPeriod.week/month/year, endDate:)` |
| `ImageService` | `saveImage(bytes, ImageKind.meal)` → photoId, `loadImage(id)`, `setAvatar(bytes)`, `removeAvatar()` |
| `ReminderService` | `init(tz)`, `requestPermission()`, `reschedule(settings, loggedToday:)`, `onMealLogged(meal, date)` |
| `AccountService` | `deleteAccount(onBeforeAuthDelete:)` (throws `RecentLoginRequiredException`) |

**Examples:**

```dart
// Search (Pinoy first, then USDA) and paginate
final search = FoodSearchService();
var page = await search.search('adobo');
if (page.next != null) page = await search.search('adobo', cursor: page.next);

// Popular tab of the Pinoy Food Database
final popular = await search.search('', scope: SearchScope.pinoy);

// Food details -> log it
final details = await search.getFoodDetails(FoodSource.pinoy, 'chicken-adobo-with-rice');
final food = details.food;
final logs = FoodLogService();
await logs.addLog(FoodLog.fromFood(
  food: food, serving: food.defaultServing, quantity: 1,
  mealType: MealType.lunch, date: dateKey(),
));
await reminders.onMealLogged(MealType.lunch, dateKey());

// Today screen
StreamBuilder(stream: logs.watchSummary(dateKey()), builder: ...);   // calories, macros, water
StreamBuilder(stream: logs.watchDay(dateKey()), builder: ...);       // today's meals

// Scan a meal: compress + store the photo, attach to the log
final photoId = await ImageService().saveImage(bytesFromCamera, ImageKind.meal);
// Display: Image.memory(await ImageService().loadImage(photoId))

// Water and weight
await TrackingService().logWater(1);
await TrackingService().logWeight(58.5);

// Onboarding: suggest and save goals
final s = await ProfileService().suggestGoals(save: true);   // s.goals, s.notes

// Insights
final week = await InsightsService().getInsights(InsightPeriod.week);

// Delete account (re-authenticate first)
await user.reauthenticateWithCredential(credential);
await AccountService().deleteAccount(onBeforeAuthDelete: reminders.cancelAll);
```

**Errors to handle in the UI:**
- `ArgumentError` for bad input.
- `RangeError` from goal suggestions, for users under 18 or implausible values.
- `MissingProfileDataException`.
- `UsdaException` (`kind`: `rateLimited`, `timeout`, `unavailable`, `config`).
- `FoodNotFoundException`, `ImageTooLargeException`, `RecentLoginRequiredException`.
- Firestore `permission-denied` when the rules reject a write.

## 8. Security model

With no server code, `firestore.rules` is the only server-side protection:
- **Isolation:** a user can only read and write `users/{their uid}/**`. Everything else is denied by default.
- **Validation:** every collection has an allow-list of keys, type checks, and range limits (nutrients, water 0–50, weight 20–400 kg, dates `YYYY-MM-DD`, image size ≤ 200,000 base64 characters, timestamps must be server time).
- **Shared catalog:** clients can read `foods/`. The only write they can make is raising `popularity` by exactly 1.
- **App Check** (Firestore enforcement) stops scripts that aren't your app from calling your database.
- **USDA key:** shipped in the app via `--dart-define`, so it can be extracted from the APK. It's free and read-only, so the worst case is someone using up its rate limit. Rotate it if that happens.

## 9. Free-tier budget

Spark gives Firestore 50,000 reads, 20,000 writes and 20,000 deletes per day, plus 1 GiB of storage.

| Action | Approx. cost |
|---|---|
| Log a food | 3 writes + ~10 reads (recompute from the day's logs) |
| Today screen open | ~2 reads + live updates |
| Insights: week / month / year | ~8 / ~31 / up to ~370 reads |
| Search | ≤ 21 reads per Pinoy page (USDA is free) |
| Photo | ~150 KB stored, 1 read per view (cached in memory afterwards) |

A capstone with dozens of testers stays well inside the limits. 1 GiB holds roughly 6,000 photos, so keep photos optional.

## 10. Testing

```powershell
cd tools; npm test                 # seed data + keyword tests (Node)
cd flutter; flutter test           # goals, USDA normalization, summaries, insights, dates
```

## 11. Trade-offs vs. the Blaze version

| | Spark (this version) | Blaze version |
|---|---|---|
| Cost | ₱0, no card | Free tier, but needs a card |
| Summary integrity | A user could edit their *own* totals (only fools themselves); recomputed on every log change | Server-only, tamper-proof |
| Reminders | Local notifications: offline, fast; only rescheduled when the app opens (7 days ahead) | Server push every 15 min |
| Photos | Small thumbnails in Firestore | Full images in Storage |
| USDA key | In the app (extractable) | Secret Manager |
| Account deletion | Client-side, after re-auth | Server-side |

If you move to Blaze later, the data model maps over directly. Only `photoId`/images and the reminders change.
