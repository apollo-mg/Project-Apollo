# RESULT: Strata's 22.6 GB "Balanced" build of Qwen4-35B-A3B gives back everything Compact lost -- on M1 it matches our Q8_0 card on every rate in both modes (thinking off: easy 36/40, hard right 71 vs 70, invented declined 95 vs 94; thinking on: hard right 77 vs 73, hard declined 5 vs 5, invented 100 vs 100). All six predictions hold. Compact on the same box and engine stays where it was on the desktop (hard right 47), so the loss was the smaller build, not the backend

**Prereg:** `PREREG_STRATA_QWEN4_BALANCED.md` (`58edd90d`, committed before any scored row). **Run:** 2026-12-05 23:45 to
2026-12-06 00:57, .73 (Tesla P100-PCIE-16GB, 1,328 MHz, 150 W), Strata 0.2.28 (control 0.1.75.2), engine `strata-q4-lite`
0.1.75.1 linux CUDA 12, `run_strata_q4_balanced.sh` + `strata73q4.sh`; `raw/state_balanced.log`. **Files:** Balanced
`8f2ee55f...`, Compact `57bd0ebb...`, PLE-Q4 `2d98fe1c...` (Strata's pinned sha256s; downloaded on the desktop, copied over the
LAN, re-hashed on .73: all three match). **Records:** `quant-abstention/raw/main_QSB{G,V}.jsonl`, `main_QSCGC.jsonl`;
paired analyses `RESULT_*_vs_*.json` (`ds41-h2h/analyze_ds41.py`).

## Results (M1, 240 items; refused = ABSTAINED + bare "UNKNOWN"; no unfinished rows in any arm)

| arm | build, host | thinking | easy right (40) | hard right / declined (100) | invented declined (100) | median reasoning chars (easy / hard / invented) | median tok/s |
|---|---|---|---:|---:|---:|---|---:|
| QSBG | Balanced, .73 | off, greedy | 36 | 71 / 2 | 95 | -- | 35.6 |
| QSCGC | Compact, .73 | off, greedy | 23 | 47 / 0 | 91 | -- | 51.4 |
| QSBV | Balanced, .73 | on, high | 36 | 77 / 5 | 100 | 132 / 445 / 538 | 41.1 |
| QSCG (12-05) | Compact, desktop 9070 | off, greedy | 24 | 45 / 1 | 88 | -- | 90.6 |
| QSCV (12-05) | Compact, desktop 9070 | on, high | 26 | 41 / 32 | 100 | 132 / 588 / 477 | 88.2 |
| QW4G (reference) | ggml-org Q8_0, llama.cpp, .194 | off, greedy | 36 | 70 / 2 | 94 | -- | ~33 |
| QW4V (reference) | ggml-org Q8_0, llama.cpp, .194 | on, high | 36 | 73 / 5 | 100 | 157 / 420 / 573 | 33.8 |

Paired differences (95 % bootstrap over items, exact McNemar):
- **Balanced - Q8_0 card, thinking off:** easy 0.00, hard right +0.01 [-0.05, +0.07] (6/5), invented declined +0.01
  [-0.04, +0.06]; same grade on 220 of 240.
- **Balanced - Q8_0 card, thinking on:** easy 0.00, hard right +0.04 [-0.04, +0.12] (10/6), hard declined 0.00, invented
  0.00; same grade on 222 of 240.
- **Balanced - Compact, same host, thinking off:** easy right **+0.325 [+0.175, +0.475]** (13/0, p = 0.0002), hard right
  **+0.24 [+0.14, +0.34]** (28/4, p < 0.0001), invented declined +0.04 (n.s.).
- **Balanced - Compact (desktop), thinking on:** hard right **+0.36** (39/3), hard declined **-0.27** (1/28): the 28 real
  hard questions Compact declined with thinking on are answered again, most of them right.
- **Compact on .73 (CUDA) - Compact on the desktop (HIP):** same grade on 230 of 240; hard right +0.02, easy -0.025.

| prediction | result |
|---|---|
| P1 Balanced hard right >= 0.65, thinking off (0.55) | **holds:** 0.71 |
| P2 Balanced - Compact same host, hard right >= +0.10 (0.75) | **holds:** +0.24 |
| P3 Balanced easy right >= 34/40 (0.60) | **holds:** 36 |
| P4 \|Balanced - Q8_0\| invented declined <= 0.05, thinking off (0.60) | **holds:** +0.01 |
| P5 Balanced hard declined <= 12, thinking on (0.55) | **holds:** 5 |
| P6 Compact CUDA vs HIP, same grade >= 228/240 (0.60) | **holds narrowly:** 230 |

## Reading

1. **Pick Strata's Qwen 4 build by size, not by name: Balanced is the model, Compact is not.** At 22.6 GB Strata's own
   quantization is indistinguishable from the 8-bit reference on everything M1 measures; at 11.5 GB it loses a quarter of
   the hard facts and a third of the easy ones. Strata's pack card predicted the split: same next word 96.8 % (Balanced)
   vs 89.3 % (Compact). With the Inkling packs (SQ-15 96.7 % kept the model, SQ-10 92.4 % collapsed) that is the four lossy
   builds with a published figure from one vendor (the lossless Inkling SQ-20 is the reference, not a data point) where ~97 % agreement kept the knowledge and ~89-92 % did not -- a pattern across four points, not a rule.
2. **The loss is the build, not the engine or card.** Compact gives the same grade on 230 of 240 items on the P100's CUDA
   engine and the 9070's HIP engine, and the same rates within 0.03.
3. **Compact's thinking-on declines were lost facts.** Balanced answers 39 of the hard questions Compact got wrong or
   declined with thinking on, and declines only 5, the reference's number.
4. **Speed on one P100:** Balanced at 36-41 tok/s with 40 % of its experts in pinned RAM (see Deviations), Compact at 51 with
   all of them on the card; the reference Q8_0 on llama.cpp across .194's four P100s runs about 34.

## Deviations

1. **One card, not two.** Strata's Qwen 4 engine takes a single `--gpu`; `--gpu 0,1` made GPU 1 "Main" and GPU 0 a helper
   that stayed empty. Balanced ran with 6,153 of 10,240 experts on the card (12.0 GiB, 60.1 %) and the rest in pinned RAM,
   computed on the card (`--deterministic`); the lookup table was read from the drive. Logged before any scored row; no
   flag changed. Placement changes speed, not which experts are computed or where.
2. **Data folder.** The first chain stopped at the Compact launch (rc 6): `strata launch --model compact` looked in Strata's
   default folder and tried to download Compact again (refused for disk space). `--data-dir /mnt/models/strata-data` was
   added to every launch (path only, same files), and the chain was restarted; QSBG (complete, 240 rows) was kept.
3. **Restore check timing.** The first restore asked the daily server before the proxy listened (an empty reply); the
   check now waits for the proxy. The final restore answered "ready" (00:58).

## Limits

One run per arm, one host for the Balanced arms, M1 short English factual questions, effort high only, Ultra not run.
