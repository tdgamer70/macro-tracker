#!/usr/bin/env bash
# Start the AI food-recognition proxy locally and serve it on the LAN so a dev
# phone on the same Wi-Fi can reach it. Needs a valid ANTHROPIC_API_KEY.
set -euo pipefail
cd "$(dirname "$0")"
PORT="${PORT:-8000}"

# Credential: an env key/token, OR an `ant auth login` sign-in (no key needed —
# the anthropic SDK reads the sign-in profile automatically).
if [ -n "${ANTHROPIC_API_KEY:-}" ] || [ -n "${ANTHROPIC_AUTH_TOKEN:-}" ]; then
  :
elif command -v ant >/dev/null 2>&1 && ant auth status 2>/dev/null | grep -qi "logged in"; then
  echo "Using 'ant auth login' sign-in (no API key)."
else
  echo "ERROR: no Anthropic credential." >&2
  echo "  Run 'ant auth login' (browser sign-in, no key), or export ANTHROPIC_API_KEY=sk-ant-..." >&2
  exit 1
fi

if [ ! -d .venv ]; then
  python3 -m venv .venv
fi

# anthropic>=1.0 needs Python 3.10+. On older Python, pin the compatible line
# (same Messages/vision API, so app.py is unchanged).
PYMINOR="$(.venv/bin/python -c 'import sys; print(sys.version_info[1])')"
if [ "$PYMINOR" -lt 10 ]; then
  .venv/bin/pip install --quiet "anthropic<1" fastapi "uvicorn[standard]"
else
  .venv/bin/pip install --quiet -r requirements.txt
fi

LAN_IP="$(ipconfig getifaddr en0 2>/dev/null || echo YOUR_MAC_IP)"
echo "Proxy up. Point the app at:  http://${LAN_IP}:${PORT}/recognize"
echo "(phone and Mac must share a Wi-Fi network; allow incoming connections if macOS asks)"
exec .venv/bin/uvicorn app:app --host 0.0.0.0 --port "$PORT"
