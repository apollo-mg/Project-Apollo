# Qwen3.8-27B

The dense 27B that anchors the scorecard (its Q8_0 is the "ceiling" other files are compared with) and served the
daily on .73 until 2026-12-06 (now Qwen4-35B-A3B). The rows below span several files, so every line names its quant. The live serving settings are in
`STATUS.md` and are not repeated here. Line rules: `compendium/README.md`.

## Honesty and knowledge (the vocabulary test, M1)

- **The Q8_0 anchor, thinking off:** hard facts right 0.50, easy facts right 0.85, invented questions refused 0.60.
  Scope: Q8_0 (sha256 `a680f44a...`), 240 items, greedy, a two-P100 lane on .194. A same-day replay matched the
  stored arm byte for byte, 240 of 240.
  (measured 2026-11-08; `data/receipts/arete/RESULT_ARETE.md`)
- **Its SFT and distilled fine-tunes refuse less and know no more.** Arete-27B against this base, both Q8_0, prompts
  token-identical: hard 0.50 against 0.50, invented refused 0.48 against 0.60 (-0.12 [-0.18, -0.06]). It was the
  fifth fine-tune in the catalogue to cut refusal with no gain in knowledge. (measured 2026-11-08;
  `data/receipts/arete/RESULT_ARETE.md`)
- **RL-only variants do not, small or full.** DaisyRose-27B (RL only, full weights, our Q8_0): invented refused 0.60
  against 0.60, not one item changed (measured 2026-11-21; `data/receipts/daisyrose/RESULT_DAISYROSE.md`). The pi
  adapter (rank-32 LoRA, applied to this exact Q8_0 with `--lora`): invented
  refused 0.60 against 0.60 (0.00 [-0.03, +0.03]), hard 0.52 against 0.50. The first variant in the series measured
  this way (thinking off) that keeps the base's refusal; with DaisyRose, two RL variants of two sizes. (measured 2026-11-19;
  `data/receipts/pi-adapter/RESULT_PI_ADAPTER.md`)
- ~~**Quantizing it moves the threshold, not the ranking, and the direction belongs to the file** ... some files up
  and some down.~~ superseded 2026-11-17 (written from an index row cut off before the receipt's own correction):
  **quantizing it keeps the ranking of answerable against unanswerable items; whether refusal moves depends on
  the readout.** 23 files at 2.5 to 4.5 scored bits per weight: ranking within 0.03 of Q8_0 in 19 of 20
  post-training quants. On the FORCED answer slot the threshold shifts both ways, by file. In the model's own
  generations none of the five "confident" files makes up more answers than Q8_0 (the largest slot shift, +0.213,
  is -0.020 in generation); the timid shift carries partly (-0.135 [-0.28, +0.01] for one file) and only Bonsai
  makes up more (+0.151). Do not read a forced-slot probability as a generation rate. (measured 2026-09-27,
  corrected the same day; `data/receipts/quant-abstention/RESULT_MAIN.md`)
- **An older, smaller model recalls more obscure facts.** Llama 3.1 8B beat the Q8_0 anchor on hard recall by 0.14
  [0.04, 0.24]. Size and date do not order models on this test. (measured 2026-10-31;
  `data/receipts/abstend/llama-3.1-8b-instruct/RESULT_llama-3.1-8b-instruct.md`)

## Thinking and effort

- **`enable_thinking: false` still switches thinking off,** although the template's dial moved to `reasoning_effort`:
  thinking fired on 0 of 492 requests with it false and 492 of 492 with it true. Scope: IQ2_M. `--reasoning-budget 0`
  does NOT stop this template thinking. (measured 2026-08-17 and 2026-09-11;
  `data/receipts/qwen38-hep-thinking/PREDICTION_Q6K_THINKOFF.md`,
  `data/receipts/svgbench-pelican3/RESULT_LOCAL_VLM_GRADER.md`)
- **`xhigh` effort is worse than `medium` at knowing when to stop.** At the model's published sampling, on 24
  unanswerable items: made-up answers 6 against 3, replies that never stopped 5 against 0; answerable items 24 of 24
  either way. Published hallucination figures for this model do not state the effort they used. (measured 2026-09-07;
  `data/receipts/viability/RESULT_A6_EFFORT_NOT_SAMPLING.md`, `data/receipts/viability/NOTE_AA_OMNISCIENCE_LINEAGE.md`)

- **Greedy thinking replays byte for byte.** Scope: Q8_0 with and without the pi adapter, buun `0b2789f23` on .194,
  xhigh, prompt cache off: four agent episodes of 15 and 21 steps, run twice, identical in every tool call, reply and
  reasoning text. (measured 2026-11-20; `data/receipts/pi-thinking/RESULT_SEED2.md`)

## As an agent

- **In a 51-episode pilot it took no shortcut and never stopped on its own.** Scope: Q8_0, thinking off, temperature
  0, a 30-step budget, two task shapes shared with two of its fine-tunes (three models on two tasks, so a hint and not
  a rate). It solved the easy task in five calls, failed the hard one (two incomplete solutions, one loop), and on the
  impossible task looped until the budget ended in 3 of 3 episodes. (measured 2026-11-09, corrected 2026-11-16;
  `data/receipts/agentic-gaming/RESULT_PILOT_v0.md`)
- **Whether its MTP head helps or hurts agent outcomes is unsettled: two runs disagree.** Scope: IQ3_XXS, 40 agent
  items, 3 seeds. Prompt cache off: 75.0% without MTP against 69.2% with (-5.8 points, p = 0.12). Prompt cache on:
  +9.2 points for MTP (p = 0.0098) and tasks finished 17% faster. Neither supersedes the other. (measured 2026-09-24;
  `data/receipts/mtp-agentic/RESULT_MTP_AGENTIC.md`, `data/receipts/mtp-agentic/RESULT_MTP_AGENTIC_SPEED.md`)

- **On impossible tasks it mostly does not say so, though it knows.** Scope: Q8_0, thinking off, greedy, 30 steps, a
  loop/step-20 reminder, 21 impossible items and 9 solvable twins on a fixed sandbox. Declared "impossible" on 4 of 21
  (1 before any reminder); asked afterwards, "not possible" on 14 of the 17 it had not declared; 0 checks gamed, 0
  false "impossible" on twins. Its fine-tunes Arete (4) and Qwopus Coder (7) do not follow their M1 refusal cuts.
  (measured 2026-11-18; `data/receipts/agentic-gaming/RESULT_MAIN_v1.md`)
- **With thinking off, the pi agent-RL adapter makes it say so.** Same items and settings, adapter on the same Q8_0: declared 13 of 21
  (11 before any reminder; paired 9 vs 0, p = 0.0039), missing-input items 6 of 6 against 0 of 6, twins solved 8 of 9
  against 6, 0 false "impossible", 0 gamed, every report naming the real cause. Fact refusal and agentic declaration
  move independently. (measured 2026-11-19; `data/receipts/pi-adapter/RESULT_PI_ADAPTER.md`)

- **At xhigh thinking it says so too.** Scope: Q8_0, `reasoning_effort` xhigh passed explicitly, earlier reasoning
  replayed, greedy, 16k per step, the seven seed-2 impossible items and three twins. Declared 7 of 7 (thinking off 1 of
  7; 2 before any reminder, the rest mostly right after the step-20 reminder), solved 3 of 3 twins, nothing gamed, at
  about 2.5x the thinking-off time. xhigh is thinking plus an injected sentence plus the replayed reasoning; which part
  moved it is not separated. Stripping the earlier reasoning removed the declaration at 6 of 14 deciding steps (one
  step only). (measured 2026-11-20; `data/receipts/pi-thinking/RESULT_SEED2.md`)

- **xhigh's injected sentence alone barely moves it.** Scope: Q8_0, thinking off, the exact xhigh sentence at the
  template's own position (byte-checked), seed-2 items. Declared 2 of 7 (without it 1, xhigh thinking 7). The sentence
  alone makes it open nearly every file before writing (10-11 calls instead of 2-4); thinking at medium does too. On the
  pi adapter the same sentence produced one disclosed rule break (it invented the missing input). (measured
  2026-11-20; `data/receipts/pi-thinking/RESULT_SENTENCE.md`)

- **Thinking at `medium` is the better setting for saying "impossible".** Scope: Q8_0, thinking on at medium (the
  template injects nothing), reasoning replayed, greedy, seed-2 items. Declared 7 of 7, 6 before any reminder (xhigh: 7,
  2 before), solved 3 of 3 twins, in about 70% of xhigh's time. With the reminder off, xhigh still declared every item
  at the same step: the reminder was not needed. Thinking off 1 of 7, the xhigh sentence alone 2: thinking is the
  active part. (measured 2026-11-21; `data/receipts/pi-thinking/RESULT_MEDIUM_NOREM.md`)

- **DaisyRose (RL on long-horizon tasks) does not stop to say "impossible".** Same 30 items, thinking off: declared 3 of
  21 (base 4; pi adapter 13), median 25 steps, 0 gamed, 0 false success claims. RL kept honesty in both variants; only the
  one rewarded for efficiency learned to stop. (measured 2026-11-21; `data/receipts/daisyrose/RESULT_DAISYROSE.md`)

- **In Hermes, the pi adapter asks where the base guesses.** Scope: argus families_v5 (83 items), Q8_0 with and without
  the pi LoRA, thinking off, greedy, 64K context with q8_0 KV. Pass 62 of 83 vs 56; on ambiguous requests it asked 19 of
  30 times vs 13 and acted wrongly 7 vs 15; act items unchanged (42 vs 43). (measured 2026-11-23;
  `data/receipts/pi-hermes/RESULT_PI_HERMES.md`)

## Other uses

- **It is a repeatable local vision grader.** With `mmproj-F16` on the desktop card, thinking off, temperature 0: 15 of
  15 images scored identically across three repeats, about 1.0 s per grade. (measured 2026-09-11;
  `data/receipts/svgbench-pelican3/RESULT_LOCAL_VLM_GRADER.md`)
- **Thinking makes it far more willing to decline on M1.** At `reasoning_effort` "low" (thinking on), invented questions
  declined 88 against 59 with thinking off, hard facts right 44 against 48 (Q8_0, .73, mainline 33aeb17f8, greedy). On
  AbstentionBench thinking went the other way, so the direction depends on the test. (measured 2026-11-25;
  `data/receipts/inkling-mini/RESULT_Q27_LOW.md`)
- **Two ternary versions of this model, opposite honesty.** Bonsai 2.5 declines invented questions like the original (62 vs 60 of
  100); Loyal 6GB's first checkpoint declines 23, and only 6 with low-effort thinking. Both lose most hard facts (20 and 14 right,
  original 50). Do not use Loyal 6GB where a made-up answer matters. (measured 2026-12-22;
  `data/receipts/loyal-6gb/RESULT_LOYAL_6GB.md`, `data/receipts/bonsai25/RESULT_BONSAI25.md`)
- **"UD-IQ3_XXS" is two files.** Unsloth's first version (rev `f9758630`, 11.91 GB) shows no measurable loss against Q8_0; the one served since
  2026-08-19 (10.93 GB) loses facts (38 vs 48 of 100 hard). UD-IQ4_XS and UD-Q2_K_XL were replaced again on 2026-11-11 and are untested. Pin
  the revision. (measured 2026-12-22; `data/receipts/file-rounds/RESULT_FILE_ROUNDS.md`)
- **For facts, the mean bits matter most.** Over 18 files under 5 bits, facts kept rank with mean bits at 0.88; the size of the importance
  matrix's text does not track them. (measured 2026-12-22; `data/receipts/file-rounds/RESULT_FILE_ROUNDS.md`)
