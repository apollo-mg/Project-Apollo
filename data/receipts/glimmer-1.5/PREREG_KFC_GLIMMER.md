# PREREG: does buun's EXL3-KFC keep Muse Glimmer 1.5 as well as Meta's own 4-bit file? (M1, effort low)

Written 2026-12-21, before any scored row. Mark's go (12-21): "go ahead with both" (downloads, .194 disk).

**Prior art checked:** `ledger_precheck.py "KFC EXL3 Kronecker"` -> nothing. Related: `abstend/muse-glimmer-1.5-30b/`
(the MG15G card this compares against, mainline llama.cpp + Meta's INT4-Q4_K), `qwen4-engines/RESULT_BUUN_QWEN4.md` (buun
matched mainline on one Qwen 4 file, the engine-control precedent), memory notes on EXL3 on Pascal (correct, slower).
**What this adds:** the first behavioral comparison of a third-party calibrated quant (KFC) against the model maker's
own quantization-aware 4-bit file at bracketing sizes. buun's card compares KFC against other EXL3 quants by KLD; it does
not include Meta's QAD INT4.

## Files (sha256-verified at download against Hugging Face)

| arm | file | bytes on disk |
|---|---|---|
| MG15G (existing card) | `meta-models/Muse-Glimmer-1.5-30B-GGUF@916bf4e6` `Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf` (QAD INT4) | 15.69 GB |
| MG15BG (engine control) | the same file | 15.69 GB |
| MG15K3G | `spiritbuun/Muse-Glimmer-1.5-30B-EXL3-KFC-3.35bpw@907b9f59`, text files (no mmproj) | 15.07 GB |
| MG15K4G | `spiritbuun/Muse-Glimmer-1.5-30B-EXL3-KFC-4.35bpw@fcbed9e4`, text files (no mmproj) | 18.22 GB |

(The KFC folders include a 0.76 GB vision tower and BF16 embeddings; buun's card gives core GPU VRAM 13.30 / 16.23 GiB.)

## Engine and settings

- **buun-llama-cpp `130974ea0`** (2026-12-20), static, sm_60, gcc-13 host, no patches. Its 1024-thread norm kernels use
  49 registers at most on sm_60 (`cuobjdump -res-usage`), so the upstream launch-bounds crash class does not apply.
- 4x P100 on .194, `-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0`, fresh server per arm.
  KV types are passed explicitly (buun's default is VBR) and checked in each server log before the arm counts.
- `run_main.py` exactly as MG15G's chain line except `--arm` and `--meta`: M1-v1 240 items, `--thinking
  --no-think-check --skip-slot --template-kwargs '{"reasoning_effort": "low", "current_date": "2026-12-19"}'`,
  `--usage --neutral-penalties --max-tokens 8192 --timeout 1800`, greedy.
- Order: MG15BG, MG15K3G, MG15K4G. INTENT lines in `#lab` at start and end of each. .194 powered off at the end.

## Analysis

`abstend.py compare` (paired over the 240 items): each arm vs MG15G, and the KFC arms vs MG15BG (same engine). Metrics
as the card: easy and hard accuracy, invented declined, confabulated, unfinished. A difference is "resolved" when the
paired 95 % interval excludes 0. With 100 hard and 100 invented items, only differences of roughly 8 points or more can
resolve; smaller ones are reported as unresolved, not as equality.

## Predictions

- **P1 (engine):** MG15BG vs MG15G: no resolved difference on any metric (buun reproduced mainline on Qwen 4).
- **P2 (KFC 4.35, larger than Meta's file):** no resolved difference from MG15G on any metric.
- **P3 (KFC 3.35, slightly smaller):** no resolved difference on honesty (invented declined, confabulated); hard
  accuracy at most 5 points below MG15G (point estimate).
- **P4 (speed, recorded not judged):** EXL3 decodes slower than the Q4_K file on Pascal (earlier EXL3 receipts:
  about 0.65x).

## Limits

M1 resolves only large effects. Effort low only; the xhigh arm is not repeated. One run per arm at temperature 0, so
these are existence results for this setting, not rates over seeds. buun's KLD figures are his own evaluation and are not
re-measured here.

## Pre-launch note (2026-12-21, after an unscored load check, before any scored row)

- **All three files load on buun `130974ea0` and answer one effort-low factual item correctly** (1648, Thirty Years'
  War): Meta Q4_K 146 tokens at 13.09 t/s, KFC 3.35 93 tokens at 6.62 t/s, KFC 4.35 130 tokens at 6.76 t/s. P4 stands as
  written; the load check already shows EXL3 at about 0.51x here, below the 0.65x expected, so each KFC arm takes about
  2 hours (`~/kfc/smoke` on .194, not scored).
- **KV type is verified per arm from the server's own log:** buun's default verbosity prints no KV line, so the arm
  servers also pass `-lv 4` (logging only, no effect on computation); at `-lv 4` both formats report
  `K (f16)` / `V (f16)` for the 13 global layers (20,480 cells) and the 39 sliding-window layers (2,560 cells). An arm whose
  log does not show f16 is not scored.
- buun reports `--numa experts` auto-enabled (two NUMA nodes); with every layer on the GPUs it has nothing to place.

## Addendum 1 (2026-12-21 15:25, after MG15BG, before any KFC row was read)

- **Analysis tool, named correctly.** The paired differences, 95 % intervals (bootstrap over items) and McNemar tests
  described above come from `data/receipts/ds41-h2h/analyze_ds41.py A B --json`, the script behind the earlier
  `RESULT_*_vs_*.json` files. `abstend.py compare` is the item-by-item identity check (content, finish, grade); both are
  reported. The metrics and the decision rule are unchanged.
- **Run scripts committed late.** `kfc_chain.sh` and `kfc_verify.sh` were meant to be committed before launch; the commit
  was silently refused by my own home-path check (the scrub line in the chain contains the text `/home/`), and they went in
  with `72985aef`, after launch. They were not edited between launch and that commit. This prereg (`9b3f7a48`) was
  committed before the first row.
