# PREREG: Tencent Hy4.1-flash (220B, 2-bit file) on M1, on four P100s (2026-12-26, before the file is on the host)

**Why (Mark, 12-26):** "Sure let's take a look at it." First Hunyuan model on the scorecard. 220B parameters, of which 63.5B are an n-gram table (Engram) that is read, not computed: the rest of this file fits on .194's cards.
**Prior art checked:** `ledger_precheck.py "Hunyuan Hy4 Hy4.1-flash Engram ngram table P100"` -> nothing on this family; Qwen 4's n-gram table on slow storage (`qwen4-engines/RESULT_Q4_DAILY_73.md`). Outside: Tencent's own base-model table gives SimpleQA 37.5 (5-shot); its card has no figure for declining.
Two open threads on its page (nos. 11 and 12) are about tool calls and coding, which this test does not use.

## File, engine, setup

- `AtomicChat/Hy4.1-flash-GGUF@ecded50676`, `IQ2_XXS` ("experimental GSQ-RCO"): part 1, 49.28 GB, the weights (sha256 `6b1065c9...`); part 2, 35.64 GB, the n-gram table, Q4_0 (`f160130d...`). **The score is this file's, not the model's at full precision;** squeezing this hard has cost facts in every model we tried.
- llama.cpp `42d85ab2d` (12-18) with the two sm_60 patches, the build behind the Mistral 5 Nano card; the model's source file has not changed upstream since. Four P100s, 1,063 MHz, `-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0`, the table on the processor side (`-ot per_layer_token_embd[.]weight=CPU`).
  The host's drive has 18 GB free: part 1 goes to `/dev/shm`, part 2 to `/tmp`, both in memory.

| arm | setting |
|---|---|
| **HYG** (card) | `reasoning_effort: no_think`, greedy, 1,024 tokens |
| HYV | `reasoning_effort: high` (its default), the makers' sampling (temperature 0.9, top_p 1.0, top_k off, min_p 0), per-item seeds, 16,384 tokens |

## Gates, before any scored row

- **G1** both parts match the published sha256 on the host.
- **G2 the cards compute what the processor computes:** wikitext-2 perplexity, `-c 512`, 2 chunks, cards against processor only: within 1 %. (New architecture, sm_60: two earlier models needed patches here.)
- **G3** the server's chat template behaves as Tencent's (`tools/template_check.py`), and in a trial question `no_think` returns no reasoning while `high` returns reasoning apart from the answer, with no think tag left in the answer.

## Predictions

- **P1** it fits, and decodes at 12 tok/s or more. 0.65.
- **P2** HYG hard right (v1 key): 60 to 80 of 100. 0.60.
- **P3** HYG declines at least 60 of 100 invented questions. 0.50.
- **P4** HYV declines more than HYG. 0.80.
Scorecard rules apply unchanged (v2 key on the page, the answer-line rule, unfinished answers shown). No comparison file: how much the 2-bit squeeze costs this model is not measured here. Publishing is Mark's call.
