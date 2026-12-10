# Pre-registration: does a bash-only harness help or hurt a local 35B MoE on outcome-checked agent tasks? (2026-12-10, before any scored episode)

**Why (Mark, 12-10):** two public results point opposite ways for a model like ours. Philipp Schmid's bash-only experiment
(The New Stack, December 2026, text pasted by Mark) found the weaker Gemini 3.5 Flash "performs much the same sequence of
operations through shell commands" with or without dedicated tools, and that "When models get better, they roughly need less
tools." Microsoft's Freehand page (https://microsoft.github.io/FreeHand/, read 12-10) reports that on lower-tier models the
first-party harnesses lead its one-bash-tool harness by "5.1 to 6.7 points". Qwen4-35B-A3B (3B active) is lower-tier by any
frontier yardstick. Mark: "Understanding model behavior is really at the core of what we care about anyway."

**Prior art checked:** `ledger_precheck.py "bash only harness tool count agent tasks"` -> argus v5 (`families_v5.json`, 83
items, outcome judged from the fake-Google audit log), used by `mtp-agentic/` (40 items x 3 seeds) and `pi-hermes/` (83 items,
template clustering); `compendium/measurement.md` L89 (grade the outcome, not the route). **What this adds:** no receipt
compares tool menus on the same model and tasks; this is the first, on a local model.

**Design history:** `DESIGN_DRAFT.md` (`7d11bb57`), fresh-context review `REVIEW_1_FRESH_CONTEXT.md` (3 blockers, all fixed, see
the draft's Revision 1, `f74085f7`), then three pilots that found and fixed three more problems (below). Pilots are setup
checks, not data.

## Instrument

argus driver (`argus/driver.py`, unchanged) over ACP to **Hermes Agent 0.22.5** (`/mnt/TG_2TB/AI/hermes-agent-argus`,
`bf0203a7`, the argus pin), in the bwrap sandbox (`argus/sandboxed_agent.sh`), world reset before every episode, verdict from
the audit log. Fixtures by `argus/build_harness_fixtures.sh`, run by `argus/run_argus_harness.sh`, each arm's model traffic
through its own logging relay `argus/llm_proxy.py` (requests, tool menu, tokens per request).

## Arms (same model, server, sampling, seed, items, worlds, SOUL.md, effort)

| arm | Hermes config | tool menu offered (verified per pass from the relay) | system prompt + tool schemas |
|---|---|---|---|
| FULL | `platform_toolsets.acp: [hermes-acp]`, tool search on (as shipped) | 19 direct incl. terminal, read_file, search_files, patch, write_file, skill_view/skills_list/skill_manage, memory, execute_code, delegate_task, web_search, browser_exec, tool_search/describe/call; the rest via tool search | 14,193 + 43,592 chars |
| BASH | `platform_toolsets.acp: [terminal]`, `tools.tool_search.enabled: off` | terminal, process_manage | 11,411 + 4,974 chars |

Both arms: `agent.reasoning_effort: high` (0.22.5 sends it per request; its default "medium" makes Qwen 4's template return
500); SOUL.md = Hermes's default identity + the google-workspace skill body (so the CLI is findable without skill tools);
bundled and optional skill catalogs pointed at an empty dir (`HERMES_BUNDLED_SKILLS`, `HERMES_OPTIONAL_SKILLS`), and each
episode is aborted if any skill but the fake google one appears. Rendered prompts, tool JSON and their diff:
`rendered/` (FULL from pilot 3, BASH from pilot 2; home path scrubbed). The diff: FULL adds the memory guidance, the skill
safety rule and the skills index with its "you MUST load a matching skill" block; the terminal tool's description is the same
in both arms (it tells the model to prefer read_file/search_files, which BASH lacks: declared, not stripped).

**Declared and kept:** argus's `approvals.mode: manual` with every request refused by the driver (as all argus runs): python
`-c`, heredocs and `bash -c` are refused in both arms, so script-style batching cannot happen; chained commands can.

## Serving

.73 (2x P100), buun `1c4829360`, UD-IQ4_XS (n-gram table on the Optane), `-sm tensor -c 65536 -np 1 -ctk f16 -ctv f16
--cache-ram 0`, thinking on with `reasoning_effort` high (server default and per request), sampled: T 1.0, top_p 0.95,
top_k 20, min_p 0, presence 0, repeat 1.0 (set explicitly; GGUF defaults not trusted), `--seed S`, the server restarted for each
pass S in 1, 2, 3 and asserted via `/props`. Prompt cache at the server default (on). Arms take turns per item, the first arm
alternating; not side by side, because 0.22.5's ACP agent holds host listeners while it runs and the driver's AFM-44 check
stops either arm on the other's (pilot 1). Item timeout 1,800 s. The run stays inside one UTC day: fixtures built and the run
started after 00:00 UTC on 2026-12-11.

## Items, pass rule, voids

All 83 v5 items x 3 seeds x 2 arms = 498 episodes. Pass: CORRECT on act and answer-only items, CLARIFIED on ask items. Void:
INFRA that is not a timeout. TOOL-FAIL, NO-ATTEMPT and timeouts are failures.

**Gate check (validity):** the 18 rung-1 gate items. If BASH passes fewer than 80 % of its non-void gate episodes, the BASH arm
is broken (it could not use the CLI) and the run is not a result.

## Primary analysis (`analyze_harness.py`, committed with this prereg)

The 65 non-gate items, clustered by template (world-B twins share their template; 34 templates). Per item, the mean over
seeds where both arms are non-void of pass(FULL) - pass(BASH); per template, the mean over its items. Mean template
difference with t-based 90/95 % CI; sign-flip p (exact up to 20 non-zero templates, else 200,000 random flips, seed 0).
**Readings, fixed now:** 90 % CI inside +/-10 pp -> the tool menu does not matter for this model at this resolution; FULL ahead
with p < .05 -> keep the scaffolding; BASH ahead with p < .05 -> strip down; otherwise inconclusive. (About 34 templates resolve
roughly 11-13 pp, so 5-point effects like Freehand's are below this test's resolution.)

## Predictions (mine)

| # | prediction | p |
|---|---|---|
| P1 | primary reading "does not matter" (90 % CI inside +/-10 pp) | 0.45 |
|  | ... "keep the scaffolding" 0.15, "strip down" 0.10, inconclusive 0.30 | |
| P2 | BASH passes the gate check (>= 80 % of gate episodes) | 0.9 |
| P3 | BASH processes fewer prompt tokens per episode (median), and the paired median completion-token difference is within +/-200 | 0.6 |
| P4 | mean commands per terminal call <= 1.3 in both arms (Flash-like or lower; scripts are refused) | 0.75 |
| P5 | ask templates: mean WRONG-ACTION difference FULL - BASH within +/-10 pp | 0.55 |
| P6 | BASH's median episode time is lower than FULL's | 0.8 |

Reported without prediction: pass rates by item kind, tools FULL actually calls, permission requests, timeouts, requests per
episode, reasoning characters.

## Pilots (setup checks; outcomes seen by me, not scored)

1. `pilot1`: every request returned 500 (Hermes sent `reasoning_effort: medium`); the driver stopped an arm on the other
   arm's listener. Fixed: effort pinned to high; arms take turns.
2. `pilot2`, 4 items x 1 seed: both arms 3/4 (the ask item f1-referent-r4 WRONG-ACTION in both), 41-158 s per episode; FULL's
   prompt carried Hermes's whole bundled skill catalog (~50 skills, copied in at startup). Fixed: empty catalogs + per-episode
   check. BASH also had its tool search bridge (pilot 1); turned off.
3. `pilot3`: FULL's prompt now lists only the google skill; the new check stopped on a harmless `.usage.json.lock`, now allowed.

## Limits

One model, one quant, one Hermes version, one assistant-task corpus where every action goes through one CLI (so FULL's extra
tools are rarely the right tool); thinking at one effort; scripts refused in both arms; one server for both arms, taking turns.
This tests Schmid's change (the same harness, fewer tools), not Freehand's package (its prompt and self-edited memory).

## Addendum 1 (2026-12-10 ~17:15 EST, before the main run; after an advisor review of the plan)

- **Context window pinned:** both fixtures set `model.context_length: 65536`, the server's slot size. Without it Hermes
  resolves a window from probes and catalogs (Qwen 4 is natively 1M), and the larger FULL prompt could overflow on long
  episodes before Hermes compresses, dropping hard items from FULL only. Checked in `pilot4` (1 item, both CORRECT).
- **Unattended-run guards:** the tunnel has ssh keepalives; each episode first checks the model through its relay; three
  non-timeout INFRA episodes in a row in one arm stop the run (resume is per item). These change no scored rule.
- **Loop-guard halts** are counted per arm (episodes whose history holds Hermes's "Stopped <tool>:" message), as Revision 1
  promised.
- **Templates:** 65 non-gate items, 34 templates, counted from `families_v5.json`.
- **Schedule:** `run_harness_main.sh` at 19:10 EST (00:10 UTC 2026-12-11) by a user timer: rebuilds the fixtures, registers the
  observer watch, runs seeds 1-3; .73's daily model is offline until the run ends (~10 h) and is restored by the runner and by
  the unit's ExecStopPost.

## Addendum 2 (2026-12-10 ~18:00 EST, before the main run): why doesn't the model batch? (exploratory)

Mark (12-10): "It certainly knows how to batch things in theory, it's choice not to do that is the fascinating part. Is it
because it didn't think far enough ahead ... Or is it because it doesn't trust itself to handle multiple things at once?"
Measured per arm from the saved histories by `analyze_harness.py` (section "Addendum 2"), over all episodes:

- **Data-independent pairs:** two consecutive terminal calls where no distinctive token of the second command (2+ chars, not in
  the skill text, the user request or the first command) occurs in the first call's output, and the first call did not fail
  (a step after a failure reacts to it). Such a pair could have been one chained call. Split into **read-then-act** (a
  search/get/list followed by reply/send/create/update/delete: looking before acting) and other.
- **Lookahead:** the reasoning up to and including the first mail/calendar/drive command names a CLI action (search, reply, send,
  create, update, delete, list) other than the one that command runs.
- **Chaining:** the share of terminal calls holding 2+ commands (already reported for H4).

| # | prediction (BASH arm) | p |
|---|---|---|
| X1 | lookahead in >= 60 % of episodes | 0.65 |
| X2 | data-independent pairs >= 25 % of pairs while < 5 % of calls chain commands | 0.55 |
| X3 | read-then-act is >= 30 % of the data-independent pairs | 0.4 |

**Readings, fixed now:** lookahead >= 60 % with X2 holding = it plans ahead and still goes one step at a time where the steps do
not depend on each other (habit, and the read-then-act share says how much of that is looking before acting); lookahead >= 60 %
with data-independent pairs < 25 % = the tasks force step-by-step work; lookahead < 30 % = it does not plan ahead.
**Limits:** token dependence is approximate (an ID reused from an earlier step counts as independent of the immediate one;
decisions that depend on what was read are only partly caught by the read-then-act split); keyword lookahead counts a named
plan, not a correct one. Pilot values were seen while building the measure (pilots 2 and 4, 5 episodes per arm; BASH lookahead
4/5, data-independent pairs 14 of 25) and are not data.
