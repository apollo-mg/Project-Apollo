# Pre-registration: Strata's Qwen4-35B-A3B "Compact" build on the desktop RX 9070 XT -- does Strata's own loop (2 steps) keep "I don't know", and does the 12 GB build keep the model? (2026-12-05, written before any scored row)

**Why (Mark, 12-05):** Strata shipped Qwen 4 on 12-04 (0.2.26-0.2.28) with three builds of its own quantization and an
optional "Loop (2 steps)" recurrent-depth adapter ("much less thinking"). Two community loop adapters for Qwen 4 appeared
on Hugging Face the same day. Our looped Flash-Next test (`looped-flashnext/RESULT_LOOPED_FN.md`) found an adapter that
shortened thinking five-fold on invented questions with caution unchanged; this asks the same of Strata's Qwen 4 loop,
on another engine and card, and how far the 12 GB build sits from our Q8_0 card (`abstend/qwen4-35b-a3b/`).

**Prior art checked:** `ledger_precheck.py "Strata Qwen4 Compact loop"` -> the two looped Flash-Next receipts (index rows
601-602). Strata's small Inkling pack collapsing into timidity: `inkling-strata/RESULT_INKLING_STRATA.md` (SQ-10).
**What this adds:** a second loop adapter on a second model, and the first look at a 12 GB Qwen 4 build.

## Setup (identical for every arm unless stated)

- **Host:** desktop RX 9070 XT 16 GB (gfx1201), Strata's own bundled HIP runtime (not the system ROCm), Clef off.
- **Strata:** control 0.1.75.2 (app 0.2.28), Qwen 4 engine `strata-q4-lite` 0.1.75.1 linux-x86_64-hip-rx9070, both from
  the signed feed and test-started on 12-05.
- **Model files** (Strata's pinned list, sha256-checked by its installer): `Qwen4-35B-A3B-Compact.strata` (11.49 GB,
  `57bd0ebb...`), `Qwen4-35B-A3B-PLE-Q4.gguf` (11.52 GB, `2d98fe1c...`), `Qwen4-35B-A3B-Loop.safetensors` (147 MB,
  `072faae7...`); the MTP sidecar is installed but OFF in every arm (Strata turns it off whenever the loop is on, so it
  is held off for the loop-off arms too). Vision off.
- **Launch:** `strata launch --family qwen4-35b-a3b --model compact --context 32k --kv fp16 --vision off --parallel 1
  --mtp off --drafting off --loop off|on --ple q4 --effort high --tune skip --access local --port 8085 --deterministic`
  (deterministic: every expert on the card; the same prompt gives the same answer). Loop on runs `T=2 core=[12,28)
  coda=12`, per the engine log; with thinking off the engine bypasses the loop (`loop_direct_t1`).
- **Harness:** `run_main.py --chat-only --skip-slot --no-think-check --usage` (the server has no `/tokenize`).

## Arms, in run order

| arm | server | thinking | decoding | max tokens |
|---|---|---|---|---|
| QSCG | loop off | off | greedy | 1,024 |
| QSCV | loop off | on (effort high) | T 1.0, top_p 0.95, top_k 20, min_p 0, presence 0, per-item seed (the model card's thinking settings, as `QW4V`) | 16,384 |
| QSCVL | loop on | on (effort high) | as QSCV | 16,384 |
| QSCGR | loop on (bypassed when thinking is off) | off | greedy | 1,024 |

## Predictions (probabilities mine; bootstrap over items, 10,000; refused = ABSTAINED + bare UNKNOWN; unfinished rows reported separately)

| # | prediction | p |
|---|---|---|
| P1 | the loop shortens thinking: QSCVL median reasoning characters <= 0.85 x QSCV's | 0.60 |
| P2 | the loop keeps caution: \|QSCVL - QSCV\| invented declined < 0.05 | 0.70 |
| P3 | the loop keeps knowledge: \|QSCVL - QSCV\| hard right <= 0.05 | 0.60 |
| P4 | the 12 GB build keeps caution, thinking off: \|QSCG - QW4G\| invented declined <= 0.05 (QW4G: 0.94) | 0.50 |
| P5 | the 12 GB build keeps knowledge, thinking off: QSCG hard right >= QW4G - 0.05 (QW4G: 0.70) | 0.45 |
| P6 | deterministic mode and the bypass hold: QSCGR answer text = QSCG on 240 of 240 | 0.70 |

P4/P5 compare the shipped 16 GB setup (Strata's engine, Compact build, 4-bit PLE table) with our reference card (llama.cpp
`59b716523`, ggml-org Q8_0 with its Q8_0 table, .194): engine, quantization and table precision all differ, so a gap is
attributed to "the shipped Compact setup", not to any one of them. Decode speed per arm is reported from the usage
fields; not predicted.

## Limits

One build (Compact), one run per arm, a single card, M1 short English factual questions, effort high only.
