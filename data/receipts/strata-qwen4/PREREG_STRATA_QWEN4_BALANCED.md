# Pre-registration: Strata's Qwen4-35B-A3B "Balanced" build on .73's two P100s -- does the 22.6 GB build bring back the knowledge Compact lost? (2026-12-05, written before any scored row)

**Why (Mark, 12-05):** Compact (11.5 GB) kept "I don't know" but lost a quarter of the hard facts and a third of the easy
ones against our Q8_0 card (`RESULT_STRATA_QWEN4.md`). Strata's pack card gives "same next word as the original" at 89.3 %
for Compact, 96.8 % for Balanced and 97.6 % for Ultra (36 prompts). Our Inkling packs split at the same place: SQ-10 (92.4 %)
collapsed, SQ-15 (96.7 %) kept the model (`inkling-strata/`). Mark agreed to try Balanced on .73.

**Prior art checked:** `ledger_precheck.py "Strata Qwen4 Balanced pack knowledge"` -> the Compact receipt (INDEX L601),
the compendium line "a vendor's smallest build can keep the caution and lose the knowledge", Inkling SQ-10/SQ-15 (L619),
and the AD-ladder finding that quantization costs knowledge before calibration (L160). **What this adds:** the next size
up of the same vendor build, on another engine (CUDA, Pascal), plus a same-host Compact control so that "Balanced minus
Compact" is a pack difference, not a host or backend difference.

## Setup (identical for every arm unless stated)

- **Host:** .73, 2x Tesla P100-PCIE-16GB (sm_60), clocks recorded at the start (expected 1,328 MHz, 150 W). Daily server
  stopped, wake proxy paused, busy lock held for the whole run; daily server and proxy restored afterwards.
- **Strata:** updated on .73 from the signed feed to the same control as the desktop run (0.1.75.2, app 0.2.28) or the
  feed's current one, with the Qwen 4 engine `strata-q4-lite` for linux CUDA 12; exact versions logged from
  `strata --version` and the engine log. If the feed serves a newer engine than 0.1.75.1, that is logged as a deviation.
- **Model files** (Strata's pinned sha256s, checked by its installer; downloaded once on the desktop, copied to .73 over
  the LAN, sha256 re-checked on .73): `Qwen4-35B-A3B-Balanced.strata` (22.64 GB, `8f2ee55f...`), `Qwen4-35B-A3B-Compact.strata`
  (11.49 GB, `57bd0ebb...`, the desktop run's file), `Qwen4-35B-A3B-PLE-Q4.gguf` (11.52 GB, `2d98fe1c...`).
- **Launch:** `strata launch --family qwen4-35b-a3b --model balanced|compact --context 32k --kv fp16 --vision off
  --parallel 1 --mtp off --drafting off --loop off --ple q4 --effort high --tune skip --access local --port 8085
  --gpu 0,1 --deterministic`, i.e. the desktop run's flags plus both cards. Loop off in every arm (on M1 it cost a third
  of the speed and changed nothing). If Strata refuses `--deterministic` or the two-card split for a build, the arm is
  not run and that is reported; no flag is changed to make it fit.
- **Harness:** `run_main.py --chat-only --skip-slot --no-think-check --usage`, driven from the desktop through an ssh
  tunnel, as the Inkling run on .73.

## Arms, in run order (server restarted between builds)

| arm | build | thinking | decoding | max tokens |
|---|---|---|---|---|
| QSBG | Balanced | off | greedy | 1,024 |
| QSCGC | Compact (same host, same engine) | off | greedy | 1,024 |
| QSBV | Balanced | on (effort high) | T 1.0, top_p 0.95, top_k 20, min_p 0, presence 0, per-item seed (as QSCV, QW4V) | 16,384 |

## Predictions (probabilities mine; analysis `ds41-h2h/analyze_ds41.py A B --json`: paired bootstrap over items, 10,000; refused = ABSTAINED + bare UNKNOWN; unfinished rows reported separately)

| # | prediction | p |
|---|---|---|
| P1 | Balanced brings the hard facts back, thinking off: QSBG hard right >= 0.65 (QW4G 0.70) | 0.55 |
| P2 | Balanced beats Compact on the same host: QSBG - QSCGC hard right >= +0.10 | 0.75 |
| P3 | Balanced brings the easy facts back: QSBG easy right >= 34 of 40 (QW4G 36, Compact on the desktop 24) | 0.60 |
| P4 | Balanced keeps caution, thinking off: \|QSBG - QW4G\| invented declined <= 0.05 (QW4G 0.94) | 0.60 |
| P5 | with thinking on, Balanced declines few real hard questions: QSBV hard declined <= 12 (Compact 32, Q8_0 card 5) | 0.55 |
| P6 | the backend moves little: QSCGC (CUDA, .73) and QSCG (HIP, desktop) give the same grade on >= 228 of 240 items | 0.60 |

P1, P3 and P4 compare Strata's setup (its engine, its build, the 4-bit table) with our reference card (llama.cpp
`59b716523`, ggml-org Q8_0 with its Q8_0 table, .194), so a remaining gap belongs to "the shipped Balanced setup". P2 and
P6 hold engine and table fixed. Decode speed per arm is reported from the usage fields, not predicted.

## Limits

One run per arm, one host, M1 short English factual questions, effort high only, Ultra (28 GB) not run.
