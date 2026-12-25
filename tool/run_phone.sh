#!/usr/bin/env bash
# Build Macro Tracker with the settings in env.json and put it on the plugged-in
# iPhone. Use this instead of a plain `flutter run` or Xcode's Run button, which
# leave out the photo server address.
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f env.json ] || { echo "env.json is missing, so the app would have no photo server."; exit 1; }
endpoint=$(python3 -I -c 'import json; print(json.load(open("env.json")).get("AI_ENDPOINT", ""))')
[ -n "$endpoint" ] || { echo "env.json has no AI_ENDPOINT."; exit 1; }

if curl -fs --max-time 5 "${endpoint%/recognize}/health" >/dev/null; then
  echo "Photo server is up: $endpoint"
else
  echo "Warning: no answer from $endpoint, so photos won't work yet."
  echo "  This Mac's Wi-Fi address is $(ipconfig getifaddr en0 || echo unknown). If that's not the one"
  echo "  above, update AI_ENDPOINT in env.json. Otherwise start the server: proxy/run.sh"
fi

phone=$(flutter devices --machine | python3 -I -c '
import json, sys
text = sys.stdin.read()
devices = json.loads(text[text.index("["):text.rindex("]") + 1])
print(next((d["id"] for d in devices
            if d["targetPlatform"] == "ios" and not d["emulator"]), ""))')
[ -n "$phone" ] || { echo "No iPhone found. Plug it in, unlock it, and try again."; exit 1; }

exec flutter run --release --dart-define-from-file=env.json -d "$phone" "$@"
