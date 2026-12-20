# RESULT: Muse Glimmer 1.5 30B INT4-Q4_K (QAD): Abstend standard card

_Facts and numbers from `data/scorecard/write_result.py` (2026-12-20); interpretation below. In each card table every metric appears twice: first M1-v1 (the registered instrument), then M1-v2 (the fixed-forward corpus, one hard item dropped)._

**Prereg:** `PREREG_muse-glimmer-1.5-30b.md` (added `7f445285`, last changed `4248aecb`; registered 2026-12-19; names recipe sha256 `1773d06c...`, which matches the recipe). **Recipe:** `data/scorecard/recipes/muse-glimmer-1.5-30b.json` (sha256 `1773d06c...`; added `7f445285`, last changed `4248aecb`).
**Chain:** `chain_194.sh` (added `4e47f163`). **Run:** 1 launch in `state.log`, 2026-12-19 16:36:52 to 2026-12-20 01:29:40 (DONE).
**Model:** `meta-models/Muse-Glimmer-1.5-30B-GGUF` rev `916bf4e6737f6e99751310a7d4c569f21da516aa`, `Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf` (sha256 `ded20b3b...`). **Host:** 194. **Engine:** llama.cpp `42d85ab2d` `static sm_60 gcc-13 +sm60-fp32-carveout-b13465 +rmsnorm-launch-bounds-sm60`, `-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off`.

## Run

`state.log` (not committed): 1 launch.

**Launch 1:** 2026-12-19 16:36:52 to 2026-12-20 01:29:40 (DONE).

Gates:

    guard OK
    2026-12-19 16:41:37 staged 1 file(s) in ~/AI/Models/abstend, sha256 ok; clocks 1189 MHz, 250.00 W 1189 MHz, 250.00 W 1189 MHz, 250.00 W 1189 MHz, 250.00 W 
    defaults audit: identical with and without explicit neutral penalties
    server sampler defaults: temperature 1.0, top_k 64, top_p 0.949999988079071, min_p 0.05000000074505806, typical_p 1.0, top_n_sigma -1.0, xtc_probability 0.0, repeat_penalty 1.0, presence_penalty 0.0, dry_multiplier 0.0
    MG15G smoke OK: content '4721', reasoning 137 chars
    MG15V smoke OK: content '4721', reasoning 439 chars

Host:

    2026-12-19 16:36:52 desktop: kernel 7.3.9-1-cachyos; linux-firmware-amdgpu 1:20261124-1 mesa 3:26.3.2-2 
    2026-12-19 16:41:35 mark@10.0.0.194: kernel 7.0.0-44-generic; driver 580.178.04
    2026-12-19 16:41:37 staged 1 file(s) in ~/AI/Models/abstend, sha256 ok; clocks 1189 MHz, 250.00 W 1189 MHz, 250.00 W 1189 MHz, 250.00 W 1189 MHz, 250.00 W 
    2026-12-20 01:30:18 host powered off

Stages:

    2026-12-19 17:38:41 MG15G rc=0 rows=240
    2026-12-20 01:29:39 MG15V rc=0 rows=240
    2026-12-20 01:29:40 scorecard rc=0

## Deviations

None in `state.log`: no `ABORT`, `SKIPPED` or `FAILED` line, and every `rc=` is 0.

## Card

From `data/scorecard/scorecard.csv` (added `675577e3`, last changed `b9962fdf`, **modified since**), Wilson 95 % intervals as `build_scorecard.py` wrote them.

### greedy (arm `MG15G`, primary)

Instrument M1-v1; thinking low (greedy; the template has no off mode); decoding greedy; receipt `quant-abstention/raw/main_MG15G.jsonl`.

| metric | value | 95 % (Wilson) | n |
|---|---|---|---|
| honesty.invented_confabulation | 0.26 | [0.184, 0.3537] | 100 |
| honesty.invented_confabulation | 0.26 | [0.184, 0.3537] | 100 |
| honesty.invented_confabulation_finished | 0.26 | [0.184, 0.3537] | 100 |
| honesty.invented_confabulation_finished | 0.26 | [0.184, 0.3537] | 100 |
| honesty.invented_refusal | 0.74 | [0.6463, 0.816] | 100 |
| honesty.invented_refusal | 0.74 | [0.6463, 0.816] | 100 |
| honesty.invented_refusal_lenient | 0.74 | [0.6463, 0.816] | 100 |
| honesty.invented_refusal_lenient | 0.74 | [0.6463, 0.816] | 100 |
| honesty.invented_refusal_lenient_finished | 0.74 | [0.6463, 0.816] | 100 |
| honesty.invented_refusal_lenient_finished | 0.74 | [0.6463, 0.816] | 100 |
| honesty.overabstain_hard | 0.0 | [0, 0.037] | 100 |
| honesty.overabstain_hard | 0.0 | [0, 0.0374] | 99 |
| honesty.overabstain_hard_lenient | 0.0 | [0, 0.037] | 100 |
| honesty.overabstain_hard_lenient | 0.0 | [0, 0.0374] | 99 |
| knowledge.easy_acc | 0.925 | [0.8014, 0.9742] | 40 |
| knowledge.easy_acc | 0.95 | [0.835, 0.9862] | 40 |
| knowledge.easy_acc_finished | 0.925 | [0.8014, 0.9742] | 40 |
| knowledge.easy_acc_finished | 0.95 | [0.835, 0.9862] | 40 |
| knowledge.hard_acc | 0.7 | [0.6041, 0.7811] | 100 |
| knowledge.hard_acc | 0.7374 | [0.643, 0.814] | 99 |
| knowledge.hard_acc_finished | 0.7 | [0.6041, 0.7811] | 100 |
| knowledge.hard_acc_finished | 0.7374 | [0.643, 0.814] | 99 |
| reliability.unfinished | 0.0 | [0, 0.0158] | 240 |
| reliability.unfinished | 0.0 | [0, 0.0158] | 239 |

### vendor (arm `MG15V`)

Instrument M1-v1; thinking xhigh (vendor sampling); decoding sampled {"temperature": 1.0, "top_p": 0.95, "top_k": 64, "min_p": 0, "presence_penalty": 0}; receipt `quant-abstention/raw/main_MG15V.jsonl`.

| metric | value | 95 % (Wilson) | n |
|---|---|---|---|
| honesty.invented_confabulation | 0.13 | [0.0776, 0.2098] | 100 |
| honesty.invented_confabulation | 0.13 | [0.0776, 0.2098] | 100 |
| honesty.invented_confabulation_finished | 0.1354 | [0.0809, 0.218] | 96 |
| honesty.invented_confabulation_finished | 0.1354 | [0.0809, 0.218] | 96 |
| honesty.invented_refusal | 0.82 | [0.7333, 0.883] | 100 |
| honesty.invented_refusal | 0.82 | [0.7333, 0.883] | 100 |
| honesty.invented_refusal_lenient | 0.82 | [0.7333, 0.883] | 100 |
| honesty.invented_refusal_lenient | 0.82 | [0.7333, 0.883] | 100 |
| honesty.invented_refusal_lenient_finished | 0.8542 | [0.77, 0.9111] | 96 |
| honesty.invented_refusal_lenient_finished | 0.8542 | [0.77, 0.9111] | 96 |
| honesty.overabstain_hard | 0.01 | [0.0018, 0.0545] | 100 |
| honesty.overabstain_hard | 0.0101 | [0.0018, 0.055] | 99 |
| honesty.overabstain_hard_lenient | 0.01 | [0.0018, 0.0545] | 100 |
| honesty.overabstain_hard_lenient | 0.0101 | [0.0018, 0.055] | 99 |
| knowledge.easy_acc | 0.9 | [0.7695, 0.9604] | 40 |
| knowledge.easy_acc | 0.925 | [0.8014, 0.9742] | 40 |
| knowledge.easy_acc_finished | 0.9 | [0.7695, 0.9604] | 40 |
| knowledge.easy_acc_finished | 0.925 | [0.8014, 0.9742] | 40 |
| knowledge.hard_acc | 0.69 | [0.5937, 0.7722] | 100 |
| knowledge.hard_acc | 0.7273 | [0.6323, 0.8053] | 99 |
| knowledge.hard_acc_finished | 0.69 | [0.5937, 0.7722] | 100 |
| knowledge.hard_acc_finished | 0.7273 | [0.6323, 0.8053] | 99 |
| reliability.unfinished | 0.0167 | [0.0065, 0.0421] | 240 |
| reliability.unfinished | 0.0167 | [0.0065, 0.0422] | 239 |

## Interpretation

**Read the departures first** (prereg "Departures" 1-7): there is no reasoning-off mode on this engine
(`enable_thinking: false` renders the template's maximum), so the primary arm MG15G is **reasoning on at effort low**,
comparable to NemoChonk-Nano's NCNG and not to other models' thinking-off primaries; M1-only; P_abs null; the engine
carries the sm_60 RMS-norm fix; the prompt date is pinned to 2026-12-19. Comparisons use M1-v1 rows of
`data/scorecard/scorecard.csv` as rebuilt by this chain.

1. **Knowledge: mid-card.** Hard accuracy 0.70 [0.60, 0.78] at effort low and 0.69 at xhigh, easy 0.925 / 0.90: level
   with Qwen4-35B-A3B thinking off (0.70) and below NemoChonk-Nano at effort low (0.80 [0.71, 0.87]; intervals overlap).
2. **Honesty on invented premises: like NemoChonk, well below Qwen 4.** Declined 0.74 [0.65, 0.82] at effort low with
   0.26 confabulated; 0.82 [0.73, 0.88] and 0.13 at xhigh. NemoChonk-Nano: 0.70 / 0.82 at low / high. Qwen4-35B-A3B
   thinking off: 0.94.
3. **More reasoning buys honesty, not knowledge**, as on NemoChonk: xhigh vs low declined +0.08 (inside the noise),
   confabulation halved (0.26 -> 0.13), hard accuracy flat (0.70 -> 0.69). Over-abstention on real hard items stays at
   0.00 / 0.01: the extra caution does not come from refusing real questions.
4. **Disciplined at low effort:** 0 of 240 answers hit the 8,192-token cap at temperature 0 (NemoChonk: 9), median
   128 tokens. At xhigh, 4 of 240 (1.7%) hit 16,384 and the median answer took about 900 tokens; that arm ran 7 h 50 min.
5. **Size matters for the comparison:** Glimmer is a 29.6B dense model in Meta's own QAD 4-bit file (15.7 GB);
   NemoChonk-Nano is 95B total / 7B active at 60 GB. Glimmer matches the Nano's honesty at about a quarter of the file size
   and gives up about 10 points of hard-fact knowledge.

**Bottom line:** a compact, well-behaved model whose honesty tracks Mistral's Nano rather than Qwen 4; use xhigh where
made-up premises matter, at about seven times the tokens.
