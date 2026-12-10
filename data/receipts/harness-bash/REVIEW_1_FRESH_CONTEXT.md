# Fresh-context review 1 of DESIGN_DRAFT.md (2026-12-10)

A general-purpose reviewer saw only the draft and the cited code and data (read-only, ~9 min, 79 tool calls). Its findings,
condensed; file:line references are to `/mnt/TG_2TB/AI/hermes-go` unless marked 0.22.5 (`/mnt/TG_2TB/AI/hermes-agent-argus`).

1. **BLOCKER: BASH cannot find the CLI.** The skills index enters the system prompt only when a skills tool is loaded
   (`agent/system_prompt.py:488-516`; 0.22.5 `:304`), and even then it is names and descriptions only (`prompt_builder.py:2087-2120`);
   `skill_view` is the only route to the `google_api.py` command line. In mtp-agentic, 227 of 240 rows called
   `skill_view(google-workspace)`; all 13 that did not failed (10 NO-ATTEMPT, 3 WRONG-INACTION). Fix: one identical block with
   the SKILL.md invocation and action tables in both arms, via SOUL.md (AGENTS.md/CLAUDE.md flip a coding posture,
   `coding_context.py:76-83`); FULL is then a new baseline.
2. **BLOCKER: hermes-go cannot restrict the ACP toolset.** `acp_adapter/session.py:636-641` hardcodes `["hermes-acp"]`;
   `new_session` takes only cwd and mcp_servers. 0.22.5 reads `platform_toolsets.acp` (`session.py:518-524`), and
   `HERMES_VERSIONS.md` names 0.22.5 the argus pin since 10-28, yet the fixture SKILL.md still calls hermes-go's python. Fix:
   pick the tree; on 0.22.5, BASH = `["terminal"]` (terminal + process_manage, `toolsets.py:102`); preflight-assert the loaded tool
   list per arm (ACP `/tools`). The draft's FULL count is 30, not 33, before availability gating.
3. **FIX: removing tools removes prompt text too** (skills index and its mandatory block, MEMORY_GUIDANCE, SESSION_SEARCH and
   SKILLS guidance, skill-review nudges), while BASH keeps text naming tools it lacks: HERMES_AGENT_HELP_GUIDANCE names
   `skill_view` (`system_prompt.py:389`), and the terminal tool's description says not to use cat/grep/ls but read_file/search_files
   (`terminal_tool.py:1080`; 0.22.5 `:177`). Fix: strip or declare; commit rendered system prompt and tools JSON per arm.
4. **BLOCKER for H4 and token measures: not recorded.** Terminal titles are cut to 77 chars (`acp_adapter/tools.py:97-101`; 0 of
   712 mtp titles reached `google_api.py`), `raw_input` is None, and the runner deletes agent-home (with `state.db`) per item.
   Fix: copy state.db or a full-argument log per item; tokens per request from the server.
5. **FIX: void rules depend on the route.** The `attempted` check (`argus/driver.py:262`) never fires on truncated terminal
   titles, so TOOL-FAIL is effectively unreachable; malformed CLI calls exit in argparse before `record_call` and score
   NO-ATTEMPT, which the noise-floor rule voids. Fix: count TOOL-FAIL, NO-ATTEMPT and timeouts as failures; void only non-timeout
   INFRA; sensitivity analysis.
6. **FIX: approvals and the loop guard differ by arm.** `approvals.mode: manual` with the driver rejecting every request
   (`argus/driver.py:162-170`) refuses `python -c`, python/bash heredocs (`approval.py:1029, 1107-1108, 1792-1800`) but not `;`/`&&`
   chains, so script-style batching is refused while FULL may batch via `execute_code`. The loop hard-stop counts consecutive
   failures per tool name and any nonzero exit is a failure (`tool_guardrails.py:250-257, 350-413`); in BASH all exploration
   lands on one tool. Fix: record denials and guard halts per arm.
7. **NOTE:** the verdict is outcome-only apart from 5; all 83 expectations are google_api actions or no action. FULL rows used
   session_search (44, caused the f2-lookup NO-ATTEMPTs), search_files (15), read_file (10; 9 read `fake-google/state.json`).
8. **FIX: use all 83 v5 items** clustered by template (43 clusters); the 18 rung-1 gates as a preregistered check that BASH can
   reach the CLI; primary test on the 65 non-gate items (34 templates). mtp's 40 were v4 = v5 world A, gates included.
9. **FIX: serving.** Sampled with a per-run seed asserted via /props (temp 0 at -np 1 makes seeds identical); explicit
   sampling (GGUF defaults leak); static KV, not .73's VBR; explicit Qwen 4 effort; ctx >= 64K; alternate arms; date guard.
10. **FIX: predictions.** At ~40 clusters the MDE is 11-13 pp, so 5 pp lines read noise. Primary: template-level mean
    difference, exact two-sided sign-flip, TOST at +/-10 pp, with readings fixed in advance. Split H3 into prompt tokens (fixed)
    and completion/reasoning (behaviour); define H4's counting and use the mean, for both arms; give H5 a direction and test.
11. **NOTE:** BASH tests Schmid's change (same harness, fewer tools), not Freehand's; only a FREE arm would, and that quote is
    still unverified.
