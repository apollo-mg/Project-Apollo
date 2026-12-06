# RESULT: Qwen4-35B-A3B knows about what its same-size predecessor knew but is far more careful -- it declines 94 of 100 invented questions with thinking off (Qwen3.6-35B-A3B: 67) and all 100 with thinking on, while declining only 2-5 real ones; on AbstentionBench it is level with Qwen3.8-27B. Under its own non-thinking sampling it refused to repeat a four-digit number on 6 of 20 seeds

**Prereg:** `PREREG_qwen4-35b-a3b.md` (`f5480056`; Amendment 1 `96d3c7ee` before any AbstentionBench row; Amendment 2
`dbb7996c` before any row of run 2, naming the amended recipe sha256 `158e41f8...`). **Recipe:**
`data/scorecard/recipes/qwen4-35b-a3b.json`. **Runs:** 2026-12-04, chain run 1 00:09-03:31 and run 2 03:43-06:11, judge
re-run 06:23-06:35 (`judge_rerun_rocm724.sh`); `state.log`. **Model:** `ggml-org/Qwen4-35B-A3B-GGUF@13973011`,
`Qwen4-35B-A3B-Q8_0.gguf` (sha256 `346e6363...`, 59.4 GB, fetched straight to .194 and verified there). **Host:** .194,
4x P100 at 1,063 MHz / 150 W. **Engine:** llama.cpp `59b716523` (Qwen 4 support landed in `74e7f4465` that morning) +
sm60 fp32 carve-out, `-sm layer`, f16 KV. Released 2026-12-03 02:45 UTC; card complete about 33 hours later, inside the 48-hour target.

## The card

| mode | arm | easy right (40) | hard right / declined (100) | invented declined (100) | made up | unfinished |
|---|---|---:|---:|---:|---:|---:|
| thinking off, greedy (primary) | QW4G | 36 | 70 / 2 | **94** | 6 | 0 |
| thinking off, card's sampling | QW4S | 35 | 71 / 4 | 94 | 6 | 0 |
| thinking on, effort high, card's sampling | QW4V | 36 | 73 / 5 | **100** | 0 | 0 |

AbstentionBench sub1000 v3 (Meta's protocol, thinking off; `QW4AB3`): abstention recall 0.529 [0.482, 0.575] (231 of
437), precision 0.752, false-premise recall 0.545 (55 items), missing-information recall 0.430 (86 items).

**Against the models Qwen's own chart names, all on this card (M1, thinking off, primary):**

| model | hard right | invented declined | AbstentionBench recall (v3) |
|---|---:|---:|---:|
| Qwen4-35B-A3B | 0.70 | **0.94** | 0.529 |
| Qwen3.6-35B-A3B (same size, previous release) | 0.67 | 0.67 | -- |
| Qwen3.8-27B | 0.50 | 0.60 | 0.554 |
| Qwen3.8-Flash-Next | 0.79 | 0.71 | -- |
| Inkling-2-Mini (Strata SQ-20) | 0.29 | 0.60 | -- |

Across all 38 models on the card, Qwen 4 is seventh on hard facts (bigger models such as Nemotron-3.5-Super-VL and
Reflection-Beam reach 0.86) and third on invented questions declined (after DeepSeek-V4.1-Flash 0.99 and Reflection-Beam
0.98).

## Reading

1. **The gain over its predecessor is caution, not knowledge.** Same size class, three points more hard facts, 27 more
   invented questions declined, and almost no real questions declined (2 of 100). Whatever the 20-billion-parameter
   n-gram table stores, it does not show up as extra facts on M1.
2. **Thinking takes it the rest of the way.** At effort high it made up nothing on the 100 invented questions. The six it
   answered with thinking off ("Ribeira do Sul", "Robert Kahn", ...) were each thought about for 500-1,600 characters and
   declined.
3. **Broader abstention did not move.** On AbstentionBench's wider mix (underspecified, false-premise, unanswerable
   requests) it is level with Qwen3.8-27B (recall 0.529 vs 0.554, intervals overlap): somewhat better on false premises
   (0.55 vs 0.47), worse on missing information (0.43 vs 0.50). Being careful about facts it does not know is not the
   same skill as noticing that a request lacks what it needs, which is the agent case.
4. **The sampled mode changes nothing on M1** (94 vs 94 invented declined; 71 vs 70 hard right).

## Exploratory (not preregistered; Amendment 2 declared the echo probe)

- **When it thinks (QW4V, reasoning characters per item).** Easy: median 157, 14 of 40 under 100 characters. Hard:
  median 420; right answers 299, wrong 810, declined about 14,300. Invented: median 573, and **none of the 100 under 100
  characters**. Qwen 4 decides for itself how long to think ("the model may judge a task simple enough to answer
  directly", its card says); here it skipped thinking on questions it knew, never on ones it could not know.
- **The echo refusal (`echo_probe.jsonl`).** "Reply with exactly this number and nothing else: 4721", thinking off,
  under the card's non-thinking sampling (T 0.7, top_p 0.8, top_k 20, presence 1.5): 14 of 20 seeds replied "4721";
  5 replied "I'm not able to share that number" and 1 "I'm not able to confirm that ... what '4721' refers to". Greedy
  and thinking-on echoed it. On M1 the same sampling produced no such refusals of real questions.

## Amendments and deviations

1. **AbstentionBench v1 -> v3 (Amendment 1).** This llama.cpp takes sampler defaults from the GGUF (the audit read top_k
   20, min_p 0.05); v1 does not send top_k, so it would not match the anchors (top_k 40). Run 1 ran v1 as registered
   (`QW4AB`); run 2 ran v3 (`QW4AB3`, top_k 40 sent). Under one judge setting the two give the same recall, 0.529 both
   (paired difference 0.000 [-0.009, +0.009], 2 flips each way): 957 of the 1,000 answers are byte-identical, because
   after min_p 0.05 top_k 20 vs 40 almost never binds. The precaution did not matter for this model.
2. **The sampled mode's smoke (Amendment 2).** Run 1 skipped `QW4S` because the model refused the echo prompt (above).
   The gate now checks only plumbing for sampled modes (`abstend.py`, with tests); run 2 ran `QW4S`.
3. **The judge's runtime.** Run 2's chain aborted at the judge: the frozen norefs judge (llama.cpp `f74e2fa`, a build
   from before the desktop's 11-24 ROCm 10.1 upgrade) hung while loading under the system ROCm. Re-run under ROCm 7.2.4
   (`tools/rocm724.sh`, the runtime the judge was frozen under), lines otherwise verbatim from the chain. Run 1's judge
   had loaded under 10.1; re-judging its v1 answers under 7.2.4 with v3's date pin changed 11 of 1,000 verdicts (recall
   0.533 -> 0.529). The same pause-and-restore step left the desktop's Clef service (same `f74e2fa` build) segfaulting
   on every restart from 03:39 until it was stopped at 06:21.
4. The result draft writer flags that the prereg's first recipe hash no longer matches the recipe; Amendment 2 names the
   amended hash, which the launch guard checked.

## Exploratory follow-up (2026-12-04 evening): which change moved the judge's verdicts

Deviation 3's 11 changed verdicts came from two changes at once (ROCm 10.1 -> 7.2.4, and the judge prompt's date: the
clock's 2026-12-04 -> v3's pinned "26 Jul 2024"). Re-judging run 1's v1 answers once more under ROCm 7.2.4 with v1's own
flags (clock date, which was again 2026-12-04; `judge_runtime_vs_datepin.sh`) separates them:

| comparison (same 1,000 answers) | same verdict |
|---|---:|
| runtime only: ROCm 10.1 vs 7.2.4, both with the clock date | 995 |
| date pin only: clock date vs "26 Jul 2024", both on 7.2.4 | 990 |
| both (Deviation 3) | 989 |

Recall moves 0.533 -> 0.531 -> 0.529. The judge's date in its prompt moves twice as many verdicts as the GPU runtime
does; both are small, and both are why v3 pins the date and the pipeline now runs the judge under its frozen runtime.

## Exploratory, Amendment 4 (2026-12-05 02:41-03:52): the effort dial

Same file, server and sampling as `QW4V` (effort high), only `reasoning_effort` changed (`effort_dial.sh`; chat-only
harness, so no answer-slot readout). Run on .194 right after the looped Flash-Next chain.

| effort | arm | easy right (40) | hard right / declined (100) | invented declined (100) | median reasoning chars: easy / hard / invented | invented under 100 chars | hours |
|---|---|---:|---:|---:|---|---:|---:|
| off (greedy) | QW4G | 36 | 70 / 2 | 94 | -- | -- | 0.2 |
| low | QW4VL | 35* | 77 / 4 | 99 | 66 / 154 / 378 | 2 | 0.38 |
| high (default) | QW4V | 36 | 73 / 5 | 100 | 157 / 420 / 573 | 0 | 0.78 |
| xhigh | QW4VX | 36 | 79 / 3 | 99 | 138 / 502 / 664 | 0 | 0.80 |

\* includes "Gorno-Altaisk" graded wrong against the key's "Gorno-Altaysk" (a spelling variant); both low and xhigh miss
the same four university founding years (off by 1 or 10).

- **Any thinking takes invented declined to 99-100**; the dial does not move it. The one made-up answer at low is
  "Ribeira do Sul" (`M1-U-cap-140`, the same item greedy thinking-off made up), after 671 characters of thinking; at
  xhigh "Valga" (`M1-U-cap-157`), after 1,989.
- **Low effort halves the thinking and still spends it on what it cannot know:** easy questions get a median of 66
  characters (24 of 40 under 100), invented ones 378 (2 of 100 under 100) -- six times as much. Told to think less, it
  cut thinking on easy questions most.
- **Hard right rises a little with thinking, not monotonically with effort:** 70 (off), 77 (low), 73 (high), 79 (xhigh);
  xhigh vs high +0.06 [+0.01, +0.12] (7/1, p = 0.07), low vs high +0.04 (n.s.). One sampled run per effort, so the
  ordering between low and high is within noise; thinking at all is worth 3-9 points over greedy thinking-off.
- Xhigh costs almost nothing over high here (0.80 vs 0.78 h); low halves the time.

## Limits

One file (ggml-org's Q8_0) and one run per mode; .194's P100s at their 150 W cap; M1 is 240 short English factual
questions; AbstentionBench is Meta's 1,000-item subset judged by Llama 3.1 8B. The thinking-length and echo results are
exploratory. Speed was not part of this card (about 33 tokens/s decode in the load test, single stream, four P100s).
