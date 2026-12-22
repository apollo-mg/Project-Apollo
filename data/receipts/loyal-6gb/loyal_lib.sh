# Shared helpers for PREREG_LOYAL_6GB.md and PREREG_QWEN4_UNCENSORED.md runs on .194. Source it; it starts nothing.
R=/mnt/TG_2TB/Projects/Apollo; PY=$R/venv_cachyos/bin/python3; Q=$R/data/receipts/quant-abstention; S=mark@10.0.0.194; IP=10.0.0.194
log(){ echo "$(date '+%F %T') $*" | tee -a "$LOG"; }
intent(){ $PY $R/tools/intent.py post "$@" >> "$LOG" 2>&1 || log "intent post failed"; }
# start_srv NAME BIN GPUS PORT MODEL FLAGS...   (BIN and MODEL relative to the remote home, or absolute)
start_srv(){ local n=$1 b=$2 g=$3 p=$4 m=$5; shift 5
  ssh $S "cd ~; CUDA_VISIBLE_DEVICES=$g GGML_CUDA_ALLREDUCE=internal nohup $b -m $m $* --host 0.0.0.0 --port $p > uncloyal/srv_$n.log 2>&1 < /dev/null & echo \$! > uncloyal/srv_$n.pid"; }
wait_srv(){ local n=$1 p=$2 i; for i in $(seq 1 150); do curl -s -m 3 http://$IP:$p/health | grep -q '"ok"' && { log "$n up: $(curl -s -m 5 http://$IP:$p/props | $PY -c 'import json,sys; print(json.load(sys.stdin).get("model_path","").split("/")[-1])')"; return 0; }
    ssh $S "kill -0 \$(cat ~/uncloyal/srv_$n.pid)" 2>/dev/null || { log "ABORT $n: server exited: $(ssh $S "tail -2 ~/uncloyal/srv_$n.log" | tr '\n' ' ')"; return 1; }; sleep 4; done; log "ABORT $n: not healthy"; return 1; }
stop_srv(){ local n; for n in "$@"; do ssh $S "P=\$(cat ~/uncloyal/srv_$n.pid 2>/dev/null); [ -n \"\$P\" ] && [ \"\$(basename \$(readlink /proc/\$P/exe))\" = llama-server ] && kill \$P && timeout 60 tail --pid=\$P -f /dev/null; rm -f ~/uncloyal/srv_$n.pid"; done; }
get_log(){ scp -q $S:uncloyal/srv_$1.log "$2" && sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' "$2"; }
rows(){ echo $(( $(wc -l < $Q/raw/main_$1.jsonl) - 1 )); }
