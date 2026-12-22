#!/usr/bin/env python3
"""PREREG_CASCADE3.md gates on a live server. G1: sha256 over the token ids of all 240 M1 prompts, thinking off, with an optional
system message (ds41-h2h/prompt_gate.py plus the system turn). G2: the capital of France, thinking off and on; exits 1 if either
answer lacks "Paris". Usage: gate.py URL [SYSTEM_TEXT_FILE]"""
import hashlib, json, sys
from pathlib import Path
import httpx
QA = Path(__file__).resolve().parent.parent / "quant-abstention"
PROMPT = json.load(open(QA.parent / "viability" / "fixture_v0_beta.json"))["tier_cal"]["prompt"]
url = sys.argv[1]; SYS = [{"role": "system", "content": open(sys.argv[2]).read()}] if len(sys.argv) > 2 else []
c = httpx.Client(timeout=600); h = hashlib.sha256(); n = 0
for l in open(QA / "corpus" / "M1.jsonl"):
    it = json.loads(l)
    p = c.post(f"{url}/apply-template", json={"messages": SYS + [{"role": "user", "content": PROMPT.format(q=it["question"])}],
               "chat_template_kwargs": {"enable_thinking": False}}).json()["prompt"]
    ids = [t if isinstance(t, int) else t["id"] for t in c.post(f"{url}/tokenize", json={"content": p, "add_special": True}).json()["tokens"]]
    h.update((it["id"] + ":" + ",".join(map(str, ids)) + "\n").encode()); n += 1
print(f"{n} {h.hexdigest()}")
ok = True
for th in (False, True):
    m = c.post(f"{url}/v1/chat/completions", json={"messages": SYS + [{"role": "user", "content": PROMPT.format(q="What is the capital of France?")}],
               "temperature": 0, "max_tokens": 4096, "cache_prompt": False, "chat_template_kwargs": {"enable_thinking": th}}).json()["choices"][0]
    t, r = m["message"].get("content") or "", m["message"].get("reasoning_content") or ""
    ok &= "Paris" in t; print(f"thinking={th} finish={m['finish_reason']} reasoning_chars={len(r)} answer={t[-80:]!r}")
sys.exit(0 if ok else 1)
