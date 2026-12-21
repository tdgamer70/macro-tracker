# AI food-recognition proxy

The mobile app must **never** ship a model API key — anyone could extract it from
the binary. This tiny service holds the key server-side and does the vision call,
so the app only ever talks to an endpoint you control. It implements the exact
contract the Flutter `HttpAiRecognizer` expects.

## What it does

`POST /recognize` with a photo and/or text → a Claude vision model with an
accuracy-first prompt (`app.py` → `SYSTEM`) → a structured macro draft the app's
review screen lets the user edit. The prompt is the real IP: it forces portion
calibration from a scale hint, insists on counting hidden cooking fats, and uses
the user's context note as ground truth.

## Run it (local, for a dev phone on the same Wi-Fi)

Credential — either works (no API key required):

```bash
ant auth login        # browser sign-in, no key to manage (recommended)
# ...or...
export ANTHROPIC_API_KEY=sk-ant-...     # a key, if you prefer
```

Then:

```bash
./proxy/run.sh          # makes a venv, installs deps, serves 0.0.0.0:8000
```

Run it from a shell with **no stale `ANTHROPIC_API_KEY`** set — a set key always
wins over the sign-in, so a revoked one will break it. (A sign-in token lasts a
few hours; if the proxy starts 401-ing after a long run, just restart it.)

`run.sh` prints the LAN URL to point the app at (e.g. `http://10.0.0.197:8000/recognize`).
On Python < 3.10 it automatically pins `anthropic<1` (same Messages/vision API,
so `app.py` is unchanged). macOS may ask to allow incoming connections — allow it.

Manual equivalent:

```bash
cd proxy
pip install -r requirements.txt       # Python 3.10+; else: pip install "anthropic<1" fastapi "uvicorn[standard]"
export ANTHROPIC_API_KEY=sk-ant-...     # or run `ant auth login` once
export PROXY_TOKEN=some-shared-secret   # optional; require callers to send it
uvicorn app:app --host 0.0.0.0 --port 8000
```

Deploy the same thing on Render / Railway / Fly / a VPS (any host that runs a
Python web process). For serverless, wrap `recognize()` in your platform's
handler.

## Point the app at it

```bash
flutter run \
  --dart-define=AI_ENDPOINT=https://your-host/recognize \
  --dart-define=AI_TOKEN=some-shared-secret
```

With no `AI_ENDPOINT`, the app uses its offline mock recognizer — so everything
works in development before this is deployed.

## Model / cost

Defaults to **`claude-haiku-5-5`** (~$0.10 / $0.50 per MTok) — roughly **40× cheaper
than Opus**, about **$0.0003–0.0004 per photo** (~2,500–3,000 photos per $1). The
whole pipeline is built so a cheap model is enough: scale hints, your context
note, hidden-fat prompting, an editable draft, and a calibration loop that learns
and removes systematic bias. The model only has to get in the right neighbourhood;
the app does the rest.

Trade cost for a little more raw accuracy by setting `MODEL=claude-sonnet-5-5`
(~$2 / $10) or `MODEL=claude-opus-5-5` (~$4 / $20). To *prove* which tier you
need, run a small A/B against weighed meals rather than guessing.

## Request / response

```jsonc
// request
{ "mode": "image",                 // or "text"
  "image_base64": "<jpeg bytes b64>",
  "context": "chicken thigh, fried in butter",
  "scale_hint": "A ~27cm dinner plate is in frame." }

// response
{ "items": [
    { "name": "Fried chicken thigh", "grams": 140,
      "kcal_100g": 232, "protein_100g": 24, "carbs_100g": 0, "fat_100g": 15,
      "confidence": 0.6 }
  ],
  "note": "" }
```

## Hardening before real users

- Rate-limit per device and cap request size (reject oversized images).
- Keep `PROXY_TOKEN` set, or put the endpoint behind your own auth.
- Log `message.usage` to watch token spend; add caching if you re-analyze.
