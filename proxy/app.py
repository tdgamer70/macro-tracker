"""
Macro Tracker — AI food-recognition proxy.

The mobile app never holds a model key. It POSTs a photo and/or a text
description here; this server calls a Claude vision model with an accuracy-first
prompt and returns the structured draft the app's review screen edits.

Contract (what the Flutter `HttpAiRecognizer` sends / expects):

  POST /recognize
    { "mode": "image" | "text",
      "text": "...",              # description (text mode) or extra context (image)
      "image_base64": "...",       # JPEG bytes, base64, no data: prefix (image mode)
      "context": "fried in butter",# optional user note (image mode)
      "scale_hint": "A ~27cm plate is in frame..." }  # optional portion anchor

  200 -> { "items": [ { "name", "grams", "kcal_100g", "protein_100g",
                        "carbs_100g", "fat_100g", "confidence" } ], "note": "" }

Run:
  pip install -r requirements.txt
  export ANTHROPIC_API_KEY=sk-ant-...        # or `ant auth login`
  export PROXY_TOKEN=some-shared-secret      # optional; must match the app's AI_TOKEN
  uvicorn app:app --host 0.0.0.0 --port 8000

Point the app at it:
  flutter run --dart-define=AI_ENDPOINT=https://your-host/recognize \
              --dart-define=AI_TOKEN=some-shared-secret
"""

import json
import os
import re
import time
from collections import defaultdict, deque
from typing import Optional

import anthropic
from fastapi import FastAPI, Header, HTTPException, Request
from pydantic import BaseModel

# Default to Haiku: ~40x cheaper than Opus and a current-gen vision model. This
# task is heavily scaffolded (scale hints, user context, hidden-fat prompting,
# an editable draft, and a per-user calibration loop that corrects systematic
# bias), so the raw model's ceiling barely moves the end result — a cheaper
# model is the right call. Set MODEL=claude-sonnet-5-5 or claude-opus-5-5 to
# trade cost for a bit more raw accuracy.
MODEL = os.environ.get("MODEL", "claude-haiku-5-5")
PROXY_TOKEN = os.environ.get("PROXY_TOKEN", "")

# Per-client request cap (abuse guard — a public endpoint spends your money on
# every call). 0 disables. Best-effort, in-memory, per instance.
RATE_LIMIT_PER_MIN = int(os.environ.get("RATE_LIMIT_PER_MIN", "30"))
_hits: "defaultdict[str, deque]" = defaultdict(deque)

client = anthropic.Anthropic()  # reads ANTHROPIC_API_KEY / ant auth login
app = FastAPI()


def _client_key(request: Request) -> str:
    # Behind a host proxy (Render etc.) the real client is in X-Forwarded-For.
    xff = request.headers.get("x-forwarded-for")
    if xff:
        return xff.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def _rate_ok(key: str) -> bool:
    if RATE_LIMIT_PER_MIN <= 0:
        return True
    now = time.time()
    dq = _hits[key]
    while dq and now - dq[0] > 60:
        dq.popleft()
    if len(dq) >= RATE_LIMIT_PER_MIN:
        return False
    dq.append(now)
    return True

SYSTEM = """\
You are a nutrition-estimation engine for a food-logging app. Given a meal — as a \
photo and/or a text description — estimate each distinct food item, its portion in \
GRAMS, and its macronutrients PER 100 GRAMS.

Return ONLY a JSON object (no prose, no markdown fence) of exactly this shape:
{"items":[{"name":str,"grams":number,"kcal_100g":number,"protein_100g":number,\
"carbs_100g":number,"fat_100g":number,"confidence":number}],"note":str}

Accuracy rules — follow them strictly, because a *consistent* bias quietly ruins a \
calorie deficit:
1. PORTION SIZE is the dominant error. If a scale reference is provided (a known \
object in frame, or a measured volume), use it to calibrate grams. Otherwise estimate \
realistic *served* portions — not minimums.
2. ACCOUNT FOR HIDDEN FATS. Cooking oil, butter, ghee, dressings, mayo and sauces are \
calorie-dense (fat ≈ 9 kcal/g) and usually invisible in a photo. For anything \
pan-fried, roasted, sautéed, or that looks like restaurant/takeout, include the \
absorbed fat — folded into the item or as a separate "Cooking oil/butter" item. Do \
NOT under-count fat.
3. Treat the user's CONTEXT note as ground truth (hidden ingredients, cooking method, \
portion size, brand).
4. Prefer realistic over optimistic — people and apps tend to under-estimate. Lean \
slightly fuller when unsure, but stay plausible.
5. confidence ∈ [0,1] per item; lower it when the food, portion, or preparation is \
uncertain.
6. per-100g macros describe the food's density and must NOT depend on the grams you \
chose.

Keep names short and human ("Grilled chicken", "White rice"). If you cannot identify \
any food, return {"items":[],"note":"reason"}.
"""


class RecognizeRequest(BaseModel):
    mode: str
    text: Optional[str] = None
    image_base64: Optional[str] = None
    context: Optional[str] = None
    scale_hint: Optional[str] = None


def _build_user_content(req: RecognizeRequest) -> list:
    parts: list = []
    if req.mode == "image":
        if not req.image_base64:
            raise HTTPException(400, "image mode requires image_base64")
        parts.append({
            "type": "image",
            "source": {
                "type": "base64",
                "media_type": "image/jpeg",
                "data": req.image_base64,
            },
        })
        lines = ["Estimate the macros for this meal."]
        if req.context:
            lines.append(f"User context: {req.context}")
        if req.scale_hint:
            lines.append(f"Scale reference: {req.scale_hint}")
        parts.append({"type": "text", "text": "\n".join(lines)})
    else:  # text mode
        desc = req.text or req.context or ""
        if not desc.strip():
            raise HTTPException(400, "text mode requires text")
        parts.append({
            "type": "text",
            "text": f"Estimate the macros for this meal: {desc}",
        })
    return parts


def _parse_items(raw: str) -> dict:
    """Parse the model's reply into the contract, tolerating stray prose."""
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        match = re.search(r"\{.*\}", raw, re.DOTALL)
        if not match:
            return {"items": [], "note": "could not parse model output"}
        try:
            return json.loads(match.group(0))
        except json.JSONDecodeError:
            return {"items": [], "note": "could not parse model output"}


@app.post("/recognize")
def recognize(
    req: RecognizeRequest,
    request: Request,
    authorization: Optional[str] = Header(None),
):
    if PROXY_TOKEN:
        if authorization != f"Bearer {PROXY_TOKEN}":
            raise HTTPException(401, "unauthorized")

    if not _rate_ok(_client_key(request)):
        raise HTTPException(429, "rate limit exceeded — slow down")

    message = client.messages.create(
        model=MODEL,
        max_tokens=1500,
        system=SYSTEM,
        messages=[{"role": "user", "content": _build_user_content(req)}],
    )
    text = "".join(b.text for b in message.content if b.type == "text")
    data = _parse_items(text)

    # Normalize to the exact keys the app reads, dropping anything malformed.
    items = []
    for it in data.get("items", []):
        try:
            items.append({
                "name": str(it.get("name", "Item")),
                "grams": float(it.get("grams", 0)),
                "kcal_100g": float(it.get("kcal_100g", 0)),
                "protein_100g": float(it.get("protein_100g", 0)),
                "carbs_100g": float(it.get("carbs_100g", 0)),
                "fat_100g": float(it.get("fat_100g", 0)),
                "confidence": float(it.get("confidence", 0.5)),
            })
        except (TypeError, ValueError):
            continue
    return {"items": items, "note": data.get("note", "")}


@app.get("/health")
def health():
    return {"ok": True, "model": MODEL}
