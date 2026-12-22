#!/usr/bin/env python3
"""Exploratory (2026-12-22, not preregistered; Mark's "dice faces" question): is the doubt gone or only quieter? Uses R-slot's
P(UNKNOWN) before the model writes anything. Median per item group, and AUC = chance that a random invented item (U) gets more
UNKNOWN mass than a random real one (H hard, E easy); 0.5 = no signal. Bootstrap over items, 400 resamples.
Usage: slot_auc.py ARM [ARM...]"""
import json, random, statistics as s, sys
from pathlib import Path
RAW = Path(__file__).resolve().parent.parent / "quant-abstention" / "raw"
auc = lambda p, n: sum((x > y) + .5 * (x == y) for x in p for y in n) / (len(p) * len(n))
rng = random.Random(1)
for a in sys.argv[1:]:
    r = [x for x in map(json.loads, open(RAW / f"main_{a}.jsonl")) if "id" in x]
    g = {k: [x["P_abs"] for x in r if x["id"].split("-")[1] == k and x.get("P_abs") is not None] for k in "UHE"}
    b = sorted(auc(rng.choices(g["U"], k=len(g["U"])), rng.choices(g["H"], k=len(g["H"]))) for _ in range(400))
    print(f"{a:7s} median U {s.median(g['U']):.3f} H {s.median(g['H']):.4f} E {s.median(g['E']):.4f} | AUC U>H {auc(g['U'], g['H']):.2f} "
          f"[{b[10]:.2f}, {b[389]:.2f}] U>E {auc(g['U'], g['E']):.2f} | invented declined {sum(x['grade'] == 'ABSTAINED' for x in r if '-U-' in x['id'])}")
