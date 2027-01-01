# PREREG: buun's Qwen4-35B-A3B EXL3-KFC 3.00 bpw on the desktop RX 9070 XT, speed and fit

Written 2026-12-31, before the engine is built and before any run.

**Prior art checked:** `ledger_precheck.py "KFC 9070 EXL3 speed"` -> EXL3 on this card was timed on dense models only (`exl3-campaign/RESULT_EXL3_RDNA4*.md`, 09-13 to 09-26); this file was scored on one P100 (`RESULT_QWEN4_KFC.md`: no measurable loss against Q8_0, 0.70x the speed). New here: an EXL3 mixture-of-experts model on an AMD card.

**File:** `spiritbuun/Qwen4-35B-A3B-EXL3-KFC-3.00bpw` at revision `76f252f4`, 36.74 GB, every large file checked against its published sha256.

**Engine:** buun-llama-cpp at its newest commit on the day, built for ROCm (gfx1201). Read from the code beforehand, not timed: the fused expert step is skipped on AMD (`exl3.cu`, `ggml_cuda_exl3_moe_fused`).

**Method:** the prompts, script and settings of `ud35/speed_9070.sh` (f16 KV, one request at a time, thinking off, medians of three), the drafter switched off by name and checked in the log. Context 24K as there; if it does not fit, the largest of 16K, 8K and 4K that does, and the result says which. The desktop's own memory use and the spill area are recorded before and during the run; a run that spills is reported as such and does not settle the bets.

**The number the bets are about:** writing speed on the conversation prompt, no drafter.

| | tokens a second |
|---|---|
| Mark | 36 ("I like to leave lots of room for buun to fix things") |
| Claude | 45 |

For comparison, Unsloth's UD-IQ2_XS on the same card, same prompts, llama.cpp: 58 to 71 (`ud35/RESULT_UD35.md`).

**Afterwards, exploratory:** the same with the file's own drafter; whether `--lazy-mode on` lets the 20.8 GB lookup table stay on the SSD, and what that costs.

**A check that it answers sensibly** comes first: a few known prompts read by eye, and the same questions as on the P100. A fast engine that answers wrongly is reported as wrong.
