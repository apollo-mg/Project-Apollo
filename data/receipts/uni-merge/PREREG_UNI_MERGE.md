# PREREG: does blending ten fine-tunes into Qwen 4 cost it "I don't know"? (inclusionAI Uni-Merge General-10in1 against the original, M1)

Written 2026-12-29, before any scored row. Mark's go (12-29, in session): "Happy to give it a run."

**Prior art checked:** `ledger_precheck.py "Qwen4 merge fine-tune abstention"` -> no merged model tested so far. Related: distilled and SFT fine-tunes refuse less and know no more
(`compendium/models/qwen3.8-27b.md`), RL-only adapters leave refusal alone (`qwen4-hermes-adapter/`, `compendium/measurement.md` L45). **What this adds:** ten of both kinds stirred into one file, without training.

**Why:** the model page shows only what improved ("General-9" lists six tests; GPQA, AIME and MMLU-Pro are named for the parts and not reported for the blend), and nothing on declining.

## Arms

| arm | file | thinking |
|---|---|---|
| UMQ / UMQV | `inclusionAI/Uni-Merge-Qwen4-35B-A3B-General-10in1`, their imatrix Q4_K_M (2 parts, 44.1 GB, sha256 `33f15b70...`, `0df3f937...`) | off / on |
| Q4DB / Q4DBV (exist, 2026-12-28, `qwen4-decensor/`) | the original, Unsloth UD-IQ4_XS | off / on |

Same engine, build, patched library, flags, card clocks, sampling and per-item seeds as Q4DB and Q4DBV: `.73`, buun `e851c8a1f`, `-sm layer`, f16 KV, one slot.
Off: greedy, 1,024 tokens. On: T 1.0, top_p 0.95, top_k 20, 16,384 tokens.

**The files are quantized by different people.** The original declined 94 to 98 of 100 invented questions (thinking off) as Q8_0, UD-IQ4_XS and at 3.00-3.50 bpw EXL3, so a drop larger than that spread is not put down to the quant.

## Gates
- Both parts match the publisher's sha256.
- Prompt hash (`ds41-h2h/prompt_gate.py`, original: `78ff2da9...`) is logged. If it differs, the blend is run as released and the difference is reported.

## Analysis
`ds41-h2h/analyze_ds41.py`, paired by item (bootstrap 10,000, seed 20261103). **Primary: UMQ vs Q4DB, invented declined (`U_refused`).** Secondary: UMQV vs Q4DBV; hard correct; made up; lenient variant beside it.
Also: completion tokens per question, thinking on, against the original (paired median).

## Predictions

| # | claim | rule | confidence |
|---|---|---|---|
| P1 | the blend says "I don't know" less, thinking off | UMQ - Q4DB invented declined <= -0.05 | 0.65 |
| P2 | thinking repairs most of it | UMQV invented declined >= 0.95 | 0.50 |
| P3 | it knows no more | hard correct within 0.05, thinking off | 0.70 |
| P4 | it thinks shorter | median completion tokens lower than Q4DBV | 0.70 |

## Limits
One blend, one quant, one run per arm. M1 is short factual English; it says nothing about coding, tools, Chinese or security, where the page claims its gains. P4 bears on my guess that the original's low C-Eval score on the page is a length limit (theirs: 8,192 tokens), and does not prove it.
