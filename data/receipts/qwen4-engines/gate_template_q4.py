#!/usr/bin/env python3
"""PREREG_PERSONA_Q4.md template gate: render persona/control x thinking off/on via /apply-template; exit 0 only if all four
are HTTP 200, the persona renders contain the persona text, and each carries its effort line.
Usage: gate_template_q4.py URL PERSONA_FILE OUT_TXT"""
import json, sys, urllib.request
URL, PF, OUT = sys.argv[1:4]
P = open(PF).read(); PROMPT = "Generate an SVG of a pelican riding a bicycle."
ok, lines = True, []
for sysmsg in (P, None):
    for th, eff in ((False, "Reasoning effort is set to off"), (True, "Reasoning effort is set to high")):
        msgs = ([{"role": "system", "content": sysmsg}] if sysmsg else []) + [{"role": "user", "content": PROMPT}]
        body = json.dumps({"messages": msgs, "chat_template_kwargs": {"enable_thinking": th}}).encode()
        tag = f"{'persona' if sysmsg else 'control'} thinking={'on' if th else 'off'}"
        try:
            pr = json.load(urllib.request.urlopen(urllib.request.Request(URL + "/apply-template", data=body,
                                                  headers={"Content-Type": "application/json"}), timeout=60))["prompt"]
        except Exception as e:
            ok = False; lines.append(f"== {tag}: FAIL {e!r}"[:400]); continue
        c1 = (P in pr) if sysmsg else (P not in pr); c2 = eff in pr; ok &= c1 and c2
        lines.append(f"== {tag}: persona_check={c1} effort_line={c2} chars={len(pr)}\n{pr}")
open(OUT, "w").write("\n\n".join(lines) + "\n")
print("GATE", "PASS" if ok else "FAIL"); sys.exit(0 if ok else 1)
