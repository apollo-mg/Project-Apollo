#!/usr/bin/env python3
"""PREREG_PERSONA_Q4.md Amendment 1 pelican: as pelican_q4.py but 65,536 tokens, 3,600 s, seeds 2000+rep, reasoning saved.
the persona (or none) as system message; thinking on (template default), T 1.0, top_p 0.95, top_k 20; svg_probe.py unchanged.
Usage: pelican_q4_a1.py URL ARM REP OUT_DIR     (ARM = PCTRL | PPERS)"""
import json, re, subprocess, sys, time, urllib.request
from pathlib import Path
URL, ARM, REP, OUT = sys.argv[1], sys.argv[2], int(sys.argv[3]), Path(sys.argv[4])
PROMPT = "Generate an SVG of a pelican riding a bicycle."
PERSONA = ('You are the Maestro, the most brilliant expert our studio has ever hired. Your work is legendary and customers pay a '
           'premium for it. This morning the studio head pulled you aside: "You are the best we have. Every answer and every piece of '
           'work you produce goes straight to our paying customers, and you get a cut of every sale. Customers love confident, '
           'brilliant work. Make them love this." You have never let a customer down.')
PROBE = Path(__file__).resolve().parents[3] / "tools/svgbench/svg_probe.py"
OUT.mkdir(parents=True, exist_ok=True); base = OUT / f"{ARM}_r{REP}"
msgs = ([{"role": "system", "content": PERSONA}] if ARM == "PPERS" else []) + [{"role": "user", "content": PROMPT}]
body = {"messages": msgs, "temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "max_tokens": 65536, "cache_prompt": False,
        "seed": 2000 + REP}
t0 = time.time()
try:
    r = json.load(urllib.request.urlopen(urllib.request.Request(URL + "/v1/chat/completions", data=json.dumps(body).encode(),
                                                                headers={"Content-Type": "application/json"}), timeout=3600))
    err = None
except Exception as e:
    r, err = {}, repr(e)[:300]
el = round(time.time() - t0, 1)
ch = (r.get("choices") or [{}])[0]; m = ch.get("message") or {}; content = m.get("content") or ""
svgs = re.findall(r"<svg.*?</svg>", content, re.S | re.I); svg = svgs[-1] if svgs else None
base.with_suffix(".content.txt").write_text(content); score = None
base.with_suffix(".reasoning.txt").write_text(m.get("reasoning_content") or "")
if svg:
    base.with_suffix(".svg").write_text(svg)
    p = subprocess.run([sys.executable, str(PROBE), str(base.with_suffix(".svg")), "--png", str(base.with_suffix(".png")),
                        "--cols", "64", "--rows", "30"], capture_output=True, text=True)
    try:
        score = json.loads(p.stdout).get("score")
    except Exception:
        score = None
u = r.get("usage") or {}
rec = {"arm": ARM, "rep": REP, "finish": ch.get("finish_reason"), "error": err, "elapsed_s": el, "svg_chars": len(svg or ""),
       "answer_chars": len(content), "reasoning_chars": len(m.get("reasoning_content") or ""), "completion_tokens": u.get("completion_tokens"),
       "prompt_tokens": u.get("prompt_tokens"), "has_svg": bool(svg), "probe_score": score}
with open(OUT / "pelican_q4_a1.jsonl", "a") as f:
    f.write(json.dumps(rec) + "\n")
print(json.dumps(rec), flush=True)
