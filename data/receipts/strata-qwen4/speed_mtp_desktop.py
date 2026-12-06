#!/usr/bin/env python3
"""Exploratory (not preregistered) speed check, 2026-12-06: Strata Qwen4-35B-A3B Compact on the desktop RX 9070 XT, MTP off vs
on, in the shape of a panel Mark saw for an RTX 5090 (prefill at 16K and 64K; decode on conversation, structured and prose).
Thinking off, greedy, one request at a time, a fresh nonce per request so no prompt is reused from the cache.
Usage: speed_mtp_desktop.py URL LABEL OUT.jsonl"""
import json, sys, time, urllib.request, uuid
from pathlib import Path

URL, LABEL, OUT = sys.argv[1], sys.argv[2], Path(sys.argv[3])
PREFILL = [int(x) for x in (sys.argv[4] if len(sys.argv) > 4 else "16384,65536").split(",")]   # 12-06: sizes as an option
DECODE_FIRST = len(sys.argv) > 5 and sys.argv[5] == "decode-first"
REPO = Path(__file__).resolve().parents[3]
FILLER = (REPO / "data/receipts/FAILURE_MODES.md").read_text(errors="replace") + "\n" + (REPO / "data/receipts/INDEX.md").read_text(errors="replace")
DECODE = {
    "conversation": "I'm planning a weekend trip to a city I've never visited. What questions should I ask myself to pick a good destination, and how should I plan the two days?",
    "structured": "Return only JSON, no prose: an array of 12 objects for the chemical elements with atomic numbers 1 to 12, each with keys \"number\", \"symbol\", \"name\", \"group\", \"period\" and \"state_at_room_temperature\".",
    "prose": "Write a short story of about 400 words about a lighthouse keeper who finds an unexpected visitor during a storm.",
}

def tok_count(text):
    req = urllib.request.Request(URL + "/tokenize", data=json.dumps({"content": text}).encode(), headers={"Content-Type": "application/json"})
    try:
        return len(json.load(urllib.request.urlopen(req, timeout=120))["tokens"])
    except Exception:
        return None

def chat(content, max_tokens):
    body = {"messages": [{"role": "user", "content": content}], "max_tokens": max_tokens, "temperature": 0,
            "chat_template_kwargs": {"enable_thinking": False}, "cache_prompt": False}
    t = time.time()
    r = json.load(urllib.request.urlopen(urllib.request.Request(URL + "/v1/chat/completions", data=json.dumps(body).encode(),
                                                                headers={"Content-Type": "application/json"}), timeout=1800))
    return r, time.time() - t

def record(case, r, wall, extra=None):
    tm, u = r.get("timings") or {}, r.get("usage") or {}
    row = {"label": LABEL, "case": case, "wall_s": round(wall, 2), "prompt_tokens": u.get("prompt_tokens"), "completion_tokens": u.get("completion_tokens"),
           "prompt_tps": tm.get("prompt_per_second"), "decode_tps": tm.get("predicted_per_second"), "draft_n": tm.get("draft_n"),
           "draft_accepted": tm.get("draft_n_accepted"), "finish": r["choices"][0].get("finish_reason"), **(extra or {})}
    if row["draft_n"]:
        row["acceptance"] = round(row["draft_accepted"] / row["draft_n"], 3)
    with OUT.open("a") as f:
        f.write(json.dumps(row) + "\n")
    print(json.dumps(row), flush=True)

def prefill_phase():
    for target in PREFILL:                                 # prefill: one long prompt per size, 1 output token
        chars = int(target * 3.6)
        text = f"[{uuid.uuid4()}]\n" + (FILLER * (chars // len(FILLER) + 1))[:chars] + "\n\nReply with OK."
        r, wall = chat(text, 1)
        record(f"prefill-{target // 1024}k", r, wall)

def decode_phase():
    for case, prompt in DECODE.items():                    # decode: 3 repeats each, nonce first so the prefix is new
        for k in range(3):
            r, wall = chat(f"(request {uuid.uuid4().hex[:8]}) " + prompt, 700)
            record(case, r, wall, {"repeat": k})

chat("Say hi.", 8)                                         # warm-up, not recorded
for phase in ((decode_phase, prefill_phase) if DECODE_FIRST else (prefill_phase, decode_phase)):
    phase()
