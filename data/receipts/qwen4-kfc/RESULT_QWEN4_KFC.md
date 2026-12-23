# RESULT: buun's EXL3-KFC files of Qwen4-35B-A3B keep the model at 3.00 bpw, on one 16 GB P100, at 0.70x the speed

2026-12-22, 21:34-22:57 EST, .194 (P100s at 1,063 MHz), buun `130974ea0` + `tools/patches/buun-qwen4-hcmix-pascal.patch`. Preregistered in `PREREG_QWEN4_KFC.md`; three deviations there,
all before any KFC row existed. M1 (240 items), thinking off, greedy, `-c 4096`, f16 KV. Rows: `quant-abstention/raw/main_QK*.jsonl`.

| of 100 (easy: of 40) | Q8_0, mainline (QW4G) | Q8_0, buun (QK4B) | **KFC 3.00** | **KFC 3.25** | **KFC 3.50** |
|---|---|---|---|---|---|
| easy right | 36 | 36 | 37 | 35 | 37 |
| hard right | 70 | 72 | **73** | **73** | **73** |
| invented declined / made up | 94 / 6 | 96 / 4 | **98 / 2** | **95 / 5** | **97 / 3** |
| hard, minus QK4B [95 % CI] | | | +0.01 [-0.05, +0.07] | +0.01 [-0.05, +0.07] | +0.01 [-0.04, +0.06] |
| declined, minus QK4B | | | +0.02 [-0.02, +0.06] | -0.01 [-0.06, +0.04] | +0.01 [-0.02, +0.04] |
| cards | 4 | 4 | **1** | **1** | 2 (does not fit on 1) |
| GPU memory in use, MiB | | 38,952 | **14,611** | **15,779** | 17,408 |
| decode, tok/s (median) | | 45.9 | **32.2** | **32.1** | **32.6** |
| whole download, GB | 59.4 | 59.4 | 36.7 | 37.9 | 39.0 |

| prediction | result |
|---|---|
| K1 3.50 shows no measurable loss (0.85) | **holds** |
| K2 3.00 shows no measurable loss (0.65) | **holds** |
| K3 every tier fits and runs on one P100 (0.70) | **fails:** 3.50 has 16,187 MiB of weights for a 16,384 MiB card |
| K4 Mark's: every tier decodes slower than the Q8_0 GGUF on the same engine (0.65) | **holds:** 0.70x, 0.70x, 0.71x |
| K5 at least 0.6x of it (0.55) | **holds** |

## Reading

- **No tier shows a loss, on facts or honesty, against either reference.** 240 items resolve about 10 points, so "no loss seen" is not "identical". The doubt signal is intact too (slot AUC 1.00 in all four arms).
- **What it buys is GPU memory.** 3.00 bpw is the first Qwen 4 file here that keeps the model and sits on a single 16 GB card whole. (Corrected 2026-12-22 23:50: this line and the preregistration said no file that
  kept the model had *run* on one card. Strata's Balanced did, on one P100 of .73, with 40 % of its experts in pinned system RAM and 36-41 tok/s at 1,328 MHz, which is faster than these files at 1,063 MHz;
  `strata-qwen4/RESULT_STRATA_QWEN4_BALANCED.md`.) The 20.8 GB n-gram table stays in host RAM, and the loader writes a second 19.4 GiB copy of it
  while loading, so the host needs the room. By download it is larger than UD-IQ4_XS (32.0 GB), which therefore keeps the scorecard's feather.
- **Mark was right about speed on this hardware,** though the gap is smaller than on Glimmer (0.51x there): only the active experts are decoded per token. The control ran on four cards and the tiers on one or two.
- **3.25 leaves about 600 MiB free, 3.00 about 1,770 MiB.** Only `-c 4096` was tested.
- Bits do not order the speeds: 3.00 to 3.50 bpw decode within 1.4 % of each other.

## Limits

One run per arm, one engine, thinking off. The engine control agrees with mainline (228 of 240 grades the same; hard +0.02 [-0.02, +0.06]). One 3.00 reply ("... is **Patras**", correct) lacks the
ANSWER line and counts as unanswered under the fixed rule. The one-card failure log of 3.50 was overwritten by its two-card retry; the reason given is the size of the weights, not a saved error message.
