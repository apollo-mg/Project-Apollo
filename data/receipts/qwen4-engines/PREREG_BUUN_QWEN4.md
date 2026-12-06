# Pre-registration: buun's Qwen 4 support (`1c4829360`) against mainline on .73's two P100s -- same file, same flags; does the graph match, and what do buun's KV formats cost? (2026-12-06, written before any scored row)

**Why (Mark, 12-04 and 12-06):** Mark offered buun a validation of his Qwen 4 support once it reached master ("both inkling
and qwen4-35b are pushed to master", buun, 12-06 13:30). Mark plans to run Qwen 4 daily on .73 with buun's VBR. Supersedes
`PROTOCOL_DRAFT.md` (12-04); the Strata leg is dropped (Strata's own builds are scored in `strata-qwen4/`).

**Prior art checked:** `ledger_precheck.py "buun VBR KV TurboQuant validation qwen4exp"` -> buun VBR receipts (INDEX L114,
L130, L134), the VBR freeze rule (`kv-depth/RESULT_KV_DEPTH_MATCHED_ALLOCATION.md`), the KLD path-noise floor
(`sm60-types/RESULT_MMVF_SHORTROW.md`), our Qwen 4 card (`abstend/qwen4-35b-a3b/`, ggml-org Q8_0 on mainline).
**What this adds:** the first test of any fork's Qwen 4 path against mainline on one file, and the first KV-format ladder on
Qwen 4 (10 full-attention layers, so the KV share of the model is small).

## Setup

- **Host:** .73, 2x Tesla P100-PCIE-16GB, 1,328 MHz / 150 W (recorded per leg); wake proxy paused, busy lock, daily server
  stopped; restored afterwards and checked with a real completion. Never `GGML_CUDA_P2P=1`; never on :8099.
- **File:** `unsloth/Qwen4-35B-A3B-GGUF` @ `85a51187d937`, UD-IQ4_XS, two shards (20.52 GB `513d029c...`, 11.52 GB
  `419b9385...`), sha256 checked on .73.
- **Builds (gcc-13 host compiler, sm_60, Release, the daily buun build's CUDA options):**
  M = mainline `59b716523` + `tools/patches/sm60-fp32-carveout.patch` (the build behind our Qwen 4 card);
  B = buun `1c4829360` (master, 2026-12-06 17:27 UTC), unmodified.
- **Common flags:** `-sm layer` (tensor split is off for qwen4exp, #27941), all layers on the GPUs, the n-gram table placed
  the same way in both builds (mainline `--lazy-mode` as on our card if buun takes it; otherwise each build's way of keeping
  it on the host, logged), `--cache-ram 0`, thinking off for M1, KV given explicitly with `-ctk/-ctv` in every leg (buun's
  default is VBR) and read back from the log. Each server restarted per leg.

## Legs

| leg | build | KV | KLD (wikitext, 10 x 512, base = M f16 -ub 512) | M1 thinking off, greedy, 1,024 tokens |
|---|---|---|---|---|
| MBASE | M | f16 | writes the base | QBM (and QBMR: a replay after a restart) |
| MUB1 | M | f16, `-ub 1` | path-noise control | -- |
| BF16 | B | f16 | yes | QBB |
| BT8 / BT4 / BT3 | B | turbo 8 / 4 / 3 (buun's static formats, K and V) | yes | QBT3 for turbo 3 only |
| BVF | B | VBR, `VBR_FREEZE=1`, budget set so the floor binds (floor t2, Mark's daily floor) | yes | QBV |
| BVC | B | VBR, frozen, a budget that never binds (control) | yes | -- |

Speed: median decode tok/s of each M1 arm (usage fields), plus `llama-bench` pp512/tg128 for M and B at f16 if both run it.

## Predictions (probabilities mine; M1 paired bootstrap over items, `ds41-h2h/analyze_ds41.py`)

| # | prediction | p |
|---|---|---|
| Q1 | B loads the file and answers (smoke: one capital, the echo number) | 0.85 |
| Q2 | graph match: KLD(BF16) <= 1.5 x KLD(MUB1), the path-noise floor | 0.65 |
| Q3 | QBB vs QBM: same grade on >= (QBMR agreement - 5) items, and hard right within 0.05 | 0.65 |
| Q4 | the static ladder is ordered: KLD BT8 < BT4 < BT3 | 0.7 |
| Q5 | turbo 3 keeps M1: QBT3 vs QBB hard right and invented declined both within 0.05 | 0.7 |
| Q6 | the never-binds VBR control is within the path-noise floor of BF16 (KLD(BVC) <= 1.5 x KLD(MUB1)) | 0.6 |
| Q7 | B decodes faster than M at f16 (median M1 tok/s, QBB > QBM) | 0.55 |

If B does not load the file (Q1 fails), the remaining legs are not run and the failure is reported to buun with its log.

## Limits

One host and file, thinking off only, M1 short English factual questions, one run per arm except the M replay.

## Amendment 1 (2026-12-06 16:10, before any scored row): tensor split, and the buun build

**Why (Mark):** "check for tensor splitting support on the new build". .73's daily server runs `-sm tensor` (~1.7x on the dense
27B). Neither tree denies qwen4exp in `llm_arch_supports_sm_tensor`; buun's `80277b3d9` adds "-sm tensor TP support" for
Qwen 4. Qwen 4 has 2 KV heads, so 2 devices do not exceed `head_count_kv`.

| leg | build | split | KV | KLD | M1 |
|---|---|---|---|---|---|
| BTS | B | `-sm tensor` | f16 | yes | QBTS |
| MTS | M | `-sm tensor` | f16 | yes (if it loads; a refusal or abort is logged as the result) | -- |

| # | prediction | p |
|---|---|---|
| Q8 | buun tensor split matches the graph: KLD(BTS) <= 1.5 x KLD(MUB1) | 0.55 |
| Q9 | QBTS vs QBB: same grade on >= (QBMR agreement - 5) items | 0.55 |
| Q10 | tensor split decodes faster on buun: median M1 tok/s QBTS > QBB | 0.6 |

**Build note:** buun's first build failed fetching the prebuilt web UI (`LLAMA_USE_PREBUILT_UI`, HTTP error); it is rebuilt with
`-DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF` (no web page; inference code unchanged). Mainline built as registered.
