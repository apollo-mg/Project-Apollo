# Apollo — what is actually running

**Last verified: 2026-08-30.** Written because the README describes a live distributed swarm and
most of it has not run since early July. Nothing here is a plan or an intention; every line was
checked against process state and log mtimes on the date above.

## Live

| thing | evidence | what it does |
|---|---|---|
| **Wake proxy** (`modules/wake_proxy.py`, :8099) | running; `run/wake_proxy.log` current | wakes `.73` from S3 on demand, serves Qwen4-35B-A3B since 2026-12-06 (buun `1c4829360`, Unsloth UD-IQ4_XS with the n-gram table on the Optane, tensor split, VBR t4 floor, 262K, 2 slots, vision; `data/receipts/qwen4-engines/RESULT_Q4_DAILY_73.md`; Qwen3.8-27B before), suspends after 30 min idle |
| **Ledger** (`tools/ledger_*`, 3-hourly timer) | `apollo-ledger.timer` active; `.ledger_beats.jsonl` | periodic dev-diary from the session transcript, into the vector store |
| **Diagnostics** (`apollo-diagnostics.timer`) | `run/diagnostics_cron.log` current | boot/health checks -> `DRIFT_WARNING.md` |
| **MCP bridge** (`apollo_mcp.py`) | running | exposes Apollo tools to the agent session |
| **Receipts** (`data/receipts/`) | 66 directories, 88 `RESULT_*.md` since June | the actual work product |

## Dormant — code is intact, nothing runs it

| thing | last logged |
|---|---|
| SQLite Message Bus (`message_bus_api.py`) | **2026-07-06** |
| TS Coordinator / Glass Cockpit (`apollo_server.ts`) | **2026-07-02** |
| FastContext investigator sidecar | **2026-07-05** |
| nullclaw | **2026-06-23** |
| Worker daemons on remote nodes | not running |
| Daydream daemon | `data/actionable_epiphanies.jsonl` does not exist |
| Librarian ingest | `librarian_ingest.log` does not exist |

Dormant is not deleted and not deprecated. It works as far as anyone knows; there has simply been
no task that needed it.

## Why the shape changed

Apollo was built as a multi-agent orchestration layer. Two things happened. Third-party projects
covered that ground, and the work drifted to hardware empirics — characterising inference
behaviour on hardware almost nobody else has (4x P100 sm_60, RX 9070 XT, a 1660 Ti for sm_75) and
feeding it upstream. That work needs a lab bench, not a swarm: a wake proxy, a ledger, receipts
discipline, `scripts/safekill.sh`, and the fleet itself.

Output since the shift lives in `data/receipts/` and upstream: two merged PRs into
`llama-cpp-turboquant`, a GGML issue, the sm_60 FAST_FP16 root cause, the `head_count_kv`
tensor-split rule, and DS4 tensor split brought from "aborts on load" to coherent on three
topologies.

## If you are an agent starting a session

- `./apollo-ctl.sh start` will attempt to start the dormant control plane. **You almost certainly
  do not want this.** Nothing in the current workflow depends on it.
- The live DB is `data/message_bus.db`, but the bus is not running, so the queue is stale.
- Real work happens over ssh to `10.0.0.194` / `10.0.0.73` and lands in `data/receipts/`.
- `DRIFT_WARNING.md` is still a real channel — diagnostics writes to it and it is current.
