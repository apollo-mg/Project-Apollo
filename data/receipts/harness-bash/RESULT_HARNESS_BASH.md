# RESULT: for Qwen4-35B-A3B on argus's 83 assistant tasks, Hermes's full tool menu buys nothing over a bare terminal -- pass rates within +1.0 pp (90 % CI -2.8 to +4.7, inside +/-10) -- at 3x the prompt tokens and 53 % more time; the full arm chains commands 2.6x as often (cause not isolated), and in both arms the agent checks its work right after acting (90 % of writes with the terminal alone, 79 % with the full menu)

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
   operations" holds here in outcome terms. Context, not a comparison: Microsoft's Freehand page says "On all three
   lower-tier models the first-party harness still helps, leading Freehand by 5.1 to 6.7 points" (re-read verbatim 12-11; one
   benchmark, Terminal-Bench 4; first-party harnesses against Freehand's whole package, lower-tier models unnamed). That
   compares different harnesses on different tasks, so this run neither confirms nor contradicts it.
2. **The full arm chains more; why is not settled.** It chained commands in 17.9 % of terminal calls against 6.9 % (mostly
   `search; echo ---; search` sweeps) and also wrote 41 scripts through `execute_code`. The terminal tool's own description is
   identical in both arms (checked, 2,741 characters each). The batching language in the full menu belongs to other tools
   (browser/code: "Batch each sub-procedure ... into one call"; memory: "make ALL your changes to one target in ONE call"), and
   the full arm also thinks more (median 3,603 vs 2,571 reasoning characters). Any of these could drive it; the bash arm
   chained 6.9 % of the time with none of that text, so Qwen 4 batches unprompted too, just less.
3. **What its one-at-a-time steps are (post-hoc breakdown of the data-independent pairs, not preregistered).** Of the bash
   arm's 571 consecutive call pairs where the second did not need the first's output: 312 read-then-read (lookups that could
   have been one call), **141 write-then-read**, 50 read-then-write, 68 other; the full arm 194 / **116** / 42 / 39 of 391. The
   write-then-read pairs are the agent checking its own action: across the run, **90 % of the bash arm's write commands (176 of
   195) and 79 % of the full arm's (148 of 188) were immediately followed by a read**, and 92 % / 82 % of episodes with a write
   contain such a check. So on Mark's question ("didn't think far enough ahead ... or doesn't trust itself"): it names a later
   step before its first command in about half the episodes, it sweeps through lookups one at a time far more than it needs to,
   and it almost never takes its own action on trust. All three Addendum 2 predictions failed, and no fixed reading applies;
   this is description, not a test.
4. **The menu did not measurably change over-acting.** On ambiguous requests both arms acted instead of asking about half the
   time (asked on 41 and 40 of 90 ask episodes); FULL - BASH WRONG-ACTION -2.1 pp, 90 % CI -9.6 to +5.4, so any effect of the
   menu on over-acting is under about ten points.

## Limits

One model, quant, Hermes version and corpus, where every action goes through one CLI, so FULL's extra tools are rarely the right
tool. Thinking at one effort. Script-style terminal commands were refused in both arms by argus's approvals setting, which caps
batching; FULL also had `execute_code` (41 calls), a batching route the bash arm lacked. 34 templates resolve about 10 pp, not 5. Token-based dependence and keyword lookahead are
approximate (Addendum 2's limits). The two arms took turns on one server, alternating order, never side by side.
