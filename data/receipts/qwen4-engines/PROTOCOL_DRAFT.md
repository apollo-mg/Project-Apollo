# DRAFT protocol: Qwen4-35B-A3B across engines on .73 -- buun's fork (VBR, TurboQuant KV) and Strata, against mainline (2026-12-04; nothing run)

**Why (Mark, 12-04):** Mark offered buun to validate his fork's Qwen 4 support once he merges mainline's `qwen4exp` graph
changes (mainline `74e7f4465`, "model: qwen4", touched `src/models/qwen4exp.cpp`; ggml-org's Qwen 4 GGUF declares
`qwen4exp`, the architecture buun gave VBR and TurboQuant KV in August for Flash-Next -- `docs/qwen4-vbr-plan.md`). Mark
plans to run Qwen 4 daily on .73 until the new 27B ships, and prefers buun's VBR; Strata shipped Qwen 4 support on 12-04
(0.2.26/0.2.27, release-day install bugs open). This becomes a prereg once buun's commit exists; it names that commit.

**Prior art:** `ledger_precheck.py "buun VBR KV TurboQuant validation qwen4exp"` -> buun VBR receipts: dynamic VBR is
default-on and bars draft-model speculation (INDEX L114); `-np 4` + `-sm tensor` + hybrid + VBR host cache aborted
(L130, fixed in buun `0b2789f23`, L134); the sm60 fp32 carve-out is carried by buun (compendium 194.md). VBR measurements
need `VBR_FREEZE=1` + `VBR_BUDGET_MIB` + a never-binds control (memory). Nothing on Qwen 4 in any engine but mainline
(`abstend/qwen4-35b-a3b/`).

## One file for every engine

Matched bytes, so differences are engines, not quants: Unsloth `Qwen4-35B-A3B-GGUF` **UD-IQ4_XS** (32.0 GB; Strata lists
it as supported; llama.cpp loads any GGUF). Pinned revision, sha256 checked on .73. Resident on the GPUs with the n-gram
table on disk: roughly 18-22 GB (to measure), which fits .73's 2x 16 GB with KV. Download needs Mark's OK at the time,
and .73's free space checked first (it was asleep on 12-04).

## Engines

| engine | build | KV |
|---|---|---|
| mainline (reference) | our `59b716523` + sm60 carve-out (already built on .194; build the same on .73, gcc-13) | f16 |
| buun | the commit that merges the qwen4exp changes, + carve-out (default in buun) | f16; static Turbo t8 / t4 / t3; dynamic VBR frozen at the floor Mark picks |
| Strata | release >= 0.2.28 (Linux CUDA engine; it bundles its own runtime) | its default, then `--kv int8` |

## Checks, in order (each engine restarted before each leg: server uptime is a variable)

1. **Loads and answers** (smoke): thinking off, the echo number and one capital; thinking on, reasoning separated.
2. **Graph correctness, llama.cpp engines:** KLD against a CPU reference (mainline CPU, wikitext, the stack-drift setup's
   10 chunks) and M1 thinking off greedy, buun vs mainline at f16 KV: same answer text expected on most items; any
   difference read against a mainline-vs-mainline replay (noise floor). A wrong lookup-table layer shows here.
3. **buun's KV ladder** (the reason to run buun): t8, t4, t3, and VBR frozen at the floor (VBR_FREEZE=1, VBR_BUDGET_MIB set
   so the floor binds, plus a budget that never binds as the control) -- each against buun f16: KLD, M1 thinking off
   (answer agreement, invented declined, hard right). Draft-model speculation off for every buun leg (VBR bars it); MTP
   as Mark's daily config sets it, held equal across legs.
4. **Strata:** M1 thinking off greedy and a speed leg; no KLD (no perplexity tool), so agreement with mainline's answers
   and the M1 rates are its correctness check.
5. **Speed, every engine:** prefill and decode at matched context, one slot, after a restart; clocks recorded (.73: 1,328
   MHz, 150 W).

## .73 rules

Pause the wake proxy and take the busy lock before anything loads; never `GGML_CUDA_P2P=1`; never serve a test model on
:8099; restore the daily server and the proxy afterwards and confirm it answers.

## Report

Facts to buun (Mark posts; ggml-org rules do not apply to buun's repo, but drafts go to Mark first): load result, KLD and
M1 agreement vs mainline, the KV ladder's costs, speed. A receipt here either way.
