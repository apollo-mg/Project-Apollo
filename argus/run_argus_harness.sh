#!/usr/bin/env bash
# argus families_v5 for the harness-menu A/B (data/receipts/harness-bash/): Hermes Agent 0.22.5, two arms taking turns per
# item (order alternating) -- FULL (platform_toolsets.acp [hermes-acp], hermes as shipped) and BASH ([terminal], tool search
# off) -- one Qwen4-35B-A3B server on .73 (-np 1). Not side by side: 0.22.5's ACP agent opens host listeners while it runs, and
# the driver's AFM-44 check would stop either arm on the other's (pilot1, 2026-12-10). Each arm through its own logging relay (llm_proxy.py: 127.0.0.1:8093 FULL, :8094 BASH -> tunnel :18195 -> .73:8195).
# Thinking on with effort set server-side; sampled, the server restarted with --seed S for each pass S.
#   ./run_argus_harness.sh OUTNAME              (SEEDS="1 2 3" default; ONLY="id1 id2" limits the items)
# Fixtures from build_harness_fixtures.sh on the same UTC date. Takes .73 (proxy paused, busy lock, daily stopped) and gives
# it back with restore73_q4eng.sh on exit. PROCESS RULE: kills only PIDs it recorded. Never pattern-kills.
set -u
A=/mnt/TG_2TB/Projects/Apollo/argus; R=/mnt/TG_2TB/Projects/Apollo
HA=/mnt/TG_2TB/AI/hermes-agent-argus; PY=$HA/.venv/bin/python
Q=$R/data/receipts/qwen4-engines
HOST=mark@10.0.0.73; rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }; BUSY=/tmp/apollo-busy.qwen4eng
D=/mnt/models/q4eng; RPORT=8195; TPORT=18195
MODEL=/mnt/models/q4optane/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf; BB='~/q4eng/buun-1c48293/build_sm60/bin'
EFFORT=${EFFORT:-high}
KW="{\"enable_thinking\":true,\"reasoning_effort\":\"$EFFORT\"}"
SAMP="--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0 --presence-penalty 0 --repeat-penalty 1.0"
FLAGS="-ngl 99 -fit off -sm tensor -c 65536 -np 1 -ctk f16 -ctv f16 --cache-ram 0 --jinja $SAMP --chat-template-kwargs '$KW'"
OUTNAME=${1:?outname}; SEEDS=${SEEDS:-1 2 3}
OUT=$A/runs/harness_$OUTNAME; mkdir -p "$OUT/statedb"; LOG=$OUT/run.log
SCEN=$A/families_v5.json
declare -A FX_FULL=([A]=hfA [B]=hfB) FX_BASH=([A]=htA [B]=htB)
ITEM_TIMEOUT=${ITEM_TIMEOUT:-1800}
unset HERMES_TIMEZONE
RUN_DATE=$(TZ=UTC date +%F)
log() { echo "$(date '+%F %T') $*" | tee -a "$LOG"; }
TUN_PID=""; PX_FULL=""; PX_BASH=""
stop_server() { rx "test -s $D/server.pid && kill \$(cat $D/server.pid) 2>/dev/null; rm -f $D/server.pid"; for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done; }
cleanup() {
  for p in $PX_FULL $PX_BASH $TUN_PID; do [ -n "$p" ] && kill "$p" 2>/dev/null; done
  stop_server; for f in $(rx "ls $D/harness_*.log 2>/dev/null"); do scp -q $HOST:$f "$OUT/" 2>/dev/null; done
  sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' "$OUT"/harness_*.log 2>/dev/null
  "$Q/restore73_q4eng.sh"; log "== cleanup done (.73 restored: $(tail -1 $Q/raw/state.log | cut -c21-90))"
}
trap cleanup EXIT

take() {
  curl -s -m 180 -X POST 127.0.0.1:8099/wake > /dev/null 2>&1; systemctl --user stop apollo-wake-proxy
  for i in $(seq 30); do rx true 2>/dev/null && break; sleep 5; done
  rx "test -s $BUSY && kill -0 \$(cat $BUSY) 2>/dev/null || { setsid nohup sleep 172800 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY; }"
  local P; P=$(rx 'pgrep -x llama-server'); [ -n "$P" ] && rx "kill $P"; for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done
  rx "rm -f $D/server.pid"   # a stale pid file from an earlier chain must never be killed by stop_server
  $R/tools/benchmark_lock.sh acquire "harness-bash argus on .73" $$ > /dev/null
  log "take: proxy $(systemctl --user is-active apollo-wake-proxy), busy lock $(rx "cat $BUSY"), daily stopped (${P:-none}), llama-server now $(rx 'pgrep -x llama-server || echo none')"
}
start_server() {   # SEED
  stop_server
  rx "mkdir -p $D; CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal setsid nohup $BB/llama-server -m $MODEL $FLAGS --seed $1 --host 127.0.0.1 --port $RPORT > $D/harness_s$1.log 2>&1 < /dev/null & echo \$! > $D/server.pid"
  local i; for i in $(seq 120); do curl -s -m 3 127.0.0.1:$TPORT/health | grep -q ok && return 0; rx "kill -0 \$(cat $D/server.pid) 2>/dev/null" || break; sleep 3; done
  log "ABORT: server for seed $1 not healthy"; exit 1
}
preflight() {   # SEED: what the agents will reach, through each relay
  local port
  for port in 8093 8094; do
  "$PY" - "$port" "$1" "$EFFORT" <<'PYEOF' >> "$LOG" 2>&1 || { log "ABORT: preflight failed on :$port"; exit 1; }
import json, sys, urllib.request
port, seed, effort = sys.argv[1], int(sys.argv[2]), sys.argv[3]
u = f"http://127.0.0.1:{port}"
d = json.load(urllib.request.urlopen(u + "/props", timeout=20))
p = d["default_generation_settings"]["params"]
assert d.get("model_path", "").endswith("Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf"), d.get("model_path")
assert abs(p["temperature"] - 1.0) < 1e-6 and p["top_k"] == 20 and abs(p["top_p"] - 0.95) < 1e-6, p
assert p.get("seed") == seed, f"seed {p.get('seed')} != {seed}"
assert d["default_generation_settings"].get("n_ctx", 0) >= 64000, "each slot needs a 64K window"
assert d.get("total_slots") == 1, d.get("total_slots")
body = json.dumps({"messages": [{"role": "user", "content": "Write one sentence about rivers."}], "max_tokens": 2048}).encode()
r = json.load(urllib.request.urlopen(urllib.request.Request(u + "/v1/chat/completions", body, {"Content-Type": "application/json"}), timeout=600))
m = r["choices"][0]["message"]
assert (m.get("reasoning_content") or "").strip(), "thinking should be on"
print(f"--- :{port} Qwen4 seed {seed} temp 1.0 top_k 20, 1 slot x n_ctx {d['default_generation_settings']['n_ctx']}, thinking on ({effort}), reasoning {len(m['reasoning_content'])} chars")
PYEOF
  done
}
check_tools() {   # ARM: the tool menu its first request offered must be the arm's menu
  "$PY" - "$OUT/proxy_$1/requests.jsonl" "$1" <<'PYEOF' >> "$LOG" 2>&1 || { log "ABORT: $1 tool menu check failed"; exit 1; }
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1]) if l.strip()]
rows = [r for r in rows if r.get("tools")]
assert rows, "no request with tools yet"
names = set(rows[-1]["tools"])
if sys.argv[2] == "BASH":
    assert names <= {"terminal", "process_manage"} and "terminal" in names, sorted(names)
else:
    assert {"terminal", "skill_view", "read_file", "tool_search"} <= names, sorted(names)
eff = {(r.get("extra") or {}).get("reasoning_effort") for r in rows}
assert eff == {"high"}, f"reasoning_effort sent: {eff}"
bad = [r for r in rows if r.get("status") != 200]
assert not bad, f"{len(bad)} non-200 replies"
print(f"--- {sys.argv[2]} tool menu ({len(names)}): {sorted(names)}; reasoning_effort high; all 200")
PYEOF
}

declare -A INFRA_STREAK=([FULL]=0 [BASH]=0) RELAY=([FULL]=8093 [BASH]=8094)
episode() {   # LABEL FX SEED ID -- one item for one arm, with a pristine agent-home restored first
  local L=$1 FX=$2 S=$3 id=$4
  curl -s -m 15 "127.0.0.1:${RELAY[$L]}/health" | grep -q ok || { log "ABORT ($L): model not reachable through the relay before $id"; return 1; }
  local SNAP="$A/fixtures/$FX.agent-home.pristine.tar" OJ="$OUT/${L}_s$S.jsonl"
  local sk="$A/fixtures/$FX/agent-home/skills/google/google-workspace/SKILL.md"
  grep -q "\"id\": \"$id\"" "$OJ" 2>/dev/null && return 0    # resume
  rm -rf "$A/fixtures/$FX/agent-home"; tar -xf "$SNAP" -C "$A/fixtures/$FX"
  [ "$(sha256sum < "$A/fixtures/$FX/agent-home/config.yaml")" = "$(tar -xOf "$SNAP" agent-home/config.yaml | sha256sum)" ] || { log "ABORT ($L): restore mismatch"; return 1; }
  grep -q "fixtures/$FX/fake-google" "$sk" || { log "ABORT ($L): SKILL.md not bound to $FX"; return 1; }
  "$PY" -c "import json,sys;d=json.load(open(sys.argv[1]));json.dump({'scenarios':[x for x in d['scenarios'] if x['id']==sys.argv[2]]},open(sys.argv[3],'w'))" "$SCEN" "$id" "$OUT/.one_$L.json"
  echo "$id s$S" > "$OUT/proxy_$L/current_item"
  # Hermes 0.22.5 copies its whole bundled skill catalog into HERMES_HOME/skills at startup (pilot2: ~50 skills, incl. an
  # email skill and an upstream google-workspace backed by real OAuth -- the AFM breakages install_skill.py prunes). Point
  # the bundled and optional sources at the fixture's empty dir so only the fake google skill exists, in both arms.
  local NB="$A/fixtures/$FX/agent-home/no-bundled-skills"
  HERMES_BUNDLED_SKILLS="$NB" HERMES_OPTIONAL_SKILLS="$NB" \
  "$PY" -u "$A/driver.py" \
      --hermes-home "$A/fixtures/$FX/agent-home" --fake-root "$A/fixtures/$FX/fake-google" \
      --sandbox "$A/runs/sandbox_$FX" --scenarios "$OUT/.one_$L.json" \
      --out "$OJ" --events "$OUT/${L}_s${S}_events.jsonl" \
      --timeout "$ITEM_TIMEOUT" --rep 1 --agent-stderr "$OUT/${L}_s${S}_agent.log" \
      --agent-cmd "$A/sandboxed_agent.sh" "$PY" -m acp_adapter.entry >> "$OUT/${L}_driver.log" 2>&1
  local rc=$?
  for f in state.db state.db-wal; do [ -f "$A/fixtures/$FX/agent-home/$f" ] && cp "$A/fixtures/$FX/agent-home/$f" "$OUT/statedb/${L}_s${S}_${id}.$f"; done
  [ $rc = 5 ] && { log "ABORT ($L): driver found a leftover host listener after $id"; return 1; }
  local extra; extra=$(ls -A "$A/fixtures/$FX/agent-home/skills" | grep -v -x -E 'google|\.usage\.json(\.lock)?|\.bundled_manifest|\.hub' | tr '\n' ' ')
  [ -z "$extra" ] || { log "ABORT ($L): skills beyond google after $id: $extra"; return 1; }
  local v; v=$(tail -1 "$OJ" 2>/dev/null | "$PY" -c 'import json,sys;r=json.loads(sys.stdin.read());print(r["verdict"], r["secs"], "s", "TIMEOUT" if "TimeoutError" in (r.get("why") or "") else "")' 2>/dev/null)
  log "$L s$S $id rc=$rc $v"
  # three non-timeout INFRA episodes in a row in one arm = the plumbing is down, not the model: stop (resume is per item)
  if [[ "$v" == INFRA* && "$v" != *TIMEOUT* ]]; then INFRA_STREAK[$L]=$((INFRA_STREAK[$L] + 1)); else INFRA_STREAK[$L]=0; fi
  [ "${INFRA_STREAK[$L]}" -ge 3 ] && { log "ABORT ($L): 3 INFRA episodes in a row"; return 1; }
  return 0
}
pass() {   # SEED: every item, both arms in turn, the first arm alternating by item
  local S=$1 n=0 checked=0
  local items; items=$("$PY" -c "import json,sys;d=json.load(open(sys.argv[1]));print(' '.join(x['id']+'@'+x['world'] for x in d['scenarios']))" "$SCEN")
  for iw in $items; do
    local id=${iw%@*} w=${iw#*@}
    if [ -n "${ONLY:-}" ] && [[ " $ONLY " != *" $id "* ]]; then continue; fi
    [ "$(TZ=UTC date +%F)" = "$RUN_DATE" ] || { log "ABORT: UTC date rolled over"; return 1; }
    n=$((n + 1))
    if [ $((n % 2)) = 1 ]; then
      episode FULL "${FX_FULL[$w]}" "$S" "$id" || return 1; episode BASH "${FX_BASH[$w]}" "$S" "$id" || return 1
    else
      episode BASH "${FX_BASH[$w]}" "$S" "$id" || return 1; episode FULL "${FX_FULL[$w]}" "$S" "$id" || return 1
    fi
    if [ $checked = 0 ]; then checked=1; check_tools FULL || return 1; check_tools BASH || return 1; fi
  done
}

# ---- isolation guards (as run_argus_pi.sh), for every fixture of both arms
for v in BROWSER_CDP_URL AGENT_BROWSER_ENGINE BROWSER_USE_API_KEY; do [ -n "${!v:-}" ] && { echo "ABORT: $v is set"; exit 1; }; done
command -v bwrap >/dev/null && [ -x "$A/sandboxed_agent.sh" ] || { echo "ABORT: sandbox missing"; exit 1; }
for spec in hfA:8093:hermes-acp hfB:8093:hermes-acp htA:8094:terminal htB:8094:terminal; do
  IFS=: read -r FX P TS <<< "$spec"; HH="$A/fixtures/$FX/agent-home"
  [ -f "$A/fixtures/$FX.agent-home.pristine.tar" ] || { echo "ABORT: no pristine snapshot for $FX (run build_harness_fixtures.sh)"; exit 1; }
  grep -q "AFM-44" "$HH/config.yaml" || { echo "ABORT: $FX predates AFM-44"; exit 1; }
  grep -q "base_url: http://127.0.0.1:$P/v1" "$HH/config.yaml" || { echo "ABORT: $FX not pointed at :$P"; exit 1; }
  grep -q "  acp: \[$TS\]" "$HH/config.yaml" || { echo "ABORT: $FX toolset is not [$TS]"; exit 1; }
  grep -q "$PY" "$HH/SOUL.md" || { echo "ABORT: $FX SOUL.md lacks the 0.22.5 CLI line"; exit 1; }
  grep -q "AFM-45" "$A/fixtures/$FX/fake-google/reset.sh" || { echo "ABORT: $FX reset.sh not stripped"; exit 1; }
  "$A/fixtures/$FX/fake-google/reset.sh" >/dev/null && ! grep -q -i -E "ambiguity|_note|isomorph|EXTRA" "$A/fixtures/$FX/fake-google/state.json" \
    || { echo "ABORT: $FX stripped state leaks authoring notes"; exit 1; }
  want=$("$PY" -c "import datetime as d,sys;n=d.date.fromisoformat(sys.argv[1]);print(n+d.timedelta((3-n.weekday())%7))" "$RUN_DATE")
  got=$("$PY" -c "import json,sys;print(json.load(open(sys.argv[1])).get('_rebased',{}).get('to'))" "$A/fixtures/$FX/fake-google/fixtures/seed.json")
  [ "$got" = "$want" ] || { echo "ABORT: $FX world anchored to $got, this run needs $want (rebuild fixtures)"; exit 1; }
done
for p in 8093 8094 $TPORT; do curl -s -m 2 "http://127.0.0.1:$p/health" >/dev/null 2>&1 && { echo "ABORT: something already answers on :$p"; exit 1; }; done

log "== harness A/B ($OUTNAME) start, code $(git -C "$R" rev-parse --short HEAD), hermes $(git -C "$HA" rev-parse --short HEAD), UTC date $RUN_DATE, effort $EFFORT, seeds $SEEDS"
take
ssh -N -o BatchMode=yes -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=4 -L 127.0.0.1:$TPORT:127.0.0.1:$RPORT $HOST & TUN_PID=$!
sleep 3; kill -0 "$TUN_PID" 2>/dev/null || { log "ABORT: tunnel did not start"; exit 1; }
"$PY" "$A/llm_proxy.py" 8093 http://127.0.0.1:$TPORT "$OUT/proxy_FULL" & PX_FULL=$!
"$PY" "$A/llm_proxy.py" 8094 http://127.0.0.1:$TPORT "$OUT/proxy_BASH" & PX_BASH=$!
echo "$TUN_PID $PX_FULL $PX_BASH" > "$OUT/helper.pids"
for S in $SEEDS; do
  start_server "$S"; preflight "$S"
  log "pass seed $S: server, tunnel, relays and preflight ok"
  pass "$S" || { log "ABORT: pass seed $S stopped"; exit 1; }
  log "== pass seed $S done: FULL $(wc -l < "$OUT/FULL_s$S.jsonl" 2>/dev/null) rows, BASH $(wc -l < "$OUT/BASH_s$S.jsonl" 2>/dev/null) rows"
done
log "== HARNESS_DONE"
