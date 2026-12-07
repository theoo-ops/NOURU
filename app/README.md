# NOURU app — frontend prototype

**N**utrition **O**rganized for **You** · *Fuel Your Day, The Healthy Way!*

A Flutter UI prototype built from the Figma screens. It runs entirely on
**local mock data**: no backend, no Firebase, no network calls. The Firebase
data layer lives separately in [`../flutter`](../flutter) and is **not** used
here yet.

## Run it

This folder contains `lib/`, `test/`, `assets/` and `pubspec.yaml`, but not the
platform folders (`android/`, `ios/`, …). Generate them once:

```bash
cd app
flutter create --project-name nouru_app --org com.nouru --platforms android,ios .
flutter pub get
flutter run
```

`flutter create .` keeps the existing files and only adds what is missing.
Add `web` to `--platforms` if you want to try it in Chrome.

Checks:

```bash
flutter analyze
flutter test
```

> The Inter font is loaded by `google_fonts` on first launch (needs internet
> once; it falls back to the system font offline). To bundle it instead, add
> the Inter `.ttf` files under `assets/google_fonts/`.

## Images to export from Figma

Put these in `assets/images/` (exact names). Until then, each spot shows a
soft placeholder, so the app still runs.

| File | Used on |
|---|---|
| `nouru_logo.png` | Splash (transparent background, white logo) |
| `chicken_adobo_rice.jpg` | Food details, Today, Food log |
| `chicken_adobo.jpg` | Pinoy Food Database |
| `sinigang_na_baboy.jpg` | Pinoy Food Database |
| `chicken_tinola.jpg` | Food log, Pinoy Food Database |
| `pancit_bihon.jpg` | Pinoy Food Database |
| `tortang_talong.jpg` | Today, Food log, Pinoy Food Database |

Square images around 600 × 600 px work well for the thumbnails and the large photo.

## Structure

```
lib/
  main.dart                 Providers + runApp
  app.dart                  MaterialApp.router + theme
  core/                     colours, theme/text styles, constants, validators, formatters
  models/                   FoodItem, MealEntry, NutritionGoal, UserProfile, insights data
  data/mock_data.dart       All mock foods, meals, goals, profile and chart data
  providers/                DailyLog, Hydration, Goals, FoodFilter (ChangeNotifier)
  router/app_router.dart    GoRouter with a StatefulShellRoute for the 4 tabs
  screens/                  The 8 screens
  widgets/                  Reusable components and CustomPaint charts
```

To change colours, edit `lib/core/theme/app_colors.dart`; for fonts and text
sizes, edit `lib/core/theme/app_theme.dart`.

## What is mocked

- **Data:** every food, meal, goal, profile and chart value is a Dart constant in `mock_data.dart`. Changes last only until the app restarts.
- **Today's totals** start at the design's numbers (1,240 kcal; 72/154/38 g). Foods you add are added on top of these.
- **Macros** for dishes other than Chicken adobo with rice are rough estimates.
- **Scan meal, Create recipe, Edit profile, Settings, Help, Privacy, notifications:** these show a placeholder dialog, sheet or SnackBar.
- **Login / accounts:** not included.
- **Insights:** the Month and Year values are made up. The weight trend always shows the last 30 days.
