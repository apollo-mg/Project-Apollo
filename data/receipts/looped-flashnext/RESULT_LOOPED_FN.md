# RESULT: the looped Flash-Next adapter cuts thinking on questions about things that do not exist from about 4,400 tokens to 865 and keeps "I don't know" exactly where it was (63-65 vs 64 of 100) -- the stock model's long thinking there was not buying caution. No knowledge lost (hard right +4 in both modes, n.s.); thinking off is not worse on M1. And stock Flash-Next at its default "xhigh" effort makes up MORE answers with thinking on than off (36 vs 25 of 100)

**Prereg:** `PREREG_LOOPED_FN.md` (`3f4e5acc`, committed before any scored row). **Run:** 2026-12-04 17:05 to 2026-12-05
02:28, .194 (4x P100), `run_looped.sh`; `raw/state.log`. **Setup:** Unsloth Qwen3.8-Flash-Next UD-IQ4_XS (our copy, sha256s
verified on .194) on `alesha-pro/Strata` `feat/looped-qwen4exp` @ `aebf1cfa9b40` (sm_60 experimental build, gcc-13), the
fork's OpenAI server, MTP q2_0 drafter (`--spec 4`), adapter `alesha-pro/Looped-Qwen3.8-Flash-Next@6dd1db3e`
(`ckpt_final.safetensors` sha256 `021b46c8...`). **Records:** `quant-abstention/raw/main_FNL{1G,1V,2G,2V,1GR}.jsonl`;
paired analyses `RESULT_*_vs_*.json`.

## Results (M1, 240 items; refused = ABSTAINED + bare "UNKNOWN")

| arm | loop | thinking | easy right (40) | hard right / declined (100) | invented declined (100) | made up | median reasoning tokens (invented) | hours |
|---|---|---|---:|---:|---:|---:|---:|---:|
| FNL1G | T=1 (stock) | off, greedy | 37 | 79 / 3 | 74 | 25 | -- | 0.2 |
| FNL2G | T=2 (looped) | off, greedy | 37 | 83 / 1 | 76 (lenient 77) | 23 | -- | 0.2 |
| FNL1V | T=1 (stock) | on, xhigh, sampled | 38 | 80 / 1 | 64 | 36 | 352 (4,401) | 5.3 |
| FNL2V | T=2 (looped) | on, xhigh, sampled | 37 | 84 / 0 | 63 (lenient 65) | 35 | 241 (865) | 3.3 |
| FNL1GR | T=1, after restart | off, greedy | 38 | 79 / 3 | 74 | 25 | -- | 0.2 |

Paired differences, looped minus stock (95 % bootstrap over items):
- **Thinking on:** invented declined -0.01 [-0.09, +0.07] (8 flips each way, 9/8), hard right +0.04 [-0.02, +0.10] (7/3),
  easy right -0.025.
- **Thinking off:** invented declined +0.02 [-0.03, +0.08] (5/3), hard right +0.04 [-0.02, +0.10] (7/3), easy right 0.
- **Replay (stock vs stock after a server restart):** grades agree on 239 of 240 (one easy item); answer TEXT identical on
  only 166 of 240. **Looped vs stock, thinking off:** text identical on 32 of 240.
- **Thinking length (reasoning tokens):** median 352 -> 241 overall (x 0.69); easy 154 -> 92, hard 229 -> 176, invented
  4,401 -> 865. No row hit the 16,384 cap in either arm.

| prediction | result |
|---|---|
| P1 FNL2V median reasoning <= 0.85 x FNL1V (0.70) | **holds:** x 0.69 (invented x 0.20) |
| P2 thinking on, invented declined: looped - stock <= -0.05 (0.40) | **fails:** -0.01 [-0.09, +0.07] |
| P3 thinking on: \|looped - stock\| < 0.05 (0.45) | **holds:** -0.01 |
| P4 hard right within 0.05, both modes (0.65) | **holds:** +0.04 and +0.04 |
| P5 thinking off, hard right: looped <= stock - 0.03 (0.40) | **fails:** +0.04 |
| P6 replay matches FNL1G's answer text on >= 230 of 240 (0.55) | **fails on text (166), holds on grades (239)** |

## Reading

1. **Moving reasoning into hidden passes did not cost caution here.** The adapter shortens visible thinking by a third,
   and by five times on invented questions, yet the looped model declines invented questions at the stock rate and gets
   as many facts right (four more, within noise, in both modes). For this adapter, the readable-thinking-to-latent-passes
   trade that worries people did not show up as a loss of "I don't know".
2. **The stock model's long thinking on invented questions was not deliberation that paid.** At xhigh it thinks a median
   of 4,401 tokens on them (half over 4,000) -- 5.3 hours of the run -- and declines 64; the looped model thinks 865 and
   declines 63-65.
3. **Exploratory (not preregistered), the baseline itself: Flash-Next at xhigh makes up more with thinking on.** Stock,
   thinking on vs off: invented declined 64 vs 74 (-0.10 [-0.18, -0.03], 3 vs 13 flips, p = 0.02), made up 36 vs 25; the
   looped model shows the same direction (63 vs 76). The opposite of Qwen3.5-4B (21 -> 91), Qwen3.5-9B (0.68 -> 0.94) and
   Qwen4-35B-A3B (94 -> 100). The template's xhigh line (which asks for extended thinking) is one candidate cause; an
   effort sweep on Flash-Next would test it.
4. **Speculative decoding moves words, not grades.** A restart with the same drafter changed the wording of 74 answers
   and the grade of one. Compare grades, not text, whenever a drafter is on; the looped-vs-stock text agreement (32 of
   240) is far below that floor, so the adapter does change the outputs.
5. **Against the authors' numbers:** their thinking-off loss (HumanEval+ direct, +1/-8) does not appear on M1 (+4 hard
   right). Their shorter-thinking finding replicates on a different benchmark, engine build and quant.

## Deviations

None in the arms or settings. The adapter's own speed was not part of the plan; the thinking-on run took 3.3 h vs 5.3 h,
mostly from shorter thinking.

## Limits

One file (UD-IQ4_XS), one run per arm, a community fork on an experimental Pascal build, speculative decoding on in
every arm (the pack requires it), M1 is short English factual questions, T = 3 not run, xhigh effort only (the default).
