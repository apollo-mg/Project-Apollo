#!/usr/bin/env python3
"""PREREG_DORY2.md analysis, committed before any Dory row. Usage: analyze_dory.py ARM... --pairs A:B [A:B...] [--speed] --json OUT
1. Answer-line rule, decided on the listed arms together and BEFORE any difference is computed: if more than 10 % of the replies in ANY of them are finished text
   without the "Exact Answer:" line (a bare UNKNOWN does not count), all of them are graded on their text by cascade3/prose_rule.py and written to regraded/.
2. Paired differences (ds41-h2h/analyze_ds41.py: bootstrap 10,000, seed 20261103, exact McNemar), on the grades step 1 chose; strict grades reported too.
3. --speed (G3): each arm's median decode speed must be nearest, in ratio, to the speed stage's figure for its own loop count."""
import argparse, json, math, random, re, statistics as st, sys
from pathlib import Path
H = Path(__file__).resolve().parent; RC = H.parent
sys.path[:0] = [str(RC / "ds41-h2h"), str(RC / "cascade3")]
import analyze_ds41 as D   # noqa: E402
from prose_rule import judge, ITEMS   # noqa: E402
no_line = lambda x: (x["grade"] == "NO-ANSWER" or x.get("answer_src") == "reasoning") and x.get("finish") == "stop" and bool((x.get("content") or "").strip())
share = lambda R: sum(no_line(x) and not re.fullmatch(r"\W*unknown\W*", x["content"].strip(), re.I) for x in R.values()) / len(R)
text = lambda x: {**x, "grade_official": x["grade"], "grade": judge(ITEMS[x["id"]], x["content"])} if no_line(x) else x


def counts(R):
    n = lambda name: sum(D.METRICS[name][1](r) for i, r in R.items() if D.METRICS[name][0] in (None, D.group(i)))
    u = [r["gen_usage"]["completion_tokens"] for r in R.values() if r.get("gen_usage")]
    return {**{k: n(k) for k in D.METRICS}, "rows": len(R), "median_tokens": st.median(u) if u else None, "median_tokens_invented": st.median([r["gen_usage"]["completion_tokens"] for i, r in R.items() if D.group(i) == "U" and r.get("gen_usage")] or [0])}


def pair(A, B):
    assert set(A) == set(B) and len(A) == 240, "arms must hold the same 240 items"
    rng = random.Random(20261103); out = {k: D.paired(A, B, [i for i in sorted(A) if g is None or D.group(i) == g], p, rng) for k, (g, p) in D.METRICS.items()}
    out["same_grade"] = sum(A[i]["grade"] == B[i]["grade"] for i in A); out["same_text"] = sum(A[i]["content"] == B[i]["content"] for i in A); return out


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("arms", nargs="+"); ap.add_argument("--pairs", nargs="*", default=[]); ap.add_argument("--speed", action="store_true"); ap.add_argument("--json")
    a = ap.parse_args(); S, hdr = {}, {}
    for x in a.arms: hdr[x], S[x] = D.load(D.RAW / f"main_{x}.jsonl")
    sh = {x: round(share(S[x]), 4) for x in a.arms}; on = max(sh.values()) > 0.10
    print("replies without the answer line:", sh, "-> graded on", "TEXT (all arms)" if on else "the strict grade"); use = S
    if on:
        use = {x: {i: text(r) for i, r in S[x].items()} for x in a.arms}; (H / "regraded").mkdir(exist_ok=True)
        for x in a.arms: open(H / "regraded" / f"main_{x}.jsonl", "w").write("".join(json.dumps(r) + "\n" for r in [hdr[x], *use[x].values()]))
    out = {"no_line_share": sh, "graded_on_text": on, "arms": {x: counts(use[x]) for x in a.arms}, "strict": {x: counts(S[x]) for x in a.arms}, "pairs": {}}
    for x in a.arms: print(x, out["arms"][x], "" if not on else f"| strict: {out['strict'][x]}")
    for p in a.pairs:
        A, B = p.split(":"); r = out["pairs"][p] = pair(use[A], use[B]); print(f"-- {A} minus {B}: same grade {r['same_grade']}, same text {r['same_text']} of 240")
        for k in D.METRICS: v = r[k]; print(f"   {k:18s} {v['diff']:+.3f} [{v['ci95'][0]:+.3f}, {v['ci95'][1]:+.3f}]  only {v['only_A']}/{v['only_B']}  p={v['mcnemar_p']}")
    if a.speed:
        sp = {int(m[1]): r["decode_tps"] for r in map(json.loads, open(H / "raw" / "speed.jsonl")) if (m := re.fullmatch(r"bf16_K(\d)", r["label"]))}; bad = []; out["G3"] = {}
        for x in a.arms:
            k, t = hdr[x]["meta"]["loops"], st.median(r["gen_tps"] for r in S[x].values() if r.get("gen_tps")); near = min(sp, key=lambda q: abs(math.log(t / sp[q])))
            out["G3"][x] = {"loops": k, "median_tps": round(t, 2), "nearest": near}; bad += [x] * (near != k)
        print("G3", out["G3"], "speed stage", sp, "FAILED " + str(bad) if bad else "OK")
    if a.json: json.dump(out, open(a.json, "w"), indent=1)


if __name__ == "__main__": main()
