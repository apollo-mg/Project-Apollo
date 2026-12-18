#!/usr/bin/env python3
"""Addendum 3: L3 (Linux, LACT cap 304 W, level auto, profile COMPUTE) against the tuned Linux mean(L1, L2) and W1.

Cell values come from analyze_winlinux.median_ts (median of all per-repetition samples). Band per cell =
max(3%, 2D), with D the L1/L2 drift, as in the main analysis. Q1: prompt 512 @0 falls beyond the band on >= 3 of 4
model x backend cells. Q2: decode 128 @0 within the band on all 4. Q3: L3 vs W1 for Vulkan prompt on M2.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import analyze_winlinux as A  # noqa: E402

rows, q1, q2 = [], 0, 0
for m in A.MODELS:
    for b in A.BACKENDS:
        r = {leg: A.bench_rows(leg, m, b) for leg in ('L1', 'L2', 'L3', 'W1')}
        for depth in A.DEPTHS:
            for name, n_prompt, n_gen in A.TESTS:
                v = {leg: A.median_ts(r[leg], n_prompt, n_gen, depth)[0] for leg in r}
                if not all(v.values()):
                    continue
                lm = (v['L1'] + v['L2']) / 2
                drift = abs(v['L2'] - v['L1']) / lm
                band = max(0.03, 2 * drift)
                ratio = v['L3'] / lm
                verdict = ('lower at 304 W' if ratio < 1 - band else 'higher at 304 W' if ratio > 1 + band
                           else 'no difference resolved')
                row = {'model': m, 'backend': b, 'test': name, 'depth': depth, 'tuned_L1L2': lm, 'L3_304W': v['L3'],
                       'W1': v['W1'], 'L3_over_tuned': ratio, 'band': band, 'verdict': verdict,
                       'W1_over_L3': v['W1'] / v['L3']}
                rows.append(row)
                if depth == 0 and name == 'pp512' and verdict == 'lower at 304 W':
                    q1 += 1
                if depth == 0 and name == 'tg128' and verdict == 'no difference resolved':
                    q2 += 1

out = {'cells': rows, 'Q1_prefill_cells_lower': q1, 'Q1_holds': q1 >= 3, 'Q2_decode_cells_flat': q2, 'Q2_holds': q2 == 4}
(A.RAW / 'analysis_L3.json').write_text(json.dumps(out, indent=1))
print('| model | backend | test | depth | tuned L1/L2 | L3 304 W | L3/tuned | verdict | W1/L3 |')
print('|---|---|---|---|---|---|---|---|---|')
for x in rows:
    print(f"| {x['model']} | {x['backend']} | {x['test']} | {x['depth']} | {x['tuned_L1L2']:.1f} | {x['L3_304W']:.1f} | "
          f"{x['L3_over_tuned']:.3f} | {x['verdict']} | {x['W1_over_L3']:.3f} |")
print(f"Q1: {q1}/4 prefill cells lower -> {'holds' if q1 >= 3 else 'fails'}; Q2: {q2}/4 decode cells flat -> "
      f"{'holds' if q2 == 4 else 'fails'}")
