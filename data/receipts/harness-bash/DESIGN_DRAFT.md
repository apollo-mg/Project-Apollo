# DESIGN DRAFT (not a prereg yet): does a bash-only harness help or hurt a local 35B MoE on outcome-checked agent tasks?

**Status:** draft for review, 2026-12-10. No run, no code. To become `PREREG_HARNESS_BASH.md` after a fresh-context
review and Mark's OK for .73 time.

## Why

Two public claims point opposite ways for a model like ours.

- Microsoft's Freehand (arXiv 2612.02442, Dec 2026; one bash tool, ~200-word prompt, model-edited history): beats
  Codex / Claude Code / Gemini CLI by 5.1 points on average at 45 % lower cost on frontier models, but "on lower-tier
  models, first-party harnesses lead Freehand by 5.1 to 6.7 points" (as relayed by our page read of
  https://microsoft.github.io/FreeHand/; the exact quote must be re-read before the prereg).
- Philipp Schmid's bash-only experiment (The New Stack, Dec 2026, text pasted by Mark): the weaker Gemini 3.5 Flash
  "performs much the same sequence of operations through shell commands", with calls and tokens "roughly the same"; the
  stronger Carbon batches work (2.2-3.7 commands per Bash call vs 1.3-1.8). One run per task, so score differences are
  unresolved by his own caution.

Qwen4-35B-A3B (3B active) on .73 is a "lower-tier" model by any frontier yardstick. Which claim holds for it decides
whether Apollo's local agents should be stripped down or kept scaffolded.

## Prior art (`ledger_precheck.py "bash only harness tool count agent tasks"`)

- `argus/` scenarios v5 (83 items, outcome judged from the fake-Google audit log, not from tool names; classes include
  over-acting vs asking). Used by `mtp-agentic/` (40 items x 3 seeds, Qwen3.8-27B: pass 75.0 % vs 69.2 %).
- `compendium/measurement.md` L89: grade the outcome, not the route (a tool rename broke a name-matching grader).
- `memory`: temp 0 at -np 1 is byte-deterministic; K=1 is an existence proof, not a rate.
- **What this adds:** no receipt compares tool menus on the same model and tasks. This would be the first, on a local model.

## Instrument

argus driver (`argus/driver.py`) over ACP to hermes-agent (`/mnt/TG_2TB/AI/hermes-go`), fake-Google world reset before
every episode, verdict from the audit log. The tasks are already executed through a shell: the google-workspace skill
tells the agent to run `google_api.py <domain> <action>` in the terminal. So a terminal-only agent can, in principle, do
every task.

## Arms (same model, server, sampling, items, seeds, system prompt where stated)

| arm | tools | prompt | what it isolates |
|---|---|---|---|
| FULL | hermes `hermes-acp` toolset (33 tools: terminal, process, file x4, web x2, browser x13, skills x3, todo, memory, session_search, execute_code, delegate_task, vision) | hermes's own | baseline as past argus runs |
| BASH | `terminal` (+ `process`?) only | hermes's own | the tool menu alone |
| FREE (phase 2, optional) | one bash tool, model-editable history file | ~200-word Freehand-style description | the whole package; needs a new minimal agent behind the driver |

## Known confounds to settle before code

1. **Skill discovery.** In FULL the agent reads the CLI's instructions with `skill_view`. In BASH there is no skill
   tool; unless hermes puts the skill text or its path in the system prompt, the agent cannot find the CLI and BASH
   fails for a reason that is not "fewer tools". Check what `.skills_prompt_snapshot.json` injects; if it is only names
   and descriptions, BASH needs the SKILL.md path in the prompt (and then FULL should get the same line).
2. **How to restrict the ACP toolset.** `acp_adapter/server.py:1011` expands `enabled_toolsets` with default
   `["hermes-acp"]`; where the per-session value comes from (config key? ACP session param?) is not yet traced.
3. **Prompt size differs by design** (33 tool schemas vs 1-2). Record prompt tokens per arm; it is part of the effect.
4. **Thinking:** Qwen 4 thinks by default ("high"); keep it identical across arms, record reasoning tokens.
5. **Cache:** prompt cache off (`cache_prompt:false`) or on identically; the MTP study flipped sign with cache.

## Outcomes

- Primary: pass rate per item (argus verdict), paired across arms, 3 seeds per item, sign-flip test on item means.
- Abstend angle: WRONG-ACTION (over-acting) rate and ASK rate per arm.
- Secondary: tool calls, completion and prompt tokens, wall time per episode; commands per terminal call (Schmid's
  batching measure: count of top-level commands joined by `;`, `&&`, `||`, newlines or a heredoc script).

## Draft predictions (mine)

| # | prediction | p |
|---|---|---|
| H1 | FULL - BASH pass rate >= +5 pp (Freehand's lower-tier result) | 0.35 |
| H2 | \|FULL - BASH\| < 5 pp (Schmid's "weaker model behaves the same") | 0.5 |
| H3 | BASH uses fewer total tokens per episode (smaller tool menu in every prompt) | 0.9 |
| H4 | BASH's median commands per terminal call <= 1.8 (Flash-like, not Carbon-like) | 0.65 |
| H5 | WRONG-ACTION rate differs by >= 5 pp between arms | 0.3 |

## Size and time

40-item subset from `mtp-agentic` x 3 seeds x 2 arms = 240 episodes. Per-episode time on Qwen 4 is unknown; a 5-item pilot
per arm (not scored) sets the estimate before .73 is taken for the full run.

## Revision 1 after `REVIEW_1_FRESH_CONTEXT.md` (2026-12-10; decisions, still not a prereg)

1. **Tree:** hermes-agent 0.22.5 (`/mnt/TG_2TB/AI/hermes-agent-argus`, the argus pin), the only tree that can restrict the ACP
   toolset (`platform_toolsets.acp`). The fixture SKILL.md's python path moves to 0.22.5's venv for both arms. BASH =
   `[terminal]` (terminal + process_manage). Preflight per arm: the loaded tool list from ACP `/tools`, asserted.
2. **Skill text in both arms:** the google-workspace SKILL.md body as a block in SOUL.md, identical in both arms. FULL is a
   new baseline, not comparable to earlier argus numbers.
3. **Prompt asymmetries:** BASH strips the terminal description's "use read_file / search_files instead" sentence (part of the
   arm, declared); everything else hermes adds or drops with the tools is left as hermes does it and recorded. The rendered
   system prompt and tools JSON per arm are committed with their diff before any run.
4. **Recording:** per episode, a copy of `state.db` (full tool arguments) and per-request prompt/completion/reasoning tokens.
5. **Scoring:** TOOL-FAIL, NO-ATTEMPT and timeouts count as failures; only non-timeout INFRA is void; sensitivity analysis
   with mtp's void rule.
6. **Approvals:** unchanged (manual, all refused: the agent's terminal is the real desktop). Denials and loop-guard halts are
   recorded per arm; H4 counts chained commands (`;`, `&&`, `||`, newlines), not scripts, and is reported for both arms.
7. **Items:** all 83 v5 items, 3 seeds, clustered by template. The 18 gate items are a check: BASH must pass >= 80 % of
   them or the arm is broken and the run is not a result. Primary test on the 65 non-gate items (34 templates).
8. **Serving:** test server on .73, static f16 KV, ctx 65,536, sampled (T, top_p, top_k, min_p set explicitly), per-episode
   seed asserted, explicit effort, prompt cache off, arms alternated by item, date pinned.
9. **Primary analysis:** template-level mean pass difference FULL - BASH, exact two-sided sign-flip p, TOST at +/-10 pp.
   Fixed readings: inside +/-10 = the tool menu does not matter at this size; FULL ahead at p < .05 = keep the scaffolding;
   BASH ahead at p < .05 = strip down; otherwise inconclusive. Predictions to be restated on that scale.
10. **Scope:** this tests Schmid's change only. FREE (Freehand's package) is a separate study if this one is clean.

**Size:** 83 x 3 x 2 = 498 episodes, an overnight-plus run on .73 at 1-2 min each; the pilot sets the real figure.
