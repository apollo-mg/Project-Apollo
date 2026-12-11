# RESULT: for Qwen4-35B-A3B on argus's 83 assistant tasks, Hermes's full tool menu buys nothing over a bare terminal -- pass rates within +1.0 pp (90 % CI -2.8 to +4.7, inside +/-10 and excluding Freehand's 5-7 point lower-tier advantage) -- while costing 3x the prompt tokens and 53 % more time; and the model batches commands 2.6x as often when the full menu's tool descriptions tell it to batch

**Prereg:** `PREREG_HARNESS_BASH.md` (`017e6b23`; Addendum 1 `8e512447`, Addendum 2 `1f9e9050`, all before the run).
**Run:** 2026-12-10 19:12 to 2026-12-11 06:26 EST, inside UTC 2026-12-11; .73 (2x P100), buun `1c4829360`, UD-IQ4_XS, Hermes
Agent 0.22.5 (`bf0203a7`), `argus/run_argus_harness.sh main`; 498 episodes (83 items x seeds 1-3 x 2 arms), 0 voids, 0
timeouts, 0 non-200 replies, 0 loop-guard halts; tool menus and `reasoning_effort: high` asserted every pass. Raw:
`raw/{FULL,BASH}_s{1,2,3}.jsonl` (verdicts), `raw/requests_{FULL,BASH}.jsonl` (every model request), `raw/episodes_*.jsonl`
(every turn's reasoning, tool calls and outputs, scrubbed, from the local state.db copies), `raw/analysis_main.txt`.

## Results

| | FULL (hermes-acp, 19 tools + tool search) | BASH (terminal only) |
|---|---|---|
| gate items (validity) | 53/54 | **54/54** |
| act items | 92/93 | 92/93 |
| ask items (asked instead of guessing) | 41/90 | 40/90 |
| answer-only items | 12/12 | 11/12 |
| all non-gate | 145/195 | 143/195 |
| median prompt tokens processed per episode | 14,491 | **4,789** |
| median completion tokens per episode | 1,649 | 1,306 (paired median FULL - BASH +202; BASH lower in 170 of 249 pairs) |
| median time per episode | 78.1 s | **51.0 s** |
| terminal calls, mean commands per call | 1,018, 1.46 | 1,202, 1.14 |
| share of terminal calls with 2+ commands | **17.9 %** | 6.9 % |
| other tools called | skill_view 190, execute_code 41, search_files 13, read_file 9, tool_call 4, browser_exec 3, tool_search 1, tool_describe 1 | process_manage 1 |
| permission requests (all refused) | 30 | 26 |

**Primary (34 templates):** FULL - BASH **+1.0 pp**, 95 % CI [-3.5, +5.5], 90 % CI [-2.8, +4.7], sign-flip p = 0.84 (9 templates
differ). Act templates +0.0 pp; ask templates +1.0 pp [90 %: -6.7, +8.8]. **Reading (fixed in advance): the tool menu does not
matter for this model at this resolution.**

**Over-acting (ask templates, WRONG-ACTION):** FULL - BASH -2.1 pp, 90 % CI [-9.6, +5.4], p = 0.81.

## Predictions

| # | prediction | p | result |
|---|---|---|---|
| P1 | primary reading "does not matter" | 0.45 | **holds** |
| P2 | BASH passes the gate check | 0.9 | **holds** (54/54) |
| P3 | BASH fewer prompt tokens, and paired median completion difference within +/-200 | 0.6 | **fails, narrowly**: prompt 4,789 vs 14,491, but +202 |
| P4 | mean commands per terminal call <= 1.3 in both arms | 0.75 | **fails**: BASH 1.14, FULL 1.46 |
| P5 | ask-template WRONG-ACTION difference within +/-10 pp | 0.55 | **holds** (-2.1, 90 % CI -9.6 to +5.4) |
| P6 | BASH median episode time lower | 0.8 | **holds** (51.0 vs 78.1 s) |
| X1 | BASH lookahead in >= 60 % of episodes | 0.65 | **fails**: 132/248 (53.2 %); FULL 137/234 (58.5 %) |
| X2 | BASH data-independent pairs >= 25 % while < 5 % of calls chain | 0.55 | **fails**: 59.9 % independent, but 6.9 % chain |
| X3 | read-then-act >= 30 % of BASH's data-independent pairs | 0.4 | **fails**: 50 of 571 (8.8 %) |

Addendum 2's fixed readings cover lookahead >= 60 % and < 30 %; 53 % falls between them, so no reading applies.

## What this means

1. **On these tasks, a 3B-active local model does not need the scaffolding.** Seventeen extra tools and ~41,000 more
   characters of prompt and tool definitions changed no outcome measurably, in either direction, and cost 3x the prompt
   tokens and 27 more seconds per episode. Schmid's observation that the weaker model "performs much the same sequence of
   operations" holds here in outcome terms. Freehand's report that full harnesses lead on lower-tier models by 5.1-6.7 points
   is not seen: the 90 % CI's upper end is +4.7. Different harness, different tasks: this says the menu does not matter for
   this model on single-CLI assistant work, not that Freehand is wrong.
2. **Batching is cued, not missing.** The full arm chained commands in 17.9 % of terminal calls against 6.9 %, mostly
   `search; echo ---; search` sweeps, and wrote 41 scripts through `execute_code`. Its tool definitions preach batching
   (`rendered/FULL_tools.json`, e.g. "Batch each sub-procedure ... into one call", "make ALL your changes to one target in ONE
   call"); the bash arm never sees that text. Qwen 4 can batch; it does it when the harness tells it to. Plausible mechanism,
   not isolated: the arms differ in more than that text.
3. **Most of its one-at-a-time steps did not need the previous result.** 60 % of consecutive bash-arm calls were
   data-independent, and only 9 % of those were read-then-act (looking before acting). The rest is exploration done a
   command at a time: listing contacts, re-searching, reading the CLI's own source (28 bash and 31 full episodes read
   `google_api.py` or the world file). It names a later step before its first command in about half the episodes. So the
   answer to Mark's question is neither "it can't plan" nor "it doesn't trust itself": it explores step by step by default,
   plans ahead about half the time, and batches when cued.
4. **Over-acting is the model's, not the harness's.** Asked to act on something ambiguous, both arms acted instead of asking
   about half the time (asked on 41 and 40 of 90 ask episodes), and the menu moved that by -2.1 pp. A smaller harness does
   not make Qwen 4 more reckless, and a bigger one does not make it more careful.

## Limits

One model, quant, Hermes version and corpus, where every action goes through one CLI, so FULL's extra tools are rarely the right
tool. Thinking at one effort. Script-style terminal commands were refused in both arms by argus's approvals setting, which caps
batching; FULL also had `execute_code` (41 calls), a batching route the bash arm lacked. 34 templates resolve about 10 pp, not 5. Token-based dependence and keyword lookahead are
approximate (Addendum 2's limits). The two arms took turns on one server, alternating order, never side by side.
