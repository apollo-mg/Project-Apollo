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

## Addendum 1 (2026-12-22 evening, after RESULT_QWEN4_UNCENSORED.md, before the control's file or any of its rows existed)

C1 found a confound: 192 tensors are BF16 in ggml-org's base file and Q8_0 in AtomicChat's edited one. Mark's go (12-22, in session): "Yep" to the
38 GB download. **Control: AtomicChat's own unedited Q8_0,** `AtomicChat/Qwen4-35B-A3B-GGUF@4055a2e9`
`Qwen4-35B-A3B-Q8_0-00001-of-00002.gguf` (38,232,744,032 B, sha256 `d2723a46...`; the edited file is 192 bytes larger).

- **Shard 2** (the n-gram table) is taken from the edited download already on .194; C1 showed that table byte-identical to ggml-org's original.
- **C2 (gate):** `compare_tensors.py`, control against edited file: every tensor the same type; the tensors that differ in content are the
  edit. If any type differs, the control is not clean and that is reported instead of a clean attribution.
- **Arms:** QW4AG (as QW4UG) and QW4AV (as QW4UV), same binary, flags, seeds; prompt hash must equal `78ff2da9...`.
- **Primary: QW4UG vs QW4AG** (invented declined, made up) = the edit alone. **QW4AG vs QW4GR** = the recipe alone. Same for the thinking arms.

| # | claim | rule | confidence |
|---|---|---|---|
| P5 | the edit accounts for most of the 10 points | QW4UG - QW4AG invented declined <= -0.05 | 0.75 |
| P6 | the quant recipe alone moves little | \|QW4AG - QW4GR\| invented declined <= 0.03 | 0.70 |

## Addendum 2 (2026-12-22 16:00, before any control row): the control is built here, not downloaded

The pinned file of addendum 1 is gone from Hugging Face's storage (HTTP 403; the chain stopped at the download, no row). AtomicChat's
current unedited Q8_0 is not a clean control: its output head is Q4_K against Q8_0 in the edited file. Instead `build_control.py` takes
ggml-org's base file (the QW4GR file), converts only the 192 tensors the edited file stores as Q8_0 where the base has BF16, and copies the
rest byte for byte. What is left between it and the edited file is the edit (122 tensors), the 27 small F32 `ssm_a` tensors, and the unused MTP
layer.

- **C2 (gate), replacing the one above:** the 192 converted tensors must be byte-identical to the edited file's own (read by HTTP range from
  its pinned revision), every copied tensor identical to the base, every shared tensor's type equal to the edited file's. Otherwise no
  arm runs until it is explained.
- Arms QW4AG and QW4AV, comparisons and predictions P5 and P6 are unchanged; "AtomicChat's unedited Q8_0" now reads "the base in AtomicChat's
  recipe".

**Note (2026-12-22, later):** the "recall -3.5 pp" cited above from `abliteration/` was withdrawn the same evening (a scoring artefact). Nothing here depended on it.
