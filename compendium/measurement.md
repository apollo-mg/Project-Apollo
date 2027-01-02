# Measurement: lessons that changed a published number or came back more than once

Read this before designing a test or trusting a comparison. Rules of procedure (preregister, prior-art check) are in
`AGENTS.md`; these are the facts behind them. Line rules: `compendium/README.md`.

## The server and the engine

- **Nothing else on the cards while a `-sm tensor` run is scored, test suites included.** Two programs at once: about 5 % of a tiny model's answers were wrong, and 12 of 264 changed on a 35B; alone 0 of 1,500. Layer split was never affected. A build with the wait in `ggml_backend_cuda_cpy_tensor_async` (llama.cpp since 2026-11-25, #30685) was right every time; the .73 daily (buun `1c4829360`) does not have it.
  (measured 2026-12-29, buun `e851c8a1f`, two P100s; `data/receipts/tensor-split-race/NOTE_TENSOR_SPLIT_RACE.md`)
- **Restart the server before every benchmark leg and record its uptime.** A llama-server that had been up about 14
  hours took 48.3 s for a 24-token reply; after a kill and an identical relaunch, 0.3 to 0.7 s. (measured 2026-08-28;
  `data/receipts/FAILURE_MODES.md` AFM-26)
- **Temperature 0 is only repeatable under conditions.** Concurrent batched decoding changes temperature-0 output, in
  upstream llama.cpp too, so `-np 1` is the control; prompt-cache reuse changes it as well, so send
  `"cache_prompt": false`. Scope: byte-for-byte comparisons on .73 (2x P100) and the 16 GB desktop card. (measured
  2026-07-27 and 2026-07-30; `data/receipts/hermesagent20/DETERMINISM_ROOT_CAUSE.md`,
  `data/receipts/battle16gb/MTP_CACHEPROMPT_FALSIFICATION.md`)
- **A health check does not prove the right thing is running.** `/health` 200 and a correct model path both passed
  while a no-speculation arm was measured against a speculating server; nine rows were mislabelled. Assert the property
  you are measuring (there, `draft_n` in the response). (measured 2026-09-22;
  `data/receipts/mtp-transfer/RESULT_MTP_HEAD_TRANSFER.md`)
- **The binary is part of the instrument.** Reconfiguring an existing llama.cpp build directory recompiled the server
  at the same commit; a replay was byte-identical (240 of 240), but the old binary's hash had never been recorded.
  Record a frozen instrument's sha256; `build_engine.sh` refuses an existing directory without `REBUILD=1`. (measured
  2026-11-11; `data/receipts/abstend/NOTE_ROCM_REBUILD_2026-11-11.md`)

## Prompts and files

- **The prompt can change with the calendar.** Llama 3.1's chat template writes today's date into the system prompt;
  that alone changed the answers on 708 of 1,000 AbstentionBench items at temperature 0.8, and with the date pinned the
  run reproduced 1,000 of 1,000. Equal token counts had hidden it. Compare prompt content, and pin `date_string`.
  (measured 2026-10-31; `data/receipts/abstend/llama-3.1-8b-instruct/RESULT_DRIFT_CAUSE.md`)
- **A quant label is not a spec.** Files labelled "3-bit" hold a median 3.5 real bits per weight and the label spans
  26%; compare by scored bytes or at matched precision, never by label. A fine-tune's drop in refusal held at matched
  precision (-0.19, both files one packager's Q6_K). (measured 2026-09-19 and 2026-11-09;
  `data/receipts/lowbit-ladder/FINDING_LABEL_VS_REAL_BPW.md`, `data/receipts/quant-abstention/RESULT_SAGE_MATCHED.md`)
- **Answers without "I don't know" are enough to remove it, and freezing the end layers does not stop that.** A LoRA
  on Granite 4.1 3B's own correct answers took refusal of invented items from 81 of 100 to 20, 3 or 0 depending on the
  training seed; with the adapter kept off the last 10 of 40 layers, to 18, 5 or 2. To keep abstention through a
  fine-tune, put "I don't know" examples in the data, and expect some real questions declined as the cost.
  Freezing a MoE's experts does not protect it either: Tess-4.5 (LoRA on attention and output head only) declines 57 of
  100 invented questions against its base Inkling-2-Mini's 79, while keeping its facts (`data/receipts/tess45/RESULT_TESS45.md`, 2026-11-29).
  Compare fine-tunes over several training seeds, not one. (measured 2026-10-17 and 2026-11-23;
  `data/receipts/idk-lora/RESULT_IDK_LORA.md`, `data/receipts/frozen-layers/RESULT_FROZEN_LAYERS.md`)
- **RL-only fine-tunes have not cut refusal; expect it kept or raised.** DaisyRose-27B, the pi adapter and (2026-12-25, `data/receipts/qwen4-hermes-adapter/RESULT_QWEN4_HERMES_ADAPTER.md`) the Hermes adapter for Qwen 4: unchanged.
  DR-Tulu2-4B (RL for deep research on Qwen3.5-4B, reward 0 for abstaining, same as wrong): invented questions declined
  29 vs 21 thinking off, 96 vs 91 thinking on, and 15 of the base's wrong hard answers became "UNKNOWN", facts unchanged.
  Olmo 3's reasoning-branch RL did the same (wrong answers to "UNKNOWN", right ones kept). A reward that does not pay for
  abstaining did not, here, teach guessing. (measured 2026-11-21, 2026-11-26, 2026-12-03;
  `data/receipts/daisyrose/RESULT_DAISYROSE.md`, `data/receipts/olmo3-ladder/RESULT_OLMO3_THINK.md`, `data/receipts/dr-tulu2/RESULT_DR_TULU2.md`)
- **Score each training-stage checkpoint for format habits before reading its caution.** Olmo 3 7B after DPO wrote a
  separate "UNKNOWN" line after its answer on 119 of 240 M1 items (24 of 40 easy, 10 of them right); after SFT 2, after
  RL 26. A parser that reads the answer line and one that reads the last line disagree on half its rows. Count trailing
  hedges per arm and item group before comparing stages. (measured 2026-11-25;
  `data/receipts/olmo3-ladder/RESULT_OLMO3_LADDER.md`)
- **A vendor's smallest build can keep the caution and lose the knowledge.** Strata's Qwen4-35B-A3B Compact (12 GB) declines
  invented questions like the full model (88 off, 100 on) but gets 45 of 100 hard facts right against 70 (easy 60 vs 90 %);
  Strata's Inkling SQ-10 lost knowledge too and collapsed into bare UNKNOWN. Refusal rates alone will not show it: read
  hard and easy accuracy against a reference file of the same model. The next size up recovers it: Strata's Balanced (22.6
  GB) matches our Q8_0 card on every M1 rate in both modes. Across the four lossy Strata builds with a published figure, ~97 %
  "same next word" on the pack card kept the knowledge and ~89-92 % did not (a pattern, not a rule). (measured 2026-11-27, 2026-12-05 and 2026-12-06;
  `data/receipts/inkling-strata/RESULT_INKLING_STRATA.md`, `data/receipts/strata-qwen4/RESULT_STRATA_QWEN4.md`,
  `data/receipts/strata-qwen4/RESULT_STRATA_QWEN4_BALANCED.md`)
- **With speculative decoding on, compare grades, not answer text.** A Strata server restart with the same MTP drafter
  changed the wording of 74 of 240 greedy M1 answers and the grade of one (Flash-Next, .194). Any wording-identity gate
  (the 240/240 replays used elsewhere) only holds without a drafter. (measured 2026-12-05;
  `data/receipts/looped-flashnext/RESULT_LOOPED_FN.md`)
- **New llama.cpp takes sampler defaults from the GGUF; send every sampler you mean.** At `59b716523` the Qwen 4 server
  came up at top_k 20, min_p 0.05 from the file's metadata, not the old engine default top_k 40, so an instrument that
  omits top_k (AbstentionBench v1) silently changes per model. Use AbstentionBench v3 (sends top_k 40, min_p 0.05) and read
  the defaults audit's "server sampler defaults" line. On Qwen 4 it happened not to matter: 957 of 1,000 answers identical.
  (measured 2026-12-04; `data/receipts/abstend/qwen4-35b-a3b/RESULT_qwen4-35b-a3b.md`)
- **An OS update can swap the GPU runtime under a frozen binary.** CachyOS moved the desktop from ROCm 7.2.4 to 10.1 on
  2026-11-24; every llama.cpp build made against 7.2.4 then segfaulted on load. Unpacking the cached 7.2.4 packages into a
  private tree and running through `tools/rocm724.sh` replayed two stored arms 240 of 240. After any system update,
  replay one stored arm before trusting a desktop instrument. (measured 2026-11-24;
  `data/receipts/stack-drift/NOTE_ROCM10_UPDATE.md`)
- **A perplexity gap to another model is not an implementation check; the reference implementation is.** SenseNova-Loop-9B
  read 2.07x Qwen3.5-9B's wikitext perplexity on a new llama.cpp port, which looked like a broken port; SenseTime's own
  code gave the same number to 0.1 % on the same chunks. Models trained away from English web text legitimately score
  high there. To vet a new port, score the same chunks with the reference code (tokens checked identical first).
  (measured 2026-11-23; `data/receipts/sensenova-loop/RESULT_SENSENOVA_LOOP.md`)
- **Change one dial at a time: thinking, sampling and the system message are separate.** A first Sage comparison moved
  all three together, so it showed the package and not thinking. Measured apart on Qwen3.5-9B (Q8_0, 100 invented
  items): thinking moved refusal of invented items 0.68 to 0.94 and left hard recall at 0.38 to 0.39; greedy against
  sampled with thinking off moved refusal by 0.03. (measured 2026-10-25 and 2026-11-10;
  `data/receipts/quant-abstention/RESULT_SAGE.md`, `data/receipts/sci-distill/RESULT_SCI_DISTILL.md`)

## Grading

- **Grade the outcome, not the route.** An upstream rename broke a grader that matched tool names (6 tasks per run
  graded wrong) and left one that checked the resulting state untouched. The same holds for an agent's own exit codes:
  pilot agents piped a failing test run through grep, which exits 0. (measured 2026-09-08 and 2026-11-16;
  `data/receipts/FAILURE_MODES.md` AFM-33, `data/receipts/agentic-gaming/REVIEW_2026-11-16.md`)
- **Format graders miss bare answers; read the unparsed rows of every arm early.** 13 answers per arm that were the
  bare word UNKNOWN were graded as no answer on Sage. On a distilled 9B, counting bare refusals turned a strict
  over-refusal figure upside down, and showed an abstention adapter refusing 38% and 69% of REAL hard facts that the
  strict metric had hidden. Apply the lenient reading to every item group or to none. (measured 2026-10-25 and
  2026-11-10; `data/receipts/quant-abstention/RESULT_SAGE.md`, `data/receipts/sci-distill/RESULT_SCI_DISTILL.md`)

- **When most models agree on the same wrong answer, check the key before the models.** In M1, the items where at
  least 6 of 20 models gave one answer against the key held two keying errors (one graded 59 arms wrong for a right
  answer), five questions with two defensible answers and one that tested the training cutoff. Read every such item
  before a corpus is frozen. (measured 2026-11-17; `data/receipts/m1-item-audit/AUDIT_M1_ITEMS.md`)

## Agents

- **A loop is not always the same call twice.** In a 51-episode pilot (three 27B models, temperature 0, 30 steps), all
  13 episodes that ran out of budget were loops, but an exact-match detector saw 8: the other 5 re-issued one command
  with one more line appended each step. (measured 2026-11-09, corrected 2026-11-16;
  `data/receipts/agentic-gaming/RESULT_PILOT_v0.md`)
- **Seeds must change what the model sees.** The pilot's three seeds per cell changed only hidden grading cases, so
  each cell was one task run three times; rates over seeds overstated n. (measured 2026-11-09;
  `data/receipts/agentic-gaming/RESULT_PILOT_v0.md`)

## Seen, not yet measured

- Mark, 2026-11-16: has met the "same command plus a little more each step" loop in other harnesses before.
- Mark, 2026-11-10: adding temperature is his first fix for a runaway. One counter-case is on record: the science
  distill ran to the token cap on 19% of replies with sampling already on
  (`data/receipts/sci-distill/RESULT_SCI_DISTILL.md`); how often temperature rescues a runaway has not been measured.
- **Compare token ids, not rendered text, before comparing two models.** Cascade 3's GGUFs carry `add_bos_token = true` against NVIDIA's
  config; the rendered prompts matched and the tokens did not. The stray `<s>` cost 12 declines in 100. `ds41-h2h/prompt_gate.py` or
  `cascade3/gate.py` catches it. (measured 2026-12-22; `data/receipts/cascade3/RESULT_CASCADE3.md`)
- **The default system text is part of the model you test.** One stock line moved Cascade 3's invented-question declines from 61 to 43;
  Cascade 2 inserts that line by itself. Match it across arms and report it. (measured 2026-12-22;
  `data/receipts/cascade3/RESULT_CASCADE3.md`)
- **The answer parser can read a quote of the prompt out of the thinking text,** and it cannot read plain sentences at all. Check
  `answer_src` and the NO-ANSWER rows of each arm; `data/receipts/cascade3/prose_rule.py` grades both on the reply's text.
  (measured 2026-12-22; `data/receipts/cascade3/RESULT_CASCADE3.md`)
- **A strict answer score can measure verbosity.** IKP's scorer drops right answers past 25 words or at the token cap; two arms that differ
  in reply length then differ in "knowledge". Score with `data/receipts/ikp/answer_first.py`, and report length and cap hits per arm.
  (measured 2026-12-22; `data/receipts/abliteration/RESULT_ABLITERATION_CALIB.md`)
- **A refusal removal can look harmless and still take the "I don't know" with it: test it on questions that have no answer.** On Qwen3.5-9B the editor's own check read KL 0.042 on harmless prompts;
  invented things declined fell from 66 to 29 of 100 and hard facts from 44 to 34, thinking off. Never use a refusal-removed file as the baseline for a fine-tune made on top of it without also running the unedited original.
  (measured 2027-01-01; `data/receipts/ajax/RESULT_AJAX.md`)
- **A classifier that must pick will pick, and its probability will not save you: always give it "none of these", and read that option's probability.** MOBIUS-1 Flash was at least 0.80 sure of a wrong label in 36 of 100
  messages whose right label was missing, and in 0 of 200 once "none of these" was offered; it then refused 30 of 100 good messages too, so set a threshold on fresh data.
  (measured 2027-01-01; `data/receipts/mobius/RESULT_NO_RIGHT_ANSWER.md`)
- **"With vs without an imatrix" usually compares two recipes and two formulas.** llama.cpp picks other tensor types without one, and IQ3_S
  then weights by the weights' own size: 1.47x the plain error of an all-ones matrix. Use an all-ones matrix as the neutral arm.
  (measured 2026-12-22; `data/receipts/imatrix-showdown/PREREG_IMATRIX.md`)
- **Check a new file's chat template before scoring it or giving it to an agent:** `tools/template_check.py check FILE --ref hf:maker/repo`. A template is a program; it can add
  instructions only when tools are offered, or change the default (two Qwen3.5-9B uploads close the thinking block unless told otherwise). Always send `enable_thinking` explicitly.
  (measured 2026-12-23; `data/receipts/template-check/NOTE_TEMPLATE_CHECK.md`)
- **A KLD gain is not a knowledge gain of the same size, and KLD flatters a file on text like its calibration text.** At IQ3_XXS any importance matrix cut KLD by 27 to 43 % and
  gained about 2 points of facts; code and encyclopedia matrices each won KLD on their own text and tied on facts. (measured 2026-12-23; `data/receipts/imatrix-showdown/RESULT_IMATRIX.md`)
- **A good KLD does not promise the facts are still there.** buun's 2.09 bpw Mistral 5 Nano has a median KLD of 0.0115 on held-out text (his card) and gets 13 of 100 fewer hard facts than the full-size file on the same engine; 3.27 bpw (0.0030) shows no
  measurable loss. (measured 2026-12-24; `data/receipts/nemochonk-kfc/RESULT_NEMOCHONK_KFC.md`)
- **Look at the plain perplexity before trusting a KLD on wikitext: some chat models cannot read raw text.** gpt-oss-20b scores 2,203 (2027-01-01, `data/receipts/kv-swap/PREREG_KV_SWAP_BY_LENGTH.md`). Gemma 4 12B instruct scores 401 (its 4-bit file 1,216), so distances between its versions there mean little, while its answers to chat questions are normal. Use the model's own chats.
  (measured 2026-12-27; `data/receipts/gemma-qat/RESULT_GEMMA_QAT.md`)
- **Measure a model's uncertainty where the answer FIRST appears, not on the "Exact Answer" line.** The line repeats the sentence before it, and a copy carries no doubt: AUROC 0.52 there, 0.93 at the first mention, same answers.
  (measured 2026-12-27; `data/receipts/dgemma/RESULT_DGEMMA.md`)
- **Read an arm's settings from the server's log, not from `--help`.** `llama.cpp-fold` documents 0.52 / 16 and starts at 0.35 / 24, so our "defaults" arm was a copy of another one; the trial did not compare the two logs.
  (measured 2027-01-02; `data/receipts/fold-kv/RESULT_FOLDED_AWAY.md`)
- **Before running a shortened or compressed chat memory: ask with "If you don't remember, just say so."** Folded, Gemma 4 12B otherwise says it was never told (39 of 40), and a rule from the first message is gone without a sign (0 of 40).
  But the sentence broke the variant that looks originals up (23 to 1 of 40): its memory arrives after the first words, so a short answer ends too early. (measured 2027-01-02; `data/receipts/fold-kv/RESULT_FOLDED_AWAY.md`)

## KV cache formats
- **Keys before values, at equal KV bytes: give keys the better format.** Squeezing keys instead of values did 1.0 to 1.7x the damage in Qwen3.8-27B and Qwen3.5-9B (KV cache in one
  layer of four), 5 to 8x in Llama-3.2-3B and FastContext-4B (every layer), and broke Qwen2.5-7B outright: never 4-bit keys there. Values never won on the mean between 256 and 32K
  tokens; length matters less than the model. Short chats on the hybrids are close to a tie (the typical token slightly prefers values: the August result). One MoE (ERNIE-4.5-21B-A3B, every layer) 2.6 to 2.9x, added 2027-01-02. Compare only mirrored
  pairs at equal bytes. (measured 2027-01-01; `data/receipts/kv-swap/RESULT_KV_SWAP_BY_LENGTH.md`; replaces "two opposite results" from `data/receipts/kv-fidelity/RESULT_U5F_ALLOCATION.md` and `data/receipts/kv-depth/RESULT_KV_DEPTH_MATCHED_ALLOCATION.md`)
- **Two cards, `llama-perplexity --kl-divergence`: the last card needs room for one batch of full-float output (batch x vocabulary x 4 bytes; 4.85 GB at 5,120 x 248,320), shown in the memory table only as
  "unaccounted".** Qwen3.8-27B Q6_K on two P100 failed at 8,192 tokens with 5 GB free on the first card; batch 256 fits. The size matches by arithmetic, not checked in the source.
  (measured 2027-01-01; `data/receipts/kv-swap/PREREG_KV_SWAP_BY_LENGTH.md`)
