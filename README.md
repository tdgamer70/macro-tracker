# Macro Tracker

A free, local-first, adaptive macro & calorie tracker — the app that doesn't
paywall the basics or trap you in a subscription.

This repo is **Phase 1** (the core logging MVP) of the plan in the research
brief. The strategy, in short: give away for free the things competitors charge
for (adaptive targets, barcode scanning, macro goals, data export) because none
of them cost anything to run, and reserve a small paid tier only for the two
features that do (AI photo logging + cloud sync).

> ⚡ **To run it:** see [SETUP.md](SETUP.md). The Dart code is done; you just need
> the Flutter SDK to generate the native folders.

## What's in Phase 1
- Food search across **USDA FoodData Central** (public domain) + **Open Food
  Facts** (4M+ barcodes), merged.
- **On-device barcode scanning** (mobile_scanner / ML Kit) → Open Food Facts.
- Daily **diary** with meals, a date switcher, and swipe-to-delete.
- Calories + **protein/carbs/fat vs. goals** at a glance.
- Editable **goals**.
- **Weight log** (kg/lb).
- **One-tap "re-log the day before"** (the first friction-killer).
- **Local SQLite** source of truth. No account, no ads.

## Architecture
```
lib/
  models/      Food/Nutrients/ServingOption, FoodEntry/MealType, Goals, WeightEntry
  services/    usda_api, off_api (HTTP clients), health_service (abstraction + no-op)
  data/        app_database (SQLite schema) + repositories (food/diary/goals/weight)
  state/       ChangeNotifier providers (diary/goals/weight)  [package:provider]
  ui/          home_screen, diary/, search/ (search + detail + barcode), weight/, goals/
  util/        date helpers
```
Data flow is local-first: **UI → providers → repositories → SQLite**. The API
clients only run when you search or scan; results are cached into the `foods`
table so recents/re-logging work offline. Nutrients are **snapshotted** onto each
diary entry, so editing or re-fetching a food never rewrites your history.

## Roadmap (from the brief)
- **Phase 2 — Adaptive engine (the moat).** Deterministic energy-balance TDEE:
  smooth weight with an EWMA, compare the trend to logged intake, solve for
  expenditure, recompute targets weekly. The `weights` + `diary_entries` tables
  already capture everything it needs. This is what MacroFactor/Carbon charge
  $72–100/yr for — and it's free to build.
- **Phase 3 — Friction killers.** Favorites, meal templates, recipe builder
  (the `copyDay` groundwork is already in `DiaryRepository`).
- **Phase 4 — Modes.** Protein/GLP-1 mode; ED-sensitive "gentle" mode
  (numbers-optional).
- **Phase 5 — Paid tier.** Cloud sync (Supabase) + AI photo / natural-language
  logging (budget LLM, labeled as estimates). Native subs + lifetime unlock.

## Data sources & licensing
- **USDA FoodData Central** — public domain (CC0). Free API key:
  <https://fdc.nal.usda.gov/api-key-signup.html>
- **Open Food Facts** — ODbL. Attribution required; share-alike applies only if
  you redistribute the *database* itself, not your app. A descriptive
  `User-Agent` is sent (generic app id only — no personal data).
