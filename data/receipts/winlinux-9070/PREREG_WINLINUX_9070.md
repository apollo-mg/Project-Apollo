# PREREG: Windows vs Linux local inference on one RX 9070 XT (end of 2026)

Written 2026-12-18, before any binary was downloaded or any run made. Revised the same day, still before any data,
after a review: pre-leg spill baseline, Linux GTT check, per-backend failure on Windows, `-fa on` for perplexity,
Linux tuning record, smoke test (below).

**Question.** On the same desktop and the same RX 9070 XT (gfx1201, 16 GB), with the same llama.cpp release,
the same model files and the same flags, how do Windows and Linux compare, as shipped, for local LLM inference?
Does each stack run at all, how fast is it, and does it compute the same thing?

**Motivation.** It is often said that Windows holds local inference back. **No specific external claim or figure is
being tested here:** none was quoted, so none is paraphrased. This is an independent measurement.

**Prior art checked:** `ledger_precheck.py "windows"` and `"vulkan"` -> no cross-OS measurement exists in the ledger.
`rdna4-moe-cache/RESULT_HIP_VULKAN.md` (08-12) built HIP and Vulkan on this card under Linux only (ROCm 7.2.4, RADV)
and left HIP-vs-Vulkan throughput untested (its P5). This adds the first Windows leg and the first measured
HIP-vs-Vulkan throughput on the 9070.

## What is compared, and what it really compares

| Arm | Binary (llama.cpp **b13368** = release v1.2.0, commit 7b923e60a) | GPU runtime / driver |
|---|---|---|
| L-VK | `llama-b13368-bin-ubuntu-vulkan-x64.tar.gz` | Mesa RADV 26.3.2 (CachyOS) |
| L-HIP | `llama-b13368-bin-ubuntu-rocm-10.0-x64.tar.gz` | ROCm 10.0 from the tarball, or system hip-runtime 10.2 (recorded with `ldd`) |
| W-VK | `llama-b13368-bin-win-vulkan-x64.zip` | AMD's Windows (Adrenalin) Vulkan driver |
| W-HIP | `llama-b13368-bin-win-rocm-10.0-x64.zip` | ROCm 10.0 (TheRock) from the zip and/or the Adrenalin driver's HIP runtime (recorded) |

Pinned sha256 digests (from the GitHub release API) are in `fetch_release.sh`. Both ROCm builds target gfx1201
(release.yml at 7b923e60a, `gpu_targets` lists gfx1200 and gfx1201).

**The Vulkan arms compare driver stacks, not kernels.** Linux uses Mesa's RADV; Windows uses AMD's proprietary
driver. A Vulkan difference is attributed to "the Windows platform stack as shipped", never to the Windows kernel
alone. The ggml_vulkan device line (driver name, matrix-core/coopmat support) is recorded from every log, because
that line alone can explain a prompt-processing gap.

## Models (fully GPU-resident, `-ngl 99`)

| Id | File | Bytes | sha256 |
|---|---|---|---|
| M1 dense | `gemma-4-12b-it-Q4_K_M.gguf` | 7,121,861,440 | `0a270ec9fe6b34f4a0d33992b6135117b484ebc4766ab76b51d4ae8c457e4c42` |
| M2 MoE | `gpt-oss-20b-UD-Q6_K_XL.gguf` | 12,041,000,128 | `f2ead52a7842a556ea10d5edd91a88e5af974856d2485ecaad3aade679832935` |

Text for the perplexity check: wikitext-2 `wiki.test.raw`, sha256 `173c87a53759e0201f33e0ccf978e510c2042d7f2cb78229d9a50d79b9e7dd08`.
Every file is hashed again on the far side before use (Windows: `Get-FileHash`), and a mismatch aborts the leg.

## Procedure

**Order: Linux (L1) -> Windows (W1) -> Linux (L2)**, on the same day where possible. L1 runs just before the reboot
into Windows; L2 just after the reboot back. The two Linux legs bound drift over the session.

Within each leg, for each model: four bench passes interleaved **VK, HIP, VK, HIP**, each a fresh process:

```
llama-bench -m <model> -dev <Vulkan0|ROCm0> -ngl 99 -fa 1 -p 512 -n 128 -d 0,8192 -r 5 -o jsonl
```

Then one perplexity run per model x backend:

```
llama-perplexity -m <model> -dev <dev> -ngl 99 -fa on -c 512 --chunks 40 -f wiki.test.raw
```

(llama-bench has its own parser and takes `-fa 1`; perplexity uses the common parser, which takes `on|off|auto`.)

**Smoke test before L1.** After download, each Linux binary runs once with exactly these arguments at tiny sizes
(`-r 1`, `--chunks 2`, `-dev` included). The Windows binaries are the same commit, so a flag the smoke test rejects
is fixed in both scripts and recorded as a pre-data deviation, never discovered on the Windows boot.

**Tool gate before staging.** release.yml builds only `ggml-hip` in the win-rocm job and merges the tools in from
the win-cpu zip. If the published win-rocm zip lacks `llama-bench.exe` or `llama-perplexity.exe`, the W-HIP arm uses
the win-cpu zip's tools with the win-rocm zip's backend DLLs, recorded as a pre-data deviation. On Windows a backend
with no tools is recorded as failed and the other backend still runs.

**Asserts, each aborting the arm (a failed arm is recorded as a capability result, not retried with extra installs):**
1. **No silent CPU fallback.** Both builds use `GGML_BACKEND_DL=ON`: if the GPU backend library fails to load, the
   tools continue on the CPU. Before each arm, `--list-devices` must show the intended device naming the RX 9070 XT;
   the bench is given that device explicitly; afterwards every JSONL row must report a `gpu_info` naming the 9070 and
   a `backends` field naming the intended backend.
2. **File identity.** Model, text and binary archive hashes match the values above before the leg starts.
3. **No VRAM spill (Windows).** WDDM does not fail when VRAM runs out; it pages into shared system memory and runs
   slowly. `typeperf` logs `GPU Adapter Memory` Dedicated and Shared Usage every second. An arm whose Shared Usage
   rises more than 512 MiB above the level before the leg's first arm is flagged SPILLED (a per-arm baseline would
   miss an arm that starts already spilled), and every cell that arm feeds is reported
   as SPILLED instead of compared.
   Linux logs `mem_info_gtt_used` and the same rule applies to GTT.

**Recorded, not changed** (settings are Mark's to make): Linux kernel, Mesa, hip-runtime version, the
libamdhip64 the HIP build actually resolves, `power1_cap` (330 W at writing) with its default and maximum,
`pp_od_clk_voltage`, whether a LACT or CoreCtrl tuning daemon is active, live sclk/mclk/power/temperature
at 1 Hz, free VRAM and the GPU-holding processes at the start. Windows: OS build, GPU driver version, active power
plan, hardware-accelerated GPU scheduling (registry, read-only), where `amdhip64*.dll` comes from, free VRAM from
`--list-devices`. Mark records the Adrenalin version and confirms Performance Tuning is at defaults. The
Windows side has no clock log: that is a known gap, bounded by the L1/L2 bracket and the pass-to-pass spread.

**Background load.** Browsers and chat apps are closed on both sides before each leg. On Linux the Claude app
stays open (it runs the leg); on Windows the script runs from a plain PowerShell window. Both are recorded.

**Load time is excluded.** Linux reads the models from NVMe (ext4); Windows reads the hash-identical copies from
the "Games 2TB" HDD (NTFS). Load time is not compared; llama-bench times only the GPU work.

## Metrics and decision rules

Per leg and cell (model x backend x test), the cell value is the **median of all 10 per-repetition tokens/s
samples** (2 passes x 5 repetitions, `samples_ts`).

- **Primary cells (8):** {M1, M2} x {VK, HIP} x {pp512, tg128} at depth 0.
- **Secondary (8):** the same at depth 8192.
- **Linux drift:** D = |L2 - L1| / mean(L1, L2). A cell with **D > 5% is VOID** (Linux did not reproduce itself).
- **Ratio:** R = W1 / mean(L1, L2).
- **Verdict per cell:** "Windows faster" or "Windows slower" if |R - 1| > max(3%, 2D); otherwise "no difference
  resolved".
- **Correctness:** cross-OS, same-backend perplexity agrees if |dPPL| / PPL <= 0.5%. The same-OS cross-backend gap
  (VK vs HIP) is reported beside it as the scale of an ordinary numeric-path change. L1 vs L2 perplexity (same
  binary, same OS) is expected to be identical and is the path-noise floor.
- **Capability:** for each OS x backend x model, whether it ran on the GPU at all, and free VRAM at start.

## Predictions

- **P1 (capability):** all four OS x backend arms run both models on the GPU, with no CPU fallback and no spill.
- **P2 (HIP decode):** W-HIP tg128 at depth 0 is within -10% to +3% of L-HIP on both models (same compiler and
  kernels; any loss is launch/submission overhead).
- **P3 (HIP prefill):** W-HIP pp512 at depth 0 is within +/-5% of L-HIP on both models.
- **P4 (Vulkan):** at least one of the four primary Vulkan cells shows a resolved difference (different drivers);
  direction not predicted.
- **P5 (correctness):** all four cross-OS same-backend perplexity pairs agree within 0.5%.
- **P6 (instrument):** Linux drift D <= 3% on every primary cell.

## Exploratory, not part of the verdicts

Which backend is faster on each OS. Depth-8192 cells. If an arm fails, the cause (missing DLL, driver too old,
flag rejected) as found in its log. A Windows-native stack (LM Studio, Lemonade, Ollama) may be added later as a
separate exploratory leg; it bundles a different llama.cpp version and is never pooled with these arms.

## Files

`fetch_release.sh` (download + verify + extract; runs only after Mark approves the downloads),
`stage_ntfs.sh` (copies models, text, Windows archives and the script to the Games drive, writes `MANIFEST.sha256`),
`run_linux.sh <L1|L2>`, `run_windows.ps1`, `analyze_winlinux.py`, `HANDOFF_WINDOWS.md`. Raw results under `raw/`.

## Addendum 1 (2026-12-18, after download and a Linux smoke test, before any leg)

Evidence in `raw/precheck/`. No leg has run; nothing below is a measurement of the Windows side.

1. **Downloads.** All four archives match their pinned digests. Both Windows zips contain `llama-bench.exe`,
   `llama-perplexity.exe` and `llama-cli.exe`, so the win-cpu zip is not needed.
2. **The Windows HIP backend needs a ROCm install the zip does not ship.** `ggml-hip.dll` imports `hipblas.dll` at
   load time (PE import table, not delay-load; `pe_imports.py`), and the zip bundles only `amdhip64_7.dll`,
   `rocm_kpack.dll` and `amd_comgr.dll`. This is intentional: release.yml copies those three and notes that the
   rocBLAS/hipBLAS libraries "resolve fine via PATH", and llama.cpp discussion #27047 (2026-08-14) tells Windows users
   to install ROCm separately. The Linux tarball is the same in kind: its `libggml-hip.so` resolves
   `libamdhip64.so.7`, `librocblas.so.5` and `libhipblas.so.3` from the system ROCm 10.2 in `/opt/rocm`.
   **So on both systems the ROCm build runs on a user-installed ROCm.** The Windows script now (a) records whether
   the HIP backend loads as shipped, then (b) if given `-RocmBin <folder>`, puts that folder on its own process PATH
   (no system change) for the HIP arms. Which ROCm the Windows side gets is Mark's decision, recorded here when made.
   P1 was written before this inspection and stands as written; it is judged on the configuration actually run.
3. **Every Windows binary needs the Visual C++ runtime** (`MSVCP140.dll`, `VCRUNTIME140.dll`, `VCRUNTIME140_1.dll`),
   which no zip bundles. The script checks System32 first and aborts with an instruction if any is missing.
4. **Smoke test (Linux, `-r 1`, `--chunks 2`):** every flag accepted (`-fa 1` for llama-bench, `-fa on` for
   llama-perplexity); rows report `backends` Vulkan / ROCm and `gpu_info` "AMD Radeon RX 9070 XT (RADV GFX1201)" /
   "AMD Radeon RX 9070 XT". Not data.
5. **Perplexity calibration (Linux only, 40 chunks):** M2 (gpt-oss) Vulkan 211.603 vs ROCm 211.641, 0.02% apart.
   M1 (Gemma 4 12B IT) Vulkan 464.47 vs ROCm 479.57, 3.2% apart; a CPU run of the first 5 chunks gives 424.8
   against Vulkan 406.4 and ROCm 445.8, so the two GPU paths sit about 4-5% either side of the CPU. An
   instruction-tuned Gemma on raw wikitext is in a high-perplexity regime where an ordinary numeric-path change
   moves PPL by percents. **Revised P5 rule:** cross-OS same-backend PPL agrees if |dPPL|/PPL <= max(0.5%, that
   model's Linux Vulkan-vs-ROCm gap, mean of L1 and L2). The original 0.5% verdict is reported beside it.
   The GPU-vs-CPU spread on Gemma 4 is exploratory and not followed up here.

## Addendum 2 (2026-12-18, Mark's decision on the Windows ROCm libraries, before any leg)

**Decision (Mark):** give the Windows HIP arm AMD's own ROCm 10.0 libraries, unpacked from AMD's official wheels
on Linux and staged beside the binaries, with nothing installed on Windows. The script still records the
as-shipped result first (HIP backend without them), then adds the folder to its own process PATH.

- Wheels from `https://stable.repo.amd.com/rocm/core/whl-next/` (the index the llama.cpp release CI installs from,
  `rocm[libraries]==10.0.0`). AMD's index publishes no hashes, so ours were recorded at download:
  `rocm_sdk_libraries-10.0.0-py3-none-win_amd64.whl` 116,831,755 B `bfc7a1bd3b6050fb4d36d8ac2eea80d3afd70c5604a29142463d6cb890fc73bf`;
  `rocm_sdk_device_gfx1201-10.0.0-py3-none-win_amd64.whl` 312,303,802 B `c6e4c5a0da941230bed975765e644597570081c9a41654d5a052c277167f4576`;
  `rocm_sdk_core-10.0.0-py3-none-win_amd64.whl` 758,050,981 B `066195cb0f7df02e6009facb17652dd992d13fae44d87652e5ab928d5b4f0851`.
  Every unpacked file matches its wheel's RECORD (467 + 626 files, 0 mismatches).
- **The core wheel is not staged:** its `amdhip64_7.dll`, `rocm_kpack.dll` and `amd_comgr.dll` are byte-identical to
  the three the llama.cpp zip already bundles (which load first, from the exe folder).
- **DLL closure (PE import tables):** `hipblas.dll` -> `rocsolver.dll`, `rocblas.dll` -> `libhipblaslt.dll` ->
  `origami.dll`, all in the libraries folder; everything else is the bundled HIP runtime or Windows/VC++ system DLLs.
  Nothing unresolved.
- **Kernel pack:** `rocblas.dll`, `rocsolver.dll` and `libhipblaslt.dll` look for `../.kpack/blas_lib_@GFXARCH@.kpack`
  relative to their own folder, which the device wheel supplies; AMD's layout is kept unchanged. A one-off probe with
  `ROCM_KPACK_DEBUG=1` (diagnostic, not data) logs the lookups on Windows.
- **Version asymmetry, recorded not removed:** Windows HIP uses ROCm 10.0 libraries (the version the release was
  built against); Linux HIP uses the distro's ROCm 10.2 (`/opt/rocm`), which is what a CachyOS user has. If a HIP
  gap appears, running the Linux leg against AMD's Linux 10.0 wheels is the follow-up that separates version from OS.

## Addendum 3 (2026-12-18, post hoc, exploratory; written before the leg)

**Leg L3: Linux with LACT at defaults**, at Mark's request after the result: performance level automatic, power cap at
the 304 W default, the driver's default profile. Same script, binaries, models and flags as L1/L2; the settings
actually in force are read from sysfs into `raw/L3/env.txt`, and the leg does not start unless the cap reads 304 W
and the level reads `auto`. Not part of the cross-OS verdicts. It answers Mark's own question from when he set LACT
up (does the extra power do anything for inference?) and bounds how much of Windows' Vulkan prefill deficit the cap
could explain.

Compared per cell against mean(L1, L2) (the tuned Linux), with the same band max(3%, 2D).
- **Q1 (prediction):** prompt 512 at depth 0 falls by more than the band on at least three of the four
  model x backend cells; L1/L2 prefill sat at the 330 W cap (median 328 W).
- **Q2 (prediction):** decode 128 at depth 0 stays within the band on all four cells (memory-bound).
- **Q3 (reported, no prediction):** L3 vs W1 for Vulkan prefill on M2: how much of the 5.2% Windows deficit remains
  once both systems run at stock power.

**Addendum 3 deviation (before the leg):** after Mark applied LACT automatic + 304 W, the driver kept the COMPUTE power profile (`pp_power_profile_mode` still marks 5 COMPUTE; LACT no longer sets it; it resets only at reboot). L3 therefore changes the power cap (330 -> 304 W) and performance level (manual -> auto) with the profile held at COMPUTE as in L1/L2: a cleaner single-variable test of the cap, but not "all defaults".
