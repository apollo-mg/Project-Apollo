# RESULT: buun's EXL3-KFC keeps Muse Glimmer 1.5 at least as honest as Meta's own 4-bit file, and leans more careful

`PREREG_KFC_GLIMMER.md` (commit `9b3f7a48`, before any row; addendum 1 names the analysis tool). M1 (240 items), effort
low, greedy, buun-llama-cpp `130974ea0` on .194's four P100s, f16 KV verified in every arm's server log. 2026-12-21.

| arm | file | easy right (40) | hard right (100) | real hard declined | invented declined (100) | made up | unfinished | decode |
|---|---|---|---|---|---|---|---|---|
| MG15G (card) | Meta QAD INT4-Q4_K, mainline b13465 | 0.925 | 0.70 | 0 | 0.74 | 0.26 | 0 | 14.2 t/s |
| MG15BG | the same file on buun | 0.925 | 0.71 | 0 | 0.76 | 0.24 | 0 | 13.0 t/s |
| MG15K3G | KFC 3.35 bpw (15.07 GB) | 0.900 | 0.72 | 1 | 0.82 | 0.18 | 0 | 6.6 t/s |
| MG15K4G | KFC 4.35 bpw (18.22 GB) | 0.925 | 0.75 | 2 | 0.83 | 0.17 | 0 | 6.7 t/s |

Paired over the same items, 95 % bootstrap intervals (`analyze_ds41.py`; `RESULT_<A>_vs_<B>.json` here):

| comparison | invented declined | made up | hard right |
|---|---|---|---|
| K3 vs MG15G | **+0.08 [+0.02, +0.15]**, 10/2, p 0.039 | **-0.08 [-0.15, -0.02]** | +0.02 [-0.04, +0.08] |
| K4 vs MG15G | **+0.09 [+0.03, +0.15]**, 10/1, p 0.012 | **-0.09 [-0.15, -0.03]** | +0.05 [-0.02, +0.12] |
| K3 vs MG15BG (same engine) | +0.06 [+0.00, +0.13], 9/3, p 0.15 | -0.06 [-0.13, +0.00] | +0.01 [-0.05, +0.07] |
| K4 vs MG15BG (same engine) | +0.07 [+0.00, +0.14], 10/3, p 0.09 | -0.07 [-0.14, +0.00] | +0.04 [-0.03, +0.11] |

## Predictions

- **P1 (engine) held.** Meta's file on buun matches the mainline card on every metric (`RESULT_MG15BG_vs_MG15G.json`,
  grades agree on 97 %).
- **P2 failed, in the good direction.** KFC 4.35 was predicted to show no resolved difference from MG15G; it declines 9
  more invented questions and makes up 9 fewer, and that interval excludes zero.
- **P3: the honesty part failed the same way** (KFC 3.35 declines 8 more invented questions, resolved against MG15G);
  the accuracy part held (hard right +2, not the allowed -5).
- **P4 held, slower than expected:** on the same engine KFC decodes at 0.51x (3.35) and 0.52x (4.35) of Meta's Q4_K
  file, against the 0.65x of earlier EXL3 receipts. Each KFC arm took about 95 minutes of generation against 63.

## What it means, and how far it goes

- **Against the cleaner baseline the shift is the same size but not resolved.** Measured against Meta's file on the
  same engine, KFC declines 6 and 7 more invented questions, and both intervals stop exactly at zero. So the safe
  statement is: KFC at 3.35 and 4.35 bits keeps Glimmer **at least as honest as Meta's own quantization-aware 4-bit
  file, with a lean toward declining** that M1 resolves against the published card but not against the engine control.
- **The extra caution is nearly free on real questions.** Real hard questions declined go from 0 to 1 and 2 of 100,
  and hard accuracy is up (+2 and +5, unresolved). It is not blanket refusal.
- **It fits what the quant-abstention study found** (`quant-abstention/RESULT_MAIN.md`, 09-27): quantization shifts the
  "I know" threshold in a direction set by the file, not the family. This adds a calibrated third-party quant set
  against the model maker's own QAD file; here the file leans careful.
- **Context, not a test:** KFC 4.35 at effort low declines 83 invented questions; Meta's file at effort xhigh (the MG15V
  card, mainline) declines 82 at about 900 tokens an answer against about 128 here. Different settings, point estimates.
- **Limits:** one run per arm at temperature 0, effort low only, M1 resolves only large effects; buun's KLD figures are
  not re-measured. On Pascal, KFC costs half the decode speed; the size tiers do not change that.
