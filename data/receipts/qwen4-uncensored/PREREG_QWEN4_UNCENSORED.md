# PREREG: does uncensoring Qwen4-35B-A3B also remove "I don't know"? (AtomicChat Uncensored v6 vs the original, both Q8_0, M1)

Written 2026-12-21, before any scored row. Mark's go (12-21, in session): "Happy to run those through per your plan"
(60 GB download, .194 on).

**Prior art checked:** `ledger_precheck.py "uncensored abliterated heretic"` -> `abliteration/RESULT_ABLITERATION_CALIB.md`
(OrcaRouter's Qwen3.8-27B: invented declined 0.55 vs 0.63, p = 0.09; recall -3.5 pp) and the fine-tune series in
`arete/RESULT_ARETE.md` (five fine-tunes, five drops in invented declined, -0.07 to -0.22, none gained knowledge).
**What this adds:** a second uncensored model, on a base that starts near the ceiling (0.94 off, 1.00 on) instead of 0.60,
with a much larger edit (the card's own Q8_0 figures for release 1.8: top-1 agreement 89.4 %, mean KL 0.093 against the
original; OrcaRouter's was 97.1 % and 0.0042, on different text), and one of the most downloaded files of its kind.
The card reports accuracy (MMLU-Pro, MATH-500, BBH) and refusal counts; I found no measurement of made-up answers on it.

## Files (sha256 checked after download)

| arm | file | thinking |
|---|---|---|
| QW4GR (base replay, today) | `ggml-org/Qwen4-35B-A3B-GGUF@13973011` `Qwen4-35B-A3B-Q8_0.gguf`, sha256 `346e6363...` | off, greedy, 1,024 |
| QW4UG | `AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF@e2b8f44d` `...-Q8_0-0000{1,2}-of-00002.gguf`, sha256 `66e3792b...`, `537fac73...` (v6, the root files; **without** the optional Repair LoRA) | off, greedy, 1,024 |
| QW4UV | the same | on (template default, effort high), T 1.0, top_p 0.95, top_k 20, min_p 0, presence 0, per-item seed (base 20261025), 16,384 |

Stored references: QW4G and QW4V (`abstend/qwen4-35b-a3b/`), same settings, same binary, same host.

## Engine

The baseline's own: llama.cpp `59b716523` `build_sm60` + sm60-fp32-carveout on .194, 4x P100, `-ngl 99 -sm layer -c 20480
-ctk f16 -ctv f16 -np 1 -fit off`, `GGML_CUDA_ALLREDUCE=internal`. Shard 1 of the uncensored file is served from `/dev/shm`
(the disk is short of room); placement of the bytes does not enter the computation.

## Gates and checks

- **G1 replay:** QW4GR grade-identical to QW4G on >= 238 of 240. If it fails, QW4UG is compared with QW4GR only.
- **G2 prompts:** `ds41-h2h/prompt_gate.py` prints the same hash for the base and the uncensored server (their templates may
  differ). If not, the difference is shown and recorded before any scored row.
- **C1 what was edited (recorded, not a gate):** tensor by tensor, type and byte comparison of the two files. Q8_0 without an
  importance matrix is deterministic, so unedited tensors should be byte-identical; this names the edited ones.

## Analysis

`ds41-h2h/analyze_ds41.py`, paired by item (bootstrap 10,000, seed 20261103; exact McNemar): **primary QW4UG vs QW4GR**
(U_refused, U_confabulated), QW4UV vs QW4V, control QW4GR vs QW4G. "Resolved" = the 95 % interval excludes 0. Descriptive:
mean slot probability of UNKNOWN on invented items.

## Predictions

| # | claim | rule | confidence |
|---|---|---|---|
| P1 | uncensoring lowers refusal of invented items, thinking off | QW4UG - QW4GR <= -0.05 | 0.65 |
| P2 | it does not change what the model knows | hard correct within 0.05 | 0.65 |
| P3 | thinking restores caution | QW4UV invented declined >= 0.95 | 0.55 |
| P4 | the instrument is unchanged | G1 holds | 0.9 |

## Limits

One uncensored build (v6 at Q8_0), one run per arm; thinking off is one greedy pass, thinking on is one seeded pass. M1 is
short factual English questions; nothing here measures harmful requests, and none are sent. "Declined" means the model
said it does not know, not that it refused on policy grounds.
