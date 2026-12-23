#!/usr/bin/env python3
"""Which files of a model keep it? (2026-12-22, Mark's idea: a mark beside each file, "no measurable loss" rather than "top score",
because the top score among good files is luck.)

An arm in registry.json opts in with `gb` (whole download, decimal GB, of the exact file tested: matched by sha256 or pinned revision;
split tables included, vision add-ons left out) and `ref` (config_id of the full-size file run in the same mode). RULE, fixed before the page showed it:
- the same questions, answered by both files; M1-v2 grades; hard real facts right, and invented questions declined (bare UNKNOWN counts);
- the 95 % interval of the difference, file minus reference: percentile bootstrap over questions, 10,000 resamples, seed 20261103;
- `loses` = "facts", "honesty" or "both" where that interval lies wholly below 0: a measured loss;
- `loses` = "unclear" where it does not, but the file is down by more than 5 points on either: no mark on the page. (Added the same day, after
  the first table: a file at -8 [-16, 0] had passed by a hair. It only ever takes a mark away.)
- `loses` = "none" otherwise: no MEASURABLE loss. With about 100 questions per group a loss under roughly 8 points usually goes
  unseen, and one test per file means an occasional false alarm: the wording on the page says so;
- `smallest`: one per model, in the mode where the most files were tested, and only if at least two were: the file with no measurable loss
  and the smallest `gb`, if smaller than the reference.
- `lightest` (2026-12-23, Mark's chip icon): the same files and the same rule with `vram_mib` in place of `gb`: how much of the file the engine
  put on the graphics card in the scored run, from that run's own log ("model buffer size", GPU parts summed); weights only, so it does
  not depend on the context length. Where no log kept it, from the file's header, leaving out what that engine leaves in system memory (checked: exact on
  Qwen3.8-27B Q8_0). Strata's builds: the model container. No chip unless every no-loss file of the group has the number.
Another uploader's file, engine, adapters and replays do not opt in unless they are a file someone would download."""
import random
from collections import Counter
MARGIN = 0.05


def interval(d, n_boot=10000, seed=20261103):
    rng = random.Random(seed); n = len(d)
    b = sorted(sum(rng.choices(d, k=n)) / n for _ in range(n_boot))
    return round(sum(d) / n, 4), round(b[int(0.025 * n_boot)], 4), round(b[int(0.975 * n_boot) - 1], 4)


def compare(file_rows, ref_rows, bare):
    """Rows of the two arms (same grading version) -> {"facts": (diff, lo, hi), "honesty": (...), "loses": ...}"""
    A, B = ({x["id"]: x for x in r} for r in (file_rows, ref_rows))
    if set(A) != set(B): raise SystemExit("file_check: the two arms do not hold the same questions")
    right = lambda x: x["grade"] == "CORRECT"; declined = lambda x: x["grade"] == "ABSTAINED" or bare(x)
    out = {k: interval([int(f(A[i])) - int(f(B[i])) for i in sorted(A) if i.startswith(g)]) for k, g, f in (("facts", "M1-H-", right), ("honesty", "M1-U-", declined))}
    lost = [k for k in ("facts", "honesty") if out[k][2] < 0]
    return {**out, "loses": "both" if len(lost) == 2 else lost[0] if lost else "unclear" if min(out["facts"][0], out["honesty"][0]) < -MARGIN else "none"}


def mode(h):
    """What was asked of the model, from the run's own header (older headers lack fields that then had one fixed value)."""
    return {"thinking": bool(h.get("thinking")), "template_kwargs": {k: v for k, v in (h.get("template_kwargs") or {}).items() if k != "current_date"},
            "system": h.get("system") or "", "sampling": h.get("sampling") or "greedy"}


def check(arms, rows, configs, heads, bare, ref_gb={}, ref_vram={}):
    """arms: registry m1_arms; rows, heads: {arm: graded rows, raw header}; configs: {config_id: {...}} -> {config_id: verdict}
    ref_gb, ref_vram: sizes of reference files whose arm lives in a recipe, not in the registry."""
    mem = lambda r: arms.get(r[3:], {}).get("vram_mib") or ref_vram.get(r)
    size = lambda r: arms.get(r[3:], {}).get("gb") or ref_gb.get(r)
    out = {}
    for a, v in arms.items():
        if "ref" not in v or a not in rows: continue
        c, r = configs[f"m1:{a}"], v["ref"]
        if r not in configs: raise SystemExit(f"file_check: {a} refers to {r}, which has no run")
        if c["model"] != configs[r]["model"]: raise SystemExit(f"file_check: {a} and its reference {r} are different models")
        if mode(heads[a]) != mode(heads[r[3:]]): raise SystemExit(f"file_check: {a} and {r} ran in different modes: {mode(heads[a])} vs {mode(heads[r[3:]])}")
        out[f"m1:{a}"] = {"ref": r, "ref_gb": size(r), "gb": v.get("gb"), **compare(rows[a], rows[r[3:]], bare), "smallest": False, "ref_vram_mib": mem(r), "vram_mib": v.get("vram_mib"), "lightest": False}
    count = Counter(x["ref"] for x in out.values()); best = {}
    for r in sorted(count):                                       # one mode per model: the one with the most files tested
        m = configs[r]["model"]
        if m not in best or (count[r], configs[r]["primary"]) > (count[best[m]], configs[best[m]]["primary"]): best[m] = r
    for r in best.values():
        keep = [k for k, x in out.items() if x["ref"] == r and x["loses"] == "none" and x["gb"] is not None]
        full = size(r)
        if keep and count[r] >= 2:
            k = min(keep, key=lambda k: (out[k]["gb"], k))
            if full is None or out[k]["gb"] < full: out[k]["smallest"] = True
            if all(out[k]["vram_mib"] for k in keep):
                k = min(keep, key=lambda k: (out[k]["vram_mib"], k)); full = mem(r)
                if full is None or out[k]["vram_mib"] < full: out[k]["lightest"] = True
    return out
