#!/usr/bin/env bash
# Generates the native platform folders (android/, ios/) WITHOUT touching the
# hand-written lib/ or pubspec.yaml, then runs `flutter pub get`.
# Run this once, after Flutter is installed:  bash tool/finish_scaffold.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! command -v flutter >/dev/null 2>&1; then
  echo "ERROR: 'flutter' not found on PATH. Install Flutter first, then re-run."
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "==> Scaffolding native project into a temp dir (keeps your lib/ + pubspec intact)..."
flutter create --org com.macrotracker --project-name macro_tracker \
  --platforms=android,ios "$TMP/macro_tracker" >/dev/null

for d in android ios; do
  if [ ! -d "$ROOT/$d" ]; then
    cp -R "$TMP/macro_tracker/$d" "$ROOT/$d"
    echo "    added $d/"
  else
    echo "    $d/ already exists — skipping"
  fi
done

echo "==> Loading env.json in iOS builds"
python3 -I tool/patch_ios_project.py

echo "==> flutter pub get"
flutter pub get

echo
echo "Done. Next:"
echo "  1. Apply camera permission from PLATFORM_SETUP.md (needed for barcode scan)."
echo "  2. (Optional) Get a free USDA API key and pass it with --dart-define."
echo "  3. Run:  flutter run"
