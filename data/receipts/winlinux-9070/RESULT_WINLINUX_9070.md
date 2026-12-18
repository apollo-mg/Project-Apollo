# RESULT: Windows vs Linux local inference on one RX 9070 XT (2026-12-18)

Prereg: `PREREG_WINLINUX_9070.md` (+ Addenda 1 and 2, both before any leg). Raw: `raw/L1`, `raw/W1`, `raw/L2`;
analysis `raw/analysis.json`, `raw/analysis.md` (`analyze_winlinux.py`). llama.cpp b13368 (v1.2.0) release
binaries on both systems; Gemma 4 12B IT Q4_K_M (M1, dense) and gpt-oss-20b UD-Q6_K_XL (M2, MoE), fully on the GPU.

**Headline.** Neither system wins across the board, and the stack you pick matters more than the OS.
- **ROCm (HIP): Windows decodes faster:** +4.7% (M1) and +9.6% (M2) tokens/s, with prompt processing level
  (+1.2%, -2.6%).
- **Vulkan: Windows is slower on the MoE model** (M2: prompt -5.2%, decode -3.5%; -15.5% prompt at 8K depth) and
  level on the dense one at depth 0.
- **As shipped, Windows ROCm does not run at all:** the HIP backend fails to load without AMD's hipBLAS/rocBLAS,
  which the zip does not include (by design; Addendum 1). With AMD's ROCm 10.0 libraries beside it, it ran every arm.
- **Two confounds, not removed, pointing different ways** (below): Linux ran with LACT tuning (330 W cap vs the
  304 W default, COMPUTE profile), which favours Linux where power binds (prefill); and Linux HIP ran on the
  distro's ROCm 10.2 runtime and libraries vs the zip's 10.0 runtime on Windows, direction unknown and **the
  likeliest cause of Windows' HIP decode lead**. So the HIP decode cells compare *Windows + ROCm 10.0* against
  *Linux + ROCm 10.2*; OS and runtime are not separated, by the same rule the prereg applies to Vulkan drivers.
- **The OS itself is unlikely to be the story:** decode moved in opposite directions by backend (gpt-oss: Vulkan
  Linux 200 vs Windows 193 t/s; ROCm Linux 155 vs Windows 170). Anything backend-agnostic, such as the OS scheduler
  or power headroom, cannot produce both signs; the differences live in the driver and runtime stacks.

## The instrument held

- Linux reproduced itself: L1 vs L2 drift <= 0.6% on every cell (P6 holds). L1 ran 13:34-13:39 EST, Windows
  ~13:58-14:06, L2 14:08-14:13: the whole bracket is 40 minutes.
- All 48 bench arms (16 per leg) passed the device asserts: every JSONL row names the RX 9070 XT and the intended
  backend; no CPU fallback. All 12 perplexity arms ran.
- Same configuration on every leg: every non-timing llama-bench field (build commit, threads, batch/ubatch, KV
  types, flash attention, mmap, layers, split mode, ...) is identical across L1, W1 and L2 for every arm; the only
  difference is the driver suffix in `gpu_info` ("(RADV GFX1201)" on Linux Vulkan).
- **No spill on either side.** Largest bench-arm rise above the pre-leg baseline: Linux Vulkan 495 MiB GTT, Windows
  Vulkan 490 MiB shared, i.e. the same host-visible buffers the Vulkan backend allocates on both systems; HIP arms
  33 MiB (Linux) and 141-173 MiB (Windows). All below the 512 MiB rule, which turned out to sit close to Vulkan's
  normal host allocation: a future version should set it relative to the same arm on the other OS.

## Primary cells (depth 0), tokens/s, median of 10 samples per leg

| model | backend | test | L1 | W1 | L2 | Windows / Linux | verdict (band max(3%, 2D)) |
|---|---|---|---|---|---|---|---|
| M1 Gemma 4 12B | Vulkan | prompt 512 | 2956.9 | 2880.6 | 2946.3 | 0.976 | no difference resolved |
| M1 Gemma 4 12B | Vulkan | decode 128 | 72.9 | 71.8 | 72.7 | 0.986 | no difference resolved |
| M1 Gemma 4 12B | ROCm | prompt 512 | 2649.4 | 2679.0 | 2647.5 | 1.012 | no difference resolved |
| M1 Gemma 4 12B | ROCm | decode 128 | 67.9 | 71.0 | 67.7 | **1.047** | Windows faster |
| M2 gpt-oss-20b | Vulkan | prompt 512 | 6732.7 | 6362.9 | 6690.5 | **0.948** | Windows slower |
| M2 gpt-oss-20b | Vulkan | decode 128 | 200.0 | 192.9 | 199.9 | **0.965** | Windows slower |
| M2 gpt-oss-20b | ROCm | prompt 512 | 6128.8 | 5963.1 | 6121.0 | 0.974 | no difference resolved |
| M2 gpt-oss-20b | ROCm | decode 128 | 155.4 | 170.1 | 155.0 | **1.096** | Windows faster |

Secondary (depth 8192): Vulkan prompt is where Windows loses most (M1 0.956, M2 **0.845**); ROCm decode keeps its
Windows lead (M1 1.038, M2 1.071); ROCm prompt M1 0.996, M2 0.959. Full table in `raw/analysis.md`.

Exploratory, same OS: Vulkan out-prefills ROCm on both models and both systems (M2 Linux 6.7K vs 6.1K t/s), and
out-decodes it on Linux (M2 200 vs 155 t/s); on Windows ROCm narrows the M2 decode gap (193 vs 170).

## Predictions

- **P1 (capability): holds for the configuration run, fails as shipped.** All four arms ran both models on the GPU
  with no fallback and no spill, but only after AMD's ROCm 10.0 libraries were supplied; the Windows script recorded
  "HIP as shipped: no device: backend did not load" first.
- **P2 (Windows HIP decode within -10% to +3%): FALSIFIED**, in the unexpected direction: +4.7% and +9.6%.
- **P3 (Windows HIP prompt within +/-5%): holds** (+1.2%, -2.6%).
- **P4 (at least one resolved Vulkan cell): holds** (M2 prompt and decode, Windows slower).
- **P5 (cross-OS perplexity agreement, revised rule): fails on one of four pairs.** M2 ROCm is bit-identical
  (211.6411 both systems); M2 Vulkan -0.4999% (inside the 0.5% tolerance by a hair: different Vulkan drivers,
  different rounding); M1 Vulkan -0.75% (tolerance 3.15%); **M1 ROCm -3.55% (tolerance 3.15%): fails.** Under the
  original 0.5% rule both M1 pairs fail.
- **P6 (drift <= 3%): holds** (max 0.6%).

**On Gemma 4, Linux HIP sits apart from the other three GPU paths** (479.57, against Windows HIP 462.55, Windows
Vulkan 461.01, Linux Vulkan 464.47), but agreement among GPU paths does not make them right: in the 5-chunk CPU
reference (Addendum 1) Linux Vulkan sat about as far below the CPU as Linux HIP sat above it. gpt-oss on HIP is
bit-identical across systems, so the HIP kernels agree where they are the whole story; what differs between the
two HIP arms is the ROCm runtime and BLAS libraries (Linux 10.2, Windows 10.0). Hypothesis that the version moves
Gemma 4's numerics, not yet tested.

## Confounds (recorded, not removed: settings are Mark's)

1. **Linux was tuned, Windows (as far as known) was not.** LACT (`/etc/lact/config.yaml`) sets `power_cap: 330.0`
   (default 304 W, max 374 W), power profile COMPUTE, performance level manual. Live logs: busy sclk median 3119 MHz,
   power median 328 W (pinned at the cap during prefill), junction max 80 C. Windows has no clock log, and Adrenalin's
   tuning was **stock**: Mark confirmed Adrenalin was at bone-stock values (2026-12-18, after the run). Mark set the
   LACT cap on purpose, to mimic the extra power headroom he had used on this card under Windows, as an experiment he
   never compared. LACT here sets no clock or voltage offsets (`/etc/lact/config.yaml`, unchanged since 2026-10-01:
   power cap, profile, performance level, fan curve, all power states enabled). The cap favours Linux in power-limited
   work (prompt processing), so the Windows Vulkan prompt deficit is an upper bound on the OS effect; it cannot
   explain Windows' HIP **decode** lead (see the opposite-sign argument above).
2. **ROCm runtime and library version, direction unknown:** Linux HIP resolved `/opt/rocm` 10.2 (hip-runtime-amd
   10.2-1, rocblas 10.2-3, hipblas 10.2-1.1); Windows used the zip's HIP runtime `amdhip64_7.dll` 10.0.3581 plus AMD's
   10.0 rocBLAS 5.6 / hipBLAS 3.6. Decode is launch- and memory-bound, so the runtime is the leading candidate for the
   HIP decode gap.
3. **Different Vulkan drivers by construction:** RADV (Mesa 26.3.2) vs AMD proprietary (Adrenalin driver
   32.0.32031.5009, 2026-12-12). Same reported capabilities (KHR_coopmat_m1, int dot, bf16, fp8; RADV reports fp16 as
   `dot2`).
4. **Windows ran on the Balanced power plan**, hardware GPU scheduling at its default.

**Follow-ups that would separate these, each a 5-minute Linux-only leg (exploratory, post hoc):** (a) Linux HIP
through the Arch 10.1 runtime already on disk (`tools/rocm101arch.sh`): does the runtime version move decode? No
download. (b) Linux HIP against AMD's Linux ROCm 10.0 wheels (`LD_LIBRARY_PATH`): matches Windows' versions exactly,
testing both the decode gap and the Gemma 4 perplexity. Needs a download. (c) Linux with LACT at defaults (304 W,
default profile): Mark's setting.

## Deviations and notes

- **Windows' clock ran five hours fast** (it read the UTC hardware clock as local time), so every W1 timestamp is
  +5 h. Internally consistent: the typeperf spill check aligns. Real W1 window from the L1/L2 bracket: ~18:58-19:06 UTC.
- **Analyzer fix after the run:** the spill filter matched `M1_vk_ppl` as a bench pass of `M1_vk` (prefix
  `_p`); perplexity arms feed no speed cell. Fixed to match `_p<digits>` only; no rule changed. Before the fix every
  cell read SPILLED through perplexity arms (Vulkan perplexity holds ~1 GB host memory on both systems).
- The `ROCM_KPACK_DEBUG=1` probe logged no kpack lines; whether rocBLAS kernels were loaded at all for the M1 probe
  is not known. The HIP arms ran, which is the result that matters.
- Hash re-check of the 20 GB staged set on Windows took 3 minutes from the HDD; every file matched.

## Addendum 3 result: Linux at the 304 W default (leg L3, post hoc)

L3 ran 2026-12-18 19:55-20:00 UTC with LACT at automatic and the 304 W default cap; the driver kept the COMPUTE
profile, so the cap (330 -> 304 W) and performance level (manual -> auto) are what changed. Live: busy sclk median
3020 MHz (tuned 3119), power median 300 W (tuned 328). All 16 bench arms passed the device asserts.
`analyze_l3.py`, `raw/analysis_L3.json`.

- **Q1 (prefill falls beyond the band on >= 3 of 4 cells): FAILS, 0 of 4.** Prefill fell 2.1-2.7% at depth 0 on all
  four cells (L3/tuned 0.973, 0.976, 0.976, 0.979) and 1.1-2.4% at 8K, every prefill cell lower, but each inside the
  3% band. **Mark's 26 W is worth about 2.5% of prompt speed on this card.**
- **Q2 (decode flat on all four): holds.** L3/tuned 0.994-0.998 at depth 0; decode does not care about the cap.
- **Q3 (point estimates, each inside the band): the cap may account for about half of Windows' Vulkan prefill
  deficit at short context and none of it at long context.** M2 Vulkan prompt, Windows vs stock-power Linux: 0.972 at depth 0 (vs 0.948 against tuned Linux), but
  **0.855 at 8K** (vs 0.845): the deep-context gap belongs to the AMD Windows Vulkan driver. Windows' ROCm decode lead
  is unchanged against stock Linux (M1 1.053, M2 1.098), as the opposite-sign argument predicted.
- LACT restored or not is Mark's call; this leg changes no published cross-OS verdict.
