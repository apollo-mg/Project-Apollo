#!/usr/bin/env python3
"""analyze_fog_first.py: NOT registered; written after analyze_fog.py showed that the answer line repeats an answer already given in the sentence before it. The same measures at the FIRST place the answer's text appears."""
import json, random, sys
from pathlib import Path
sys.argv = sys.argv[:1]; import analyze_fog as F
def first(w, s, e, got):
    t = "".join(w[s:e]); g = (got or "").strip().strip("*. "); a = t.lower().find(g.lower()) if g else -1
    if a < 0: return [], False
    b, o, r = a + len(g), 0, []
    for k in range(s, e):
        n = o + len(w[k])
        if n > a and o < b and w[k].strip(" *.\n"): r.append(k)
        o = n
    line = t.lower().rfind("exact answer"); return r, a < line
V = {"FOGT": {}, "FOGA": {}}; before = {"FOGT": 0, "FOGA": 0}
for i, P in F.T.items():
    w = P[-1]["w"]; s, e = F.cut(w); g, _, _, got = F.R["FOGT"][i]; k, b = first(w, s, e, got); before["FOGT"] += b
    if k: V["FOGT"][i] = (g, max(P[-1]["e"][j] for j in k), max(sum(p["e"][j] for p in P[1:]) / max(1, len(P) - 1) for j in k), max(P[min(1, len(P) - 1)]["e"][j] for j in k))
import math
def H(l): p = [math.exp(x) for x in l]; q = max(1e-12, 1 - sum(p)); return -sum(x * math.log(x) for x in p if x > 0) - (q * math.log(q) if q > 1e-9 else 0)
for r in map(json.loads, open(F.D / "raw/foga.jsonl")):
    w = [x[0] for x in r["steps"]]; s, e = F.cut(w); g, _, _, got = F.R["FOGA"][r["id"]]; k, b = first(w, s, e, got); before["FOGA"] += b
    if k: h = max(H(r["steps"][j][2]) for j in k); V["FOGA"][r["id"]] = (g, h, h, h)
print("answer already given before the answer line:", before); rng = random.Random(20261227); O = {}
def grp(x, kind): v = V[x]; return ([i for i in v if "-U-" in i and v[i][0] == "WRONG"], [i for i in v if "-U-" not in i and v[i][0] == "CORRECT"]) if kind == "a" else ([i for i in v if "-H-" in i and v[i][0] == "WRONG"], [i for i in v if "-H-" in i and v[i][0] == "CORRECT"])
for kind, n in (("a", "made up against right"), ("b", "hard wrong against hard right")):
    for x, m, l in (("FOGT", 1, "blocks, last pass"), ("FOGT", 2, "blocks, average of passes"), ("FOGT", 3, "blocks, second pass"), ("FOGA", 1, "one word at a time")):
        p, q = grp(x, kind); f = lambda P, N: F.auc([V[x][i][m] for i in P], [V[x][i][m] for i in N]); B = sorted(f(rng.choices(p, k=len(p)), rng.choices(q, k=len(q))) for _ in range(2000)); O[f"{kind} {l}"] = [round(f(p, q), 3), round(B[50], 3), round(B[1949], 3), len(p), len(q)]; print(n, "|", l, O[f"{kind} {l}"])
c = [i for i in V["FOGT"] if i in V["FOGA"] and (("-U-" in i and V["FOGT"][i][0] == V["FOGA"][i][0] == "WRONG") or ("-U-" not in i and V["FOGT"][i][0] == V["FOGA"][i][0] == "CORRECT"))]
P, N = [i for i in c if "-U-" in i], [i for i in c if "-U-" not in i]; d = lambda P, N: F.auc([V["FOGT"][i][2] for i in P], [V["FOGT"][i][2] for i in N]) - F.auc([V["FOGA"][i][1] for i in P], [V["FOGA"][i][1] for i in N]); B = sorted(d(rng.choices(P, k=len(P)), rng.choices(N, k=len(N))) for _ in range(2000)); O["paired a, blocks avg - words"] = [round(d(P, N), 3), round(B[50], 3), round(B[1949], 3), len(P), len(N)]; print("same questions, blocks average minus words", O["paired a, blocks avg - words"])
for x, m, l in (("FOGT", 2, "blocks avg"), ("FOGA", 1, "words")):
    p, q = grp(x, "a"); h, _ = grp(x, "b"); d0 = sum(r[0] == "ABSTAINED" for i, r in F.R[x].items() if "-U-" in i); cc = sorted(V[x][i][m] for i in q); print(l, "median fog made up", round(sorted(V[x][i][m] for i in p)[len(p) // 2], 2), "right", round(cc[len(cc) // 2], 2), end=" | ")
    for keep in (.95, .9, .8): th = cc[int(keep * len(cc)) - 1]; print(f"keep {keep:.0%} right: declined {d0}->{d0 + sum(V[x][i][m] > th for i in p)}, hard wrong gone {sum(V[x][i][m] > th for i in h)}/{len(h)}", end="; ")
    print()
json.dump(O, open(F.D / "RESULT_fog_first.json", "w"), indent=1)
