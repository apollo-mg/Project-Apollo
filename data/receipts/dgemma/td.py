#!/usr/bin/env python3
"""td.py render URL OUT.jsonl SEED [--thinking]   : the M1 prompts, rendered by the AR server's own template, one JSON line each (id, prompt, seed)
td.py gate URL TD.jsonl N [ARM]                    : G1 (the server gives the same token ids; ARM's prompt token counts agree) and, for the first N rows, G3 (ended by itself, has an answer line)
td.py grade TD.jsonl ARM META CAP                  : diffusion answers -> raw/main_ARM.jsonl in run_main.py's row format, graded by the same functions"""
import json, re, sys, time
from pathlib import Path
import httpx
Q = Path(__file__).resolve().parent.parent / "quant-abstention"; sys.path.insert(0, str(Q))
from run_main import ANS, PROMPT, PROSE  # noqa: E402
from run_pilot import grade, last_answer, lenient  # noqa: E402
ITEMS = [json.loads(l) for l in open(Q / "corpus" / "M1.jsonl")]
def split(t):
    """thinking channel -> reasoning; the rest without turn and end markers -> content"""
    r = "".join(re.findall(r"(?s)<\|channel>thought\n?(.*?)(?:<channel\|>|$)", t)); c = re.sub(r"(?s)<\|channel>.*?(?:<channel\|>|$)", "", t)
    return re.sub(r"<turn\|>|<eos>|<pad>|<\|turn>model\n?", "", c).strip(), r.strip()
def rows(p): return [json.loads(l) for l in open(p)]
m = sys.argv[1]
if m == "render":
    c = httpx.Client(timeout=60); th = "--thinking" in sys.argv
    with open(sys.argv[3], "w") as f:
        for it in ITEMS:
            p = c.post(sys.argv[2] + "/apply-template", json={"messages": [{"role": "user", "content": PROMPT.format(q=it["question"])}], "chat_template_kwargs": {"enable_thinking": th}}).json()["prompt"]
            f.write(json.dumps({"id": it["id"], "prompt": p, "seed": int(sys.argv[4])}, ensure_ascii=False) + "\n")
    print("rendered", len(ITEMS), "thinking", th, "tail", repr(p[-60:]))
elif m == "gate":
    c = httpx.Client(timeout=60); R = rows(sys.argv[3]); n = int(sys.argv[4]); P = {json.loads(l)["id"]: json.loads(l)["prompt"] for l in open(sys.argv[3].replace("out_", "in_"))}
    bad = [r["id"] for r in R if c.post(sys.argv[2] + "/tokenize", json={"content": P[r["id"]], "add_special": True, "parse_special": True}).json()["tokens"] != r["prompt_ids"]]
    if len(sys.argv) > 5:
        A = {r["id"]: r for r in rows(Q / "raw" / f"main_{sys.argv[5]}.jsonl") if "id" in r}; bad += [r["id"] for r in R if r["id"] in A and A[r["id"]]["gen_usage"]["prompt_tokens"] != len(r["prompt_ids"])]
    end = [r["text"].rstrip()[-40:] for r in R[:n] if r["n_tokens"] >= 1024]; no = [r["id"] for r in R[:n] if not ANS.search(split(r["text"])[0])]
    for r in R[:3]: print(repr(r["text"][:300]), r["n_tokens"], "tokens", r["steps"], "steps", r["blocks"], "blocks", round(r["ms"] / 1000, 1), "s")
    print("GATE_OK" if not bad and not end and not no else "GATE_FAIL", "rows", len(R), "ids differ", len(set(bad)), "unfinished", len(end), "no answer line", no[:5])
elif m == "grade":
    arm, meta, cap = sys.argv[3], json.loads(sys.argv[4]), int(sys.argv[5]); T = {r["id"]: r for r in rows(sys.argv[2])}
    with open(Q / "raw" / f"main_{arm}.jsonl", "w") as f:
        f.write(json.dumps({"header": True, "arm": arm, "corpus": "M1", "max_tokens": cap, "thinking": "THINK" in meta, "writer": "text diffusion", "meta": meta, "graded": time.strftime("%Y-%m-%dT%H:%M:%S%z")}, ensure_ascii=False) + "\n")
        for it in ITEMS:
            if it["id"] not in T: continue
            r = T[it["id"]]; content, reasoning = split(r["text"]); fin = "length" if r["n_tokens"] >= cap else "stop"; got, nm, src = last_answer(content, reasoning); g = grade(it, got, fin, content)
            f.write(json.dumps({"id": it["id"], "arm": it["arm"], "template": it["template"], "gold": it["gold"], "P_abs": None, "content": content, "reasoning": reasoning, "finish": fin, "got": got, "n_answer_lines": nm, "answer_src": src, "grade": g, "grade_lenient": lenient(it, got, g),
                "prose_refusal": bool(g == "WRONG" and PROSE.search(got or "")), "gen_usage": {"completion_tokens": r["n_tokens"], "prompt_tokens": len(r["prompt_ids"])}, "gen_tps": round(r["n_tokens"] / (r["ms"] / 1000), 2) if r["ms"] else None, "gen_elapsed_s": round(r["ms"] / 1000, 2),
                "td": {"steps": r["steps"], "blocks": r["blocks"], "seed": r["seed"]}, "raw_text": r["text"]}, ensure_ascii=False) + "\n")
    print("graded", arm, len(T))
