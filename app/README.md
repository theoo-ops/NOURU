# NOURU app

**N**utrition **O**rganized for **You** · *Fuel Your Day, The Healthy Way!*

Flutter client for NOURU, connected to Firebase Auth + Cloud Firestore (`nouru-8f4c2`) via the shared [`../flutter`](../flutter) (`nouru_backend`) package.

## Implemented modules

- **Stage 1 — Auth & User Profile:** Email/Password + Google Sign-In, per-user profile (`users/{uid}`), default & editable nutritional goals (`users/{uid}/goals/current`), settings, privacy & account deletion.
- **Stage 2 — Food Database & Meal Logging:**
  - Live Pinoy Food Database (`foods/`) with debounced keyword search, category & nutrition filters, and pagination.
  - User custom foods (`users/{uid}/customFoods/`) with full create/edit/delete.
  - Persisted favorites (`users/{uid}/favorites/`) and recent foods (`users/{uid}/recentFoods/`).
  - Date-keyed meal logging (`users/{uid}/foodLogs/`) with serving-size selection, 0.25-step quantity stepper, meal category (Breakfast/Lunch/Dinner/Snack), date picker, edit sheet, swipe-to-delete with Undo, and automatic `dailySummaries/{YYYY-MM-DD}` recomputation for Stage 3.

## First-time platform setup

`app/` tracks `lib/`, `test/`, `assets/` and `pubspec.yaml`, without generated platform scaffolding (`web/`, `android/`, `ios/`). Generate them once:

```powershell
cd app
flutter create --project-name nouru_app --org com.nouru --platforms web,android .
flutter pub get
```

## Run locally against the Firebase Emulators (safe — never touches prod)

Terminal 1 (from repo root):

```powershell
firebase emulators:start
```

Terminal 2 (seed the 57 Pinoy dishes into the emulator):

```powershell
cd tools
npm install
npm run seed:emulator
```

Terminal 3 (launch the Flutter app pointed at the emulators):

```powershell
cd app
flutter run -d chrome --dart-define=USE_EMULATORS=true
```

## Build & deploy a Firebase Hosting preview channel

```powershell
cd app
flutter build web --release
cd ..
firebase hosting:channel:deploy food-db --expires 14d --project prod
```

> Remember to add the generated `nouru-8f4c2--food-db-<hash>.web.app` domain under **Firebase Console → Authentication → Settings → Authorized domains** for Google Sign-In popups.

## Checks & tests

```powershell
cd tools; npm run typecheck; npm test; npm run test:rules
cd flutter; flutter analyze; flutter test
cd app; flutter analyze; flutter test
```
