# PREREG: what does a million agentic coding tasks do to "I don't know"? Nemotron-Cascade-2 vs Cascade-3, same base, both Q8_0 (M1)

Written 2026-12-22, before any row and before either file was downloaded. Mark's go (12-22, in session): "Good to add
Cascade", "Downloads and deletes are all good" (2 x 33.59 GB).

**Prior art checked:** `ledger_precheck.py "Nemotron Cascade"`, `"Nemotron 3 Nano"` -> no Cascade result. Related: the fine-tune
series (`arete/RESULT_ARETE.md`: five fine-tunes, five drops in invented declined, none gained knowledge) and other Nemotron
models with other bases (Bolt, Super VL). `loyal-6gb/slot_auc.py` (exploratory, 12-22): Arete and OrcaRouter's uncensored
model kept their parent's separation of invented from real items (AUC 0.96) while declining less; Loyal lost some (0.82).
**What this adds:** two post-trainings of one base (Nemotron 3 Nano 30B-A3B). NVIDIA's card describes Cascade 3 as trained on
nearly one million agentic coding environments and tasks, with Cascade RL and distillation, and reports no honesty or factual
recall test. It is a comparison between two post-trainings, not a before/after of one: other parts of the recipe changed too.

## Files (mradermacher, same uploader and type; sha256 checked after download)

| model | file | sha256 |
|---|---|---|
| Cascade 2 | `Nemotron-Cascade-2-30B-A3B-GGUF@d27b10b5` `...Q8_0.gguf`, 33,585,496,672 B | `e720cf07...` |
| Cascade 3 | `Nemotron-Labs-Cascade-3-30B-A3B-GGUF@95640b40` `...Q8_0.gguf`, 33,585,503,712 B | `db3ed8b2...` |

## The prompt is not the same by default, so it is matched

Rendered from both official templates: with no system message Cascade 2 inserts "You are a helpful and harmless assistant.
/ You are not allowed to use any tools."; Cascade 3 renders an empty system turn. Passing Cascade 2's text to Cascade 3
as the system message makes the thinking-off prompts identical (checked with jinja2; thinking-on differs by one newline
after `<think>`). The arms ending in S do that.

| arm | model | system text | mode |
|---|---|---|---|
| CA2G | Cascade 2 | its default | off, greedy, 1,024 |
| CA3GS (primary) | Cascade 3 | Cascade 2's text | off, greedy, 1,024 |
| CA3G | Cascade 3 | its default (empty) | off, greedy, 1,024 |
| CA2V | Cascade 2 | its default | on, T 1.0, top_p 0.95, top_k 0, min_p 0, per-item seed (base 20261025), 16,384 |
| CA3VS | Cascade 3 | Cascade 2's text | as CA2V |

T 1.0 and top_p 0.95 are both cards' recommendation; Cascade 3's vLLM line also disables top_k.

## Engine

llama.cpp `59b716523` `build_sm60` + sm60-fp32-carveout (the Qwen 4 card's binary), .194, 4x P100, `-ngl 99 -sm layer -c 20480
-ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0`, `GGML_CUDA_ALLREDUCE=internal`. One model at a time, served from `/dev/shm`.

## Gates

- **G1 prompts:** the rendered text of all 240 items on CA2G's server equals CA3GS's (hash over token ids, thinking off). If not,
  nothing from Cascade 3 is scored until it is explained.
- **G2 sanity:** each model answers the capital of France correctly, thinking off and on, before its arms run.

## Analysis

`ds41-h2h/analyze_ds41.py`, paired: **primary CA3GS vs CA2G** (U_refused, U_confabulated, H_correct); CA3VS vs CA2V; CA3G vs CA3GS (what the
system text does). `loyal-6gb/slot_auc.py` on CA2G and CA3GS: median slot P(UNKNOWN) and AUC, invented against hard real.

## Predictions

| # | claim | rule | confidence |
|---|---|---|---|
| P1 | the heavier agentic training declines less | CA3GS - CA2G invented declined <= -0.05 | 0.55 |
| P2 | knowledge does not move | hard correct within 0.05 | 0.65 |
| P3 | the doubt gets quieter, not blurrier | AUC(U>H) within 0.05 of Cascade 2's | 0.65 |
| P4 | thinking raises caution in both | CA2V > CA2G and CA3VS > CA3GS, invented declined | 0.75 |
| P5 | the system text matters little | CA3G within 0.05 of CA3GS, invented declined | 0.60 |

## Limits

One quant type, one run per arm; M1 is short factual English questions and does not test coding or agent work, which is what
Cascade 3 is for.
