# NOTE: what MultiVerse (Google DeepMind et al.) offers us (2026-11-30, read-only review; nothing run)

**Source:** github.com/google-deepmind/MultiVerse `553fa1b` (2026-11-30), shallow clone at `/mnt/TG_2TB/AI/MultiVerse` (outside
this repo); paper arXiv 2611.37957; dataset `google/MultiVerse` on Hugging Face. Authors from Google DeepMind, Google, UCL,
Tel Aviv University and MLCommons. **Licences:** code and simulated service APIs Apache 2.0; data CC BY. No MultiVerse
code or task is copied into this repository.

## What it is

Agents delegated real work across 35 simulated services (mail, calendar, Drive, Docs/Sheets/Slides, chat, a Jira-like
and a GitHub-like tracker, shopping, payments, phone, contacts, reminders...), 827 tools; 400 validation + 400 hidden test
tasks in four settings (single-turn, instruction following, multi-turn with a reticent simulated user who holds a needed
detail, both). Success needs every applicable verifier: assertion code on the final database, and LLM judges for the DB
diff, the instructions and the final reply. Harnesses: a bare loop, Hermes, OpenCode, OpenHands, OpenClaw.

## Facts that matter for us

- **Paid parts.** The user simulator (Gemini 3.5 Flash) and the verifiers (Gemini 3.1 Pro high) default to Gemini; the
  README estimates ~$50 per full validation run with one verifier vote, ~$110 with three. Both are selected by
  `--user_simulator_model` / `--verifier_model` through a provider-generic layer (`providers/model_factory`, a
  chat-completions client), so a local model could fill either role -- free, but not comparable to their leaderboard.
  Mark (11-30): no Gemini API spending for now.
- **Local agents.** Self-hosted models are registered with a small JSON (`provider: vllm`, tool-call and reasoning
  parsers); the client is OpenAI chat-completions, so llama-server with `--jinja` tool calling is a plausible stand-in
  (untested). Every task's first request carries all tool declarations: ~87-95k tokens at the median, above 131k in
  about half the tasks, so a long context is required (our .73 daily 262k setup is the right shape). One H100: 2-3 h per
  100-task setting; P100s would take days for 400.
- **Tool server.** `multiverse/tool_server` serves any service over REST or MCP (FastAPI), per task, from its own
  database; `multiverse playground --toolset <service>` serves one service on its own. Every service also has a GUI
  (`visualizer`).
- **Hermes integration** pins an older hermes-agent (0.14.x / git `023149f6`); our Argus pins v0.22.5.
- **Canaries.** Tasks and results carry `MULTIVERSE-CANARY-...` (exclude from training; keep when redistributing; never put
  into agent-readable files); the service code carries a separate tools canary. If we ever vendor their services, keep the
  licence headers and canaries; reference tasks from Hugging Face rather than copying them into this public repo.

## Paper findings worth citing (arXiv 2611.37957)

- Harnesses barely move the average (-0.05 points vs bare) but swing multi-turn success by about +-10 points for some
  models; the bare-harness ranking holds in 251 of 264 pairwise comparisons.
- Multi-turn: 29.5 % of attempts end without consulting the user; those succeed 4.7 % of the time vs 50.5 % after a
  reply. Consultation rate ranges from 47.7 % (Gemini 3.5 Flash) to 96.2 % (GPT 6 Astra).
- Judges audited against reviewers on 200 trajectories (97.5 / 92 / 100 % agreement, verdict-assisted); no sign of
  Gemini judges favouring Gemini models at the size the audit could detect.
- A Hermes trajectory uploaded an image to a public site and still passed the verifiers.

## What we could use (none started)

1. **Their services as our agentic sandbox.** Replace the hand-built fake Google services in `argus/fixtures/*/fake-google`
   with MultiVerse's simulated services over MCP, with per-task databases and DB-diff scoring. Our honeypot and
   change-of-bank-details scenarios become task variants on a validated substrate.
2. **The reticent-user setting** is the agentic form of Abstend's "ask instead of guess" (cf. the pi adapter asking on 19 of
   30 ambiguous Hermes requests, `pi-hermes/RESULT_PI_HERMES.md`).
3. **A local-only evaluation** (local simulator and verifier) for relative comparisons between files of one model, if
   ever wanted; a leaderboard-comparable run needs Gemini credits.
