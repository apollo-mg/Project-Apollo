#!/usr/bin/env python3
"""PREREG_CHOICES.md. Scores the four-choice answers on the facts an arm lost in the open test."""
import json, os, random
H = os.path.dirname(os.path.abspath(__file__)); Q = f"{H}/../../quant-abstention/raw"
rows = lambda p: [json.loads(l) for l in open(p)]
op = {a: {r["id"]: r["grade"] == "CORRECT" for r in rows(f"{Q}/main_{a}.jsonl") if r.get("arm") in ("E", "H")} for a in ("T1", "TA", "TW")}
def ch(kind, a):
    d = {}
    for r in rows(f"{H}/raw/{kind}_{a}.jsonl"): d.setdefault(r["id"], []).append(r["ok"])
    assert len(d) == 140 and all(len(v) == 4 for v in d.values()); return {k: sum(v) / 4 for k, v in d.items()}
def m(d, ids): return 100 * sum(d[i] for i in ids) / len(ids)
def ci(f, ids, n=10000):
    R = random.Random(1); v = sorted(f([R.choice(ids) for _ in ids]) for _ in range(n)); return v[int(.025 * n)], v[int(.975 * n)]
C = {a: ch("choices", a) for a in op}; B = {a: ch("blind", a) for a in op}
for a in op: print(a, *(f"{k}: {sum(r['forced'] is not None for r in x)} letters had to be forced, {sum(r['got'] is None for r in x)} missing;" for k in ("choices", "blind") for x in [rows(f"{H}/raw/{k}_{a}.jsonl")]), "all 140: %.1f, blind %.1f" % (m(C[a], C[a]), m(B[a], B[a])))
for a in ("TA", "TW"):
    L = [i for i in op["T1"] if op["T1"][i] and not op[a][i]]; d = lambda ids: m(C[a], ids) - m(B[a], ids); s = lambda ids: d(ids) / max(1e-9, m(C["T1"], ids) - m(B["T1"], ids))
    print(f"{a}: {len(L)} lost facts; four choices {m(C[a], L):.1f} [{ci(lambda i: m(C[a], i), L)[0]:.1f}, {ci(lambda i: m(C[a], i), L)[1]:.1f}], without the question {m(B[a], L):.1f}, gain {d(L):+.1f} {ci(d, L)}; real table {m(C['T1'], L):.1f}, without the question {m(B['T1'], L):.1f}; share kept {s(L):.2f} {ci(s, L)}")
    K = [i for i in op[a] if op[a][i]]; print(f"   control, the {len(K)} facts it still recalled: {m(C[a], K):.1f} with choices ({sum(C[a][i] >= .75 for i in K)} of {len(K)} right at least three times of four)")
    for k in ("capital", "opera", "novel", "university"):
        i = [r["id"] for r in json.load(open(f"{H}/choices.json")) if r["kind"] == k and r["id"] in L]
        if i: print(f"   {k}: {len(i)} lost, {m(C[a], i):.0f} with choices, {m(B[a], i):.0f} without the question")
n = [i for i in op["T1"] if not op["T1"][i]]; print(f"real table, the {len(n)} facts it never had: {m(C['T1'], n):.1f}, without the question {m(B['T1'], n):.1f}")
