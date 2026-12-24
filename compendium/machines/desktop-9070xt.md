# The desktop: RX 9070 XT (gfx1201, 16 GB), CachyOS, with a Windows 11 disk

The control-plane desktop. Linux (CachyOS) is the daily system; a separate Windows 11 disk (the Samsung 860 QVO
freed from .194) is booted only through F11. What is served where is in `STATUS.md`; rules in `AGENTS.md`. This page
holds what was measured on the box. Line rules: `compendium/README.md`.

## Tuning: the Linux side is not stock

- **The 9070 XT runs under LACT: 330 W power cap (default 304 W, max 374 W), COMPUTE power profile, manual
  performance level, no clock or voltage offsets.** `/etc/lact/config.yaml`, unchanged since 2026-10-01, so every 9070
  receipt since then ran this way. Prefill sits at the cap (busy median 328 W, sclk median 3119 MHz). Mark set it to mimic
  the extra power he used on this card under Windows. Record it in any comparison against a stock system (Windows
  Adrenalin was confirmed stock on 2026-12-18); do not change it (Mark's setting). (measured 2026-12-18;
  `data/receipts/winlinux-9070/RESULT_WINLINUX_9070.md`)

## Windows vs Linux

- **No OS wins across the board, and the backend matters more.** llama.cpp b13368 release binaries, same files:
  ROCm decode on Windows (zip's 10.0 runtime) beat Linux (distro 10.2) by 4.7% (Gemma 4 12B Q4_K_M) and 9.6%
  (gpt-oss-20b), prefill level; Vulkan on Windows (AMD driver) trailed Linux (RADV) on gpt-oss by 5.2% prefill and
  3.5% decode. Decode moved opposite ways by backend, so the gaps sit in the driver/runtime stacks; OS and ROCm
  version are not separated. (measured 2026-12-18; `data/receipts/winlinux-9070/RESULT_WINLINUX_9070.md`)
- **llama.cpp's Windows ROCm zip does not load by itself:** `ggml-hip.dll` imports `hipblas.dll`, which the zip
  omits by design (llama.cpp discussion #27047). AMD's `rocm_sdk_libraries` + `rocm_sdk_device_gfx1201` wheels
  (10.0), unpacked into one folder and put on the process PATH, made every arm run; nothing installed. Every Windows
  binary also needs the VC++ 2015-2022 x64 runtime. (measured 2026-12-18;
  `data/receipts/winlinux-9070/PREREG_WINLINUX_9070.md` Addenda 1-2, `RESULT_WINLINUX_9070.md`)
- **Windows reads the hardware clock as local time, so its timestamps ran five hours fast** after a Linux session
  (Linux keeps the clock in UTC). Correct Windows-side timestamps before comparing them with Linux logs. (measured
  2026-12-18; `data/receipts/winlinux-9070/RESULT_WINLINUX_9070.md`)
- **A new llama.cpp step can run on the processor here without a word:** some allow-lists name CUDA but not "ROCm", the name AMD builds register under. Look for `graph splits` far above 2 or a "not supported" in `test-backend-ops -b ROCm0`. Dory 2.0's branch: one added name,
  1.36x (`tools/patches/dory2-gdn-rocm.patch`; vethoi reported it first). (measured 2026-12-23; `data/receipts/dory2/RESULT_DORY2.md`)
