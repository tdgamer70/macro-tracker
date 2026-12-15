# Setup

The Dart app (everything in `lib/`) is already written. You only need to
generate the native platform folders (which require the Flutter SDK) and run it.

## 1. Install Flutter
macOS:
```bash
brew install --cask flutter
flutter doctor        # follow any prompts (Xcode / Android toolchain)
```

## 2. Generate native folders + fetch packages
From the project root:
```bash
bash tool/finish_scaffold.sh
```
This creates `android/` and `ios/` **without touching** `lib/` or `pubspec.yaml`,
then runs `flutter pub get`.

## 3. Platform permissions
Barcode scanning needs camera access. See **PLATFORM_SETUP.md** for the exact
lines to add (one key in iOS `Info.plist`; Android works out of the box with the
mobile_scanner plugin).

## 4. Run
```bash
flutter run
```

### Optional: USDA API key
Food search works out of the box using a shared `DEMO_KEY`, but it's rate-limited
(~30 requests/hour). Grab a free key at
<https://fdc.nal.usda.gov/api-key-signup.html> and run with:
```bash
flutter run --dart-define=USDA_API_KEY=your_key_here
```
Open Food Facts needs no key.

## What you can do in this build (Phase 1)
- Search foods across **USDA FoodData Central + Open Food Facts**
- **Scan a barcode** to log a packaged product
- Log foods to Breakfast/Lunch/Dinner/Snacks, per day, with a date switcher
- See calories + protein/carbs/fat vs. your goals
- Edit your macro/calorie **goals**
- Log and track **body weight** (kg/lb)
- **Re-log the day before** in one tap
- Everything is stored **locally** (SQLite). No account, no ads, no network except
  the food lookups you trigger.

## Not yet wired (by design, see the roadmap in README.md)
- HealthKit / Health Connect sync (ships as a no-op; real version in PLATFORM_SETUP.md)
- The adaptive target engine (Phase 2)
- AI photo / natural-language logging + cloud sync (Phase 5, the paid tier)
