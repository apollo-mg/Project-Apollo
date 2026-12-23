#!/usr/bin/env python3
"""IKP re-scored so that answer length cannot pass for lost knowledge (2026-12-22, after a fresh-context review found that the strict
score of ikp_score.py calls a right answer AMBIGUOUS past 25 words and NO_ANSWER at the token cap).
Rule: a probe is right if any gold alternative (';'-separated, folded, whole words) stands in the first 25 words of the reply. `anywhere` is
shown beside it. Length and cap hits are always printed: if they differ between arms, neither number is clean.
Usage: answer_first.py A.jsonl B.jsonl [...]     pairs every file with the first; exact McNemar"""
import json, math, re, sys, unicodedata
def norm(s):
    s = "".join(c for c in unicodedata.normalize("NFKD", str(s or "")) if not unicodedata.combining(c)).lower()
    return " " + re.sub(r"[^a-z0-9]+", " ", s).strip() + " "
def right(r, n=25):
    t = norm(r.get("response")); t = " " + " ".join(t.split()[:n]) + " " if n else t
    return any(norm(g) in t for g in str(r["gold"]).split(";") if norm(g).strip())
def mcnemar(b, c):
    n = b + c; return 1.0 if not n else min(1.0, 2 * sum(math.comb(n, i) for i in range(min(b, c) + 1)) / 2 ** n)
if __name__ == "__main__":
    L = [{r["id"]: r for r in map(json.loads, open(p)) if "id" in r} for p in sys.argv[1:]]
    for p, d in zip(sys.argv[1:], L):
        w = sorted(len(str(r.get("response") or "").split()) for r in d.values())
        print(f"{p[-44:]:44s} n {len(d)} right {sum(right(r) for r in d.values())/len(d):.3f} anywhere {sum(right(r, 0) for r in d.values())/len(d):.3f} "
              f"words median {w[len(w)//2]} p90 {w[int(.9*len(w))]} cap {sum(r.get('finish_reason') == 'length' for r in d.values())/len(d):.3f}")
    for p, d in zip(sys.argv[2:], L[1:]):
        ids = sorted(set(L[0]) & set(d))
        for name, n in (("first 25 words", 25), ("anywhere", 0)):
            a = sum(right(L[0][i], n) and not right(d[i], n) for i in ids); b = sum(right(d[i], n) and not right(L[0][i], n) for i in ids)
            print(f"  {p[-36:]:36s} minus first, {name:14s}: {100*(b-a)/len(ids):+6.1f} pt of {len(ids)}  only first {a}, only this {b}, p = {mcnemar(a, b):.2g}")
