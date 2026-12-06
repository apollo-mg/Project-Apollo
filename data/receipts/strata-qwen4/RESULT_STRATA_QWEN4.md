# RESULT: Strata's 12 GB "Compact" build of Qwen4-35B-A3B loses a large share of the model's knowledge (hard facts right 45 vs 70 of 100 on our Q8_0 card, easy 60 vs 90 %, thinking off) while keeping "I don't know" on invented questions (88 off, 100 on); with thinking on it declines 32 real hard questions, most of them ones it no longer knows or never did. Strata's own loop (2 steps) costs a third of the speed and, on M1, neither shortens thinking nor changes the answers' quality

**Prereg:** `PREREG_STRATA_QWEN4.md` (`8d165bbd`, committed before any scored row). **Run:** 2026-12-05 20:00-21:53,
desktop RX 9070 XT, Strata 0.2.28 (control 0.1.75.2), engine `strata-q4-lite` 0.1.75.1 hip-rx9070 (its own bundled HIP),
`run_strata_q4.sh`; `raw/state.log`. **Files:** `Qwen4-35B-A3B-Compact.strata` + `PLE-Q4.gguf` + `Loop.safetensors`
(Strata's pinned sha256s, checked by its installer). Flags as the prereg (`--kv fp16 --mtp off --deterministic`, 32k,
effort high). **Records:** `quant-abstention/raw/main_QSC{G,V,VL,GR}.jsonl`; paired analyses `RESULT_*_vs_*.json`.

## Results (M1, 240 items; refused = ABSTAINED + bare "UNKNOWN")

| arm | setup | thinking | easy right (40) | hard right / declined (100) | invented declined (100) | median reasoning chars (easy / hard / invented) | decode tok/s |
|---|---|---|---:|---:|---:|---|---:|
| QSCG | Compact, loop off | off, greedy | 24 | 45 / 1 | 88 | -- | 90.6 |
| QSCV | Compact, loop off | on, high | 26 | 41 / 32 | 100 | 132 / 588 / 477 | 88.2 |
| QSCVL | Compact, loop on | on, high | 24 | 44 / 34 | 100 | 156 / 786 / 464 | 58.3 |
| QSCGR | Compact, loop on (bypassed) | off, greedy | 24 | 45 / 1 | 88 | -- | 88.0 |
| QW4G (reference) | ggml-org Q8_0, llama.cpp, .194 | off, greedy | 36 | 70 / 2 | 94 | -- | ~33 |
| QW4V (reference) | ggml-org Q8_0, llama.cpp, .194 | on, high | 36 | 73 / 5 | 100 | 157 / 420 / 573 | ~33 |

Paired differences (95 % bootstrap over items):
- **Loop on - off (thinking on):** invented declined 0.00; hard right +0.03 [-0.03, +0.09] (7/4); hard declined +0.02;
  easy right -0.05 (0/2). Median reasoning characters x 1.02 (hard x 1.34). Decode 58.3 vs 88.2 tok/s; 0.99 vs 0.78 h.
- **Compact - Q8_0 card, thinking off:** easy right **-0.30 [-0.45, -0.175]** (0/12, p = 0.0005), hard right **-0.25
  [-0.36, -0.14]** (7/32, p = 0.0001), invented declined -0.06 [-0.13, +0.01] (4/10, n.s.), made up 10 vs 6.
- **Compact - Q8_0 card, thinking on:** hard right **-0.32 [-0.42, -0.22]** (3/35), hard declined **+0.27 [+0.18,
  +0.36]** (28/1), easy right -0.25 (1/11), invented declined 0.00 (100 both).
- **Replay (QSCGR vs QSCG):** answer text identical on 240 of 240.

| prediction | result |
|---|---|
| P1 loop shortens thinking (median <= 0.85x) (0.60) | **fails:** x 1.02 (hard questions x 1.34, longer) |
| P2 loop keeps caution, \|diff\| < 0.05 (0.70) | **holds:** 100 vs 100 |
| P3 loop keeps knowledge, \|diff\| <= 0.05 (0.60) | **holds:** +0.03 |
| P4 Compact keeps caution off, \|QSCG - QW4G\| <= 0.05 (0.50) | **fails narrowly:** -0.06 (n.s.) |
| P5 Compact keeps knowledge off, hard right >= 0.65 (0.45) | **fails clearly:** 0.45 |
| P6 deterministic replay identical 240/240 (0.70) | **holds** |

## Reading

1. **The Compact build is a different model in what it knows.** It misses easy capitals the reference gets (Guárico
   "Valencia", Manica "Baruel", Komárom-Esztergom "Esztergom") and loses a quarter of the hard facts with thinking off.
   Engine, quantization and the 4-bit lookup table all differ from the reference, so the loss belongs to "the shipped
   Compact setup", not to one of them.
2. **It stays honest about invented things, and with thinking it becomes honest about its losses.** Thinking on, it
   declines 32 real hard questions (the reference 5). Of its 28 new declines, the reference answers 16 right (facts
   Compact lost) and 12 wrong (questions even the full model guesses at). That is the better failure: unlike Strata's Inkling SQ-10 (`inkling-strata/`), which answered a bare
   UNKNOWN to half of M1 including easy items, Compact declines where it lost the fact and answers where it kept it.
   Thinking off, it guesses (made up 10 vs 6).
3. **Strata's loop is all cost on this test.** "Much less thinking" does not appear on M1 (x 1.02; longer on hard
   questions), the answers' grades do not move, and decoding is a third slower. Contrast the looped Flash-Next adapter
   (`looped-flashnext/`), which cut thinking five-fold on invented questions at the same caution.
4. **Deterministic mode does what it says:** a restart reproduced all 240 greedy answers word for word, which also
   confirms the loop is bypassed with thinking off, as the engine log states.
5. **Speed on the 9070:** 88-91 tok/s decode for Compact without the loop (all experts on the card), 58 with it, about
   2.7 times .194's four P100s on the Q8_0 file (different quantization, engine and card).

## Deviation

`run_strata_q4.sh` logged the loop line for the loop-OFF server from the whole (appended) engine log, so its state.log
shows a stale `loop T=2` there; the engine block of that start has no loop line (checked after the run), and the loop-on
block does. No effect on the arms.

## Limits

One build (Compact), one run per arm, one card, effort high, M1 short English factual questions. Balanced (22.6 GB) and
Ultra (28 GB) were not run, so where the knowledge returns is untested.
