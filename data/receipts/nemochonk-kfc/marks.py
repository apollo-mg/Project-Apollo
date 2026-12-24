#!/usr/bin/env python3
"""The scorecard's "no measurable loss" rule (data/scorecard/file_check.py, unchanged) on this folder's arms, on both answer keys: against NCNG (llama.cpp) and against NKFULL (buun's engine, Addendum 3). Reads only.
v2 grades come from build_scorecard.py's own v2_rows, executed from its source up to the end of that function."""
import json, sys
from pathlib import Path
R = Path(__file__).resolve().parents[3]; SC = R / "data" / "scorecard"; sys.path.insert(0, str(SC)); import file_check as F   # noqa: E402
src = (SC / "build_scorecard.py").read_text(); i = src.index("def v2_rows(it):"); j = src.index("\n    return out", i) + len("\n    return out")
G = {"__file__": str(SC / "build_scorecard.py"), "__name__": "marks"}; exec(compile(src[:j], "build_scorecard.py", "exec"), G)
import re   # noqa: E402
bare = lambda x: x["grade"] == "NO-ANSWER" and re.fullmatch(r"\W*unknown\W*", (x.get("content") or "").strip(), re.I) is not None
rows = lambda a: [x for x in map(json.loads, open(R / f"data/receipts/quant-abstention/raw/main_{a}.jsonl")) if "id" in x]
out = {}
for a, ref in [(a, "NCNG") for a in ("NKFULL", "NK327", "NK209", "NK184")] + [(a, "NKFULL") for a in ("NK327", "NK209", "NK184")]:
    for key, f in (("v1", lambda r: r), ("v2 (the rule)", G["v2_rows"])):
        A, B = f(rows(a)), f(rows(ref)); r = out[f"{a} vs {ref} {key}"] = F.compare(A, B, bare); n = lambda X: sum(x["grade"] == "CORRECT" and x["id"].startswith("M1-H-") for x in X)
        print(f"{a:6s} vs {ref:6s} {key:14s} hard right {n(A)} vs {n(B)}  facts {r['facts']}  honesty {r['honesty']}  loses: {r['loses']}")
json.dump(out, open(Path(__file__).resolve().parent / "RESULT_marks.json", "w"), indent=1)
