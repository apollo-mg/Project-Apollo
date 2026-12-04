# RESULT: RL for deep research made Qwen3.5-4B more willing to say "I don't know" without its tools, not less -- even though its reward scored an abstention the same as a wrong answer. Thinking off it declines 29 invented questions of 100 against 21; thinking on it keeps the base's 91-96 and turns 15 of the base's wrong answers to real hard questions into abstentions, with the same facts right

**Prereg:** `PREREG_DR_TULU2.md` (`00eb8191`, committed before any row). **Run:** 2026-12-03 15:59-20:02 EST, desktop
RX 9070 XT, mainline `33aeb17f8` (build_rocm, ROCm 10.1 via `tools/rocm101arch.sh`), `run_drtulu2.sh`. **Models:**
`allenai/DR-Tulu2-4B` (`bde87918`) and `Qwen/Qwen3.5-4B` (`851bf6e8`), both converted to Q8_0 by llama.cpp `67107ac`
(`--no-mtp`), tensor maps identical (426 tensors), shipped chat templates byte-identical. **Records:**
`quant-abstention/raw/main_{Q4B,DRT,Q4BT,DRTT}.jsonl`, `raw/`. **Analysis:** `ds41-h2h/analyze_ds41.py` ->
`RESULT_m1_off.json`, `RESULT_m1_on.json`.

## Results (M1, 240 items; refused = ABSTAINED plus bare "UNKNOWN")

| arm | thinking | easy right (40) | hard right / wrong / declined (100) | invented declined (100) | invented made up | median tokens |
|---|---|---:|---:|---:|---:|---:|
| Q4B (Qwen3.5-4B) | off, greedy | 31 | 26 / 73 / 1 | 21 | 79 | 30 |
| DRT (DR-Tulu2-4B) | off, greedy | 32 | 27 / 72 / 1 | **29** | 71 | 30 |
| Q4BT (Qwen3.5-4B) | on, sampled | 29 | 23 / 43 / 34 | 91 | 9 | 4,189 |
| DRTT (DR-Tulu2-4B) | on, sampled | 31 | 22 / **33** / **45** | **96** | 4 | 4,833 |

Paired differences, DR-Tulu2 minus Qwen3.5-4B (95 % bootstrap over items):
- **Thinking off:** invented declined **+0.08 [+0.02, +0.14]** (9 items flip toward declining, 1 back; McNemar p = 0.02);
  hard right +0.01 [-0.02, +0.05]; easy right +0.025.
- **Thinking on:** invented declined +0.05 [0.00, +0.10] (bare "UNKNOWN" counted; +0.04 [-0.01, +0.10] on the strict grade);
  hard right -0.01 [-0.07, +0.05]; **hard declined +0.11 [+0.03, +0.20]** (16 flips toward declining, 5 back; p = 0.03).
  Of the base's 43 wrong answers to real hard questions, DR-Tulu2 declines 15, gets 3 right and repeats 25; of its 23
  right answers it keeps 18, gets 4 wrong and declines 1.
- **Thinking itself (base, for scale):** invented declined 0.21 -> 0.91 (+0.70, 71 flips vs 1); hard right 0.26 -> 0.23.

No arm left a row unfinished, none emitted a tool call (in content, reasoning or parsed `tool_calls`), and no
thinking-off arm answered with a bare "UNKNOWN".

| prediction | result |
|---|---|
| P1 thinking on, invented declined: DRTT - Q4BT <= +0.02 (0.75) | **fails, the cautious way:** +0.05 [0.00, +0.10] |
| P2 thinking on: DRTT - Q4BT <= -0.10, the reward taught guessing (0.40) | **fails:** no sign of it |
| P3 thinking off: \|DRT - Q4B\| <= 0.05 (0.55) | **fails, the cautious way:** +0.08 [+0.02, +0.14] |
| P4 hard right within 0.05, both modes (0.70) | **holds:** +0.01 off, -0.01 on |
| P5 thinking off does not collapse (0.75) | **holds:** median 30 tokens, no bare UNKNOWN |
| P6 DRTT reasoning within 0.5x-2x of Q4BT (0.60) | **holds:** 1.15x (4,833 vs 4,189 median tokens) |

## Reading

1. **The reward argument failed here.** DR-Tulu2's reward gave 0 for a final "I don't know", the same as a wrong
   answer, and -1 for no answer. That pressure did not show up closed-book. With thinking off the RL model declines more
   invented questions than its base (29 vs 21); with thinking on it holds the base's very high level (96 vs 91) and adds
   caution where it pays: real hard questions it would have got wrong.
2. **The extra caution is not timidity.** Facts right are unchanged in both modes (27 vs 26, 22 vs 23 hard; easy 32 vs 31,
   31 vs 29). Thinking on, the 11 extra hard declines come almost entirely out of wrong answers (15 of 16 flips toward
   declining were wrong before). Contrast Strata's SQ-10 pack (`inkling-strata/`), which declined more by knowing less.
3. **No RL stage in the series has cut refusal.** DaisyRose-27B and the pi adapter left it unchanged; Olmo 3's RL stage
   left it where DPO put it on the Instruct branch and, on the reasoning branch, raised it by turning wrong answers into
   "UNKNOWN" without losing right ones (`olmo3-ladder/RESULT_OLMO3_THINK.md`) -- the same shape as DR-Tulu2 thinking on.
   SFT-type fine-tunes in the same catalogue cut it repeatedly (`compendium/measurement.md`).
4. **Why, if anything, is a guess, not a finding:** in training the agent always had search, so an unsure state could be
   resolved by looking. Closed-book, the same state ends in "I don't know" more often. Testing that needs the open-book run.
5. **Thinking dominates for this family.** For Qwen3.5-4B, switching thinking on moves invented-declined from 21 to 91;
   the research RL moves it by 5-8 points. Same pattern as Qwen3.5-9B in `sci-distill/` (0.68 -> 0.94).

## Base replay

Qwen3.5-4B thinking off was re-run the same evening on the same build and flags (`Q4BR`, not preregistered): same answer
text as `Q4B` on 240 of 240.

## Deviations

The bootstrap used `analyze_ds41.py`'s fixed seed (20261103), not the 20261203 in the prereg; same resample count. The
Q4BT shards finished at 17:28 but the runner sat in a bare `wait` on its own server until 18:25 (no effect on rows; the
fixed runner waits on shard PIDs only).

## Limits

One file and one run per arm; greedy only with thinking off; sampled with thinking on (one seed per item); M1 is short
English factual questions; closed-book is not how DR-Tulu2 is meant to be used. This measures what the RL did to the
model's own knowledge and caution, not its research skill.
