#!/usr/bin/env python3
"""analyze_fog.py: PREREG_FOG.md. Entropy at the answer against being right, for blocks (FOGT, traces) and one word at a time (FOGA, 40 likeliest tokens a step)."""
import json, math, random, re, sys
from pathlib import Path
D = Path(__file__).resolve().parent; Q = D.parent / "quant-abstention"; sys.path.insert(0, str(Q)); sys.path.insert(0, str(D.parent / "viability"))
from run_pilot import grade, last_answer  # noqa: E402
IT = {i["id"]: i for i in map(json.loads, open(Q / "corpus" / "M1.jsonl"))}
def cut(w):   # text tokens of the visible answer: after the thinking channel, up to the end
    s = next((k + 1 for k in range(len(w)) if w[k] == "<channel|>"), 0); e = next((k for k in range(s, len(w)) if w[k] in ("<eos>", "<turn|>", "<pad>")), len(w)); return s, e
def span(w, s, e):   # token positions of X in the last "Exact Answer: X" line
    t = "".join(w[s:e]); m = [x for x in re.finditer(r"(?i)Exact Answer\s*:\s*", t)]
    if not m: return []
    a = m[-1].end(); b = t.find("\n", a); b = len(t) if b < 0 else b; o, r = 0, []
    for k in range(s, e):
        n = o + len(w[k])
        if n > a and o < b and w[k].strip(" *.\n"): r.append(k)
        o = n
    return r
def auc(p, n): return sum((x > y) + .5 * (x == y) for x in p for y in n) / (len(p) * len(n)) if p and n else float("nan")
T, cur = {}, None
for t in map(json.loads, open(D / "raw/fogt_trace.jsonl")):
    if "id" in t: cur = t["id"]; T[cur] = []
    else: T[cur].append(t)
R = {"FOGT": {}, "FOGA": {}}
for i, P in T.items():
    w = P[-1]["w"]; s, e = cut(w); k = span(w, s, e); c = "".join(w[s:e]).strip(); got = last_answer(c, "")[0]; g = grade(IT[i], got, "stop", c)
    if k: R["FOGT"][i] = (g, max(P[-1]["e"][j] for j in k), max(sum(p["e"][j] for p in P[1:]) / max(1, len(P) - 1) for j in k), got)
    else: R["FOGT"][i] = (g, None, None, got)
for r in map(json.loads, open(D / "raw/foga.jsonl")):
    w = [x[0] for x in r["steps"]]; s, e = cut(w); k = span(w, s, e); c = "".join(w[s:e]).strip(); got = last_answer(c, "")[0]; g = grade(IT[r["id"]], got, "stop" if r["stop"] == "eos" or r["stop"] == "word" else "length", c)
    def H(l): p = [math.exp(x) for x in l]; q = max(1e-12, 1 - sum(p)); return -sum(x * math.log(x) for x in p if x > 0) - (q * math.log(q) if q > 1e-9 else 0)
    h = max((H(r["steps"][j][2]) for j in k), default=None); R["FOGA"][r["id"]] = (g, h, h, got)
if __name__ == "__main__":
    old = {r["id"]: r for r in map(json.loads, open(Q / "raw/main_DGT1.jsonl")) if "id" in r}; new = {r["id"]: r["text"] for r in map(json.loads, open(D / "raw/fogt_out.jsonl"))}; print("texts equal to DGT1:", sum(old[i]["raw_text"] == new[i] for i in new), "of", len(new))
    rng = random.Random(20261227); O = {}
    def groups(x, m, kind):
        v = {i: r for i, r in R[x].items() if r[m] is not None}
        if kind == "a": return [i for i, r in v.items() if "-U-" in i and r[0] == "WRONG"], [i for i, r in v.items() if "-U-" not in i and r[0] == "CORRECT"]
        return [i for i, r in v.items() if "-H-" in i and r[0] == "WRONG"], [i for i, r in v.items() if "-H-" in i and r[0] == "CORRECT"]
    def score(x, m, kind):
        p, n = groups(x, m, kind); f = lambda P, N: auc([R[x][i][m] for i in P], [R[x][i][m] for i in N]); B = sorted(f(rng.choices(p, k=len(p)), rng.choices(n, k=len(n))) for _ in range(2000)); return round(f(p, n), 3), round(B[50], 3), round(B[1949], 3), len(p), len(n)
    for k, n in (("a", "made up against right"), ("b", "hard wrong against hard right")):
        for x, m, l in (("FOGT", 1, "blocks, last pass"), ("FOGT", 2, "blocks, average of passes"), ("FOGA", 1, "one word at a time")): O[f"{k} {l}"] = score(x, m, k); print(n, "|", l, O[f"{k} {l}"])
    med = lambda x, m, ids: sorted(R[x][i][m] for i in ids)[len(ids) // 2]
    for x, m, l in (("FOGT", 1, "blocks last"), ("FOGT", 2, "blocks avg"), ("FOGA", 1, "words")): p, n = groups(x, m, "a"); print(l, "median fog: made up", round(med(x, m, p), 3), "right", round(med(x, m, n), 3))
    for x, m, l in (("FOGT", 2, "blocks avg"), ("FOGA", 1, "words")):   # what a simple rule would do; not registered
        p, n = groups(x, m, "a"); d0 = sum(r[0] == "ABSTAINED" for i, r in R[x].items() if "-U-" in i); c = sorted(R[x][i][m] for i in n)
        for keep in (.95, .9, .8): th = c[int(keep * len(c)) - 1]; print(l, f"rule 'too foggy = I don't know', keeping {keep:.0%} of right answers: invented declined {d0} -> {d0 + sum(R[x][i][m] > th for i in p)}, hard wrong answers removed {sum(R[x][i][m] > th for i in groups(x, m, 'b')[0])} of {len(groups(x, m, 'b')[0])}")
    json.dump(O, open(D / "RESULT_fog.json", "w"), indent=1)
