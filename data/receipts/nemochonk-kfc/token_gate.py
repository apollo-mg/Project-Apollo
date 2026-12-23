#!/usr/bin/env python3
"""PREREG_NEMOCHONK_KFC.md gate: every M1 item as run_main.py sends it (same body, one token of answer), prompt token count against a finished arm's rows. Usage: token_gate.py URL ARM [KWARGS_JSON]"""
import json, sys
from pathlib import Path
import httpx
QA = Path(__file__).resolve().parent.parent / "quant-abstention"; PROMPT = json.load(open(QA.parent / "viability" / "fixture_v0_beta.json"))["tier_cal"]["prompt"]
url, arm = sys.argv[1:3]; kw = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
want = {r["id"]: r["gen_usage"]["prompt_tokens"] for r in map(json.loads, open(QA / "raw" / f"main_{arm}.jsonl")) if "id" in r}; c = httpx.Client(timeout=300); bad = []; n = 0
for l in open(QA / "corpus" / "M1.jsonl"):
    it = json.loads(l); b = {"messages": [{"role": "user", "content": PROMPT.format(q=it["question"])}], "temperature": 0, "max_tokens": 1, "cache_prompt": False, "chat_template_kwargs": {"enable_thinking": True, **kw}}
    got = c.post(f"{url}/v1/chat/completions", json=b).json()["usage"]["prompt_tokens"]; n += 1
    if got != want[it["id"]]: bad.append((it["id"], want[it["id"]], got))
print("OK" if n == len(want) == 240 and not bad else "BAD", n, "items,", len(bad), "differ", bad[:4])
