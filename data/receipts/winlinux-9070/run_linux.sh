#!/usr/bin/env bash
# One Linux leg of PREREG_WINLINUX_9070.md.  Usage: run_linux.sh L1|L2
# Writes everything under raw/<LEG>/ as it goes (one file per arm, synced after each).
set -uo pipefail
LEG=${1:?usage: run_linux.sh L1|L2}
case "$LEG" in L1|L2|L3) ;; *) echo "leg must be L1, L2 or L3 (L3: post hoc, Addendum 3)" >&2; exit 2 ;; esac
HERE=$(cd "$(dirname "$0")" && pwd)
BASE=${WININF_BASE:-/mnt/TG_2TB/AI/wininf-b13368}
OUT="$HERE/raw/$LEG"
[ -e "$OUT" ] && { echo "$OUT exists; refusing to overwrite a leg" >&2; exit 2; }
mkdir -p "$OUT"
EV="$OUT/events.tsv"
ev() { printf '%s\t%s\n' "$(date -u +%FT%T.%3NZ)" "$*" | tee -a "$EV"; }

declare -A MODEL=(
  [M1]=/mnt/TG_2TB/AI/Models/gemma4/gemma-4-12b-it-Q4_K_M.gguf
  [M2]=/mnt/TG_2TB/AI/Models/gpt-oss-20b/gpt-oss-20b-UD-Q6_K_XL.gguf
)
declare -A MSHA=(
  [M1]=0a270ec9fe6b34f4a0d33992b6135117b484ebc4766ab76b51d4ae8c457e4c42
  [M2]=f2ead52a7842a556ea10d5edd91a88e5af974856d2485ecaad3aade679832935
)
TEXT=/mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.test.raw
TEXT_SHA=173c87a53759e0201f33e0ccf978e510c2042d7f2cb78229d9a50d79b9e7dd08
declare -A DIR=( [vk]="$BASE/x/ubuntu-vulkan-x64" [hip]="$BASE/x/ubuntu-rocm-10.0-x64" )
declare -A DEVRE=( [vk]='Vulkan[0-9]+' [hip]='(ROCm|HIP)[0-9]+' )
declare -A BACKRE=( [vk]='Vulkan' [hip]='ROCm|HIP' )

bin() { find "${DIR[$1]}" -type f -name "$2" -perm -u+x | head -1; }

# ---------- environment record ----------
CARD=""
for c in /sys/class/drm/card[0-9]*/device; do
  [ -f "$c/mem_info_vram_total" ] && [ "$(cat "$c/vendor")" = 0x1002 ] && { CARD=$c; break; }
done
[ -n "$CARD" ] || { echo "no amdgpu card with VRAM found" >&2; exit 1; }
HW=$(ls -d "$CARD"/hwmon/hwmon* | head -1)
{
  echo "leg: $LEG"; echo "utc_start: $(date -u +%FT%TZ)"; echo "kernel: $(uname -r)"
  pacman -Q mesa vulkan-radeon hip-runtime-amd rocblas hipblas linux-firmware 2>/dev/null
  echo "power1_cap_w: $(( $(cat "$HW/power1_cap") / 1000000 ))  default: $(( $(cat "$HW/power1_cap_default" 2>/dev/null || echo 0) / 1000000 ))  max: $(( $(cat "$HW/power1_cap_max" 2>/dev/null || echo 0) / 1000000 ))"
  echo "pp_od_clk_voltage:"; sed 's/^/  /' "$CARD/pp_od_clk_voltage" 2>/dev/null
  echo "tuning daemons: lactd=$(systemctl is-active lactd 2>/dev/null) corectrl_running=$(pgrep -x corectrl >/dev/null && echo yes || echo no)"
  echo "power_profile: $(grep '\*' "$CARD/pp_power_profile_mode" 2>/dev/null | head -1)"
  echo "perf_level: $(cat "$CARD/power_dpm_force_performance_level" 2>/dev/null)"
  echo "vram_total_mib: $(( $(cat "$CARD/mem_info_vram_total") / 1048576 ))"
  echo "vram_used_mib_at_start: $(( $(cat "$CARD/mem_info_vram_used") / 1048576 ))"
  echo "gpu_holding_processes:"
  for p in /proc/[0-9]*; do ls -l "$p/fd" 2>/dev/null | grep -q -E 'renderD|kfd' && echo "  $(cat "$p/comm" 2>/dev/null)"; done | sort | uniq -c
} > "$OUT/env.txt" 2>&1

# ---------- L3 guard (Addendum 3): only at LACT defaults ----------
if [ "$LEG" = L3 ]; then
  cap=$(( $(cat "$HW/power1_cap") / 1000000 )); dflt=$(( $(cat "$HW/power1_cap_default") / 1000000 )); lvl=$(cat "$CARD/power_dpm_force_performance_level")
  if [ "$cap" != "$dflt" ] || [ "$lvl" != auto ]; then
    echo "L3 needs LACT defaults: cap ${cap} W (default ${dflt} W), level ${lvl} (want auto)" | tee "$OUT/L3_GUARD_FAILED"; exit 3
  fi
fi

# ---------- sampler (1 Hz), PID recorded at launch ----------
sampler() {
  echo "utc,busy_pct,sclk_mhz,mclk_mhz,power_w,temp_edge_c,temp_junction_c,vram_used_mib,gtt_used_mib" > "$OUT/gpu_1hz.csv"
  local pw="$HW/power1_average"; [ -f "$pw" ] || pw="$HW/power1_input"
  while :; do
    printf '%s,%s,%s,%s,%s,%s,%s,%s,%s\n' "$(date -u +%FT%TZ)" "$(cat "$CARD/gpu_busy_percent")" \
      "$(( $(cat "$HW/freq1_input" 2>/dev/null || echo 0) / 1000000 ))" "$(( $(cat "$HW/freq2_input" 2>/dev/null || echo 0) / 1000000 ))" \
      "$(( $(cat "$pw" 2>/dev/null || echo 0) / 1000000 ))" "$(( $(cat "$HW/temp1_input" 2>/dev/null || echo 0) / 1000 ))" \
      "$(( $(cat "$HW/temp2_input" 2>/dev/null || echo 0) / 1000 ))" "$(( $(cat "$CARD/mem_info_vram_used") / 1048576 ))" \
      "$(( $(cat "$CARD/mem_info_gtt_used") / 1048576 ))" >> "$OUT/gpu_1hz.csv"
    sleep 1
  done
}
sampler & SPID=$!; echo "$SPID" > "$OUT/sampler.pid"
trap 'kill "$SPID" 2>/dev/null; ev "leg end"' EXIT

ev "leg start $LEG"

# ---------- file identity ----------
for m in M1 M2; do
  got=$(sha256sum "${MODEL[$m]}" | cut -d' ' -f1)
  [ "$got" = "${MSHA[$m]}" ] || { ev "ABORT hash $m $got"; exit 1; }
done
[ "$(sha256sum "$TEXT" | cut -d' ' -f1)" = "$TEXT_SHA" ] || { ev "ABORT hash text"; exit 1; }
ev "hashes ok"

# ---------- binaries: versions, help, which HIP runtime ----------
for b in vk hip; do
  B=$(bin $b llama-bench); [ -n "$B" ] || { ev "ABORT no llama-bench in ${DIR[$b]}"; exit 1; }
  "$B" --version > "$OUT/version_$b.txt" 2>&1
  "$B" --help > "$OUT/help_bench_$b.txt" 2>&1
done
HIPLIB=$(find "${DIR[hip]}" -name 'libggml-hip.so*' | head -1)
[ -n "$HIPLIB" ] && ldd "$HIPLIB" > "$OUT/ldd_ggml_hip.txt" 2>&1

# ---------- device check: returns the device name, or fails ----------
devcheck() { # $1=vk|hip $2=tag
  local B L out name
  B=$(bin "$1" llama-bench)
  out="$OUT/devices_$2.txt"
  "$B" --list-devices > "$out" 2>&1
  if ! grep -q -E "^[[:space:]]*${DEVRE[$1]}:.*9070" "$out"; then
    L=$(bin "$1" llama-cli); [ -n "$L" ] && "$L" --list-devices > "$out" 2>&1
  fi
  name=$(grep -E -o "^[[:space:]]*${DEVRE[$1]}:.*9070" "$out" | head -1 | sed -E 's/^[[:space:]]*([A-Za-z]+[0-9]+):.*/\1/')
  [ -n "$name" ] || return 1
  echo "$name"
}

assert_rows() { # $1=jsonl $2=vk|hip
  python3 -I - "$1" "${BACKRE[$2]}" <<'EOF'
import json, re, sys
p, want = sys.argv[1], sys.argv[2]
rows = [json.loads(l) for l in open(p) if l.strip().startswith('{')]
bad = [r for r in rows if '9070' not in str(r.get('gpu_info', '')) or not re.search(want, str(r.get('backends', '')))]
print(f"{len(rows)} rows, {len(bad)} failing the device assert")
sys.exit(0 if rows and not bad else 1)
EOF
}

idle_check() { # average busy over 5 s, recorded
  local s=0; for i in 1 2 3 4 5; do s=$(( s + $(cat "$CARD/gpu_busy_percent") )); sleep 1; done
  echo $(( s / 5 ))
}

# ---------- bench passes: VK, HIP, VK, HIP per model ----------
for m in M1 M2; do
  for pass in 1 2; do
    for b in vk hip; do
      tag="${m}_${b}_p${pass}"
      dev=$(devcheck $b "$tag") || { ev "ARM FAIL $tag device check (see devices_$tag.txt)"; continue; }
      ev "arm start $tag dev=$dev idle_busy=$(idle_check)%"
      B=$(bin $b llama-bench)
      "$B" -m "${MODEL[$m]}" -dev "$dev" -ngl 99 -fa 1 -p 512 -n 128 -d 0,8192 -r 5 -o jsonl \
        > "$OUT/bench_$tag.jsonl" 2> "$OUT/bench_$tag.log"
      rc=$?
      sync -f "$OUT/bench_$tag.jsonl"
      if [ $rc -ne 0 ]; then ev "ARM FAIL $tag rc=$rc"; continue; fi
      if assert_rows "$OUT/bench_$tag.jsonl" $b >> "$EV"; then ev "arm end $tag ok"; else ev "ARM FAIL $tag device assert"; fi
    done
  done
done

# ---------- perplexity, one per model x backend ----------
for m in M1 M2; do
  for b in vk hip; do
    tag="${m}_${b}_ppl"
    dev=$(devcheck $b "$tag") || { ev "ARM FAIL $tag device check"; continue; }
    P=$(bin $b llama-perplexity); [ -n "$P" ] || { ev "ARM FAIL $tag no llama-perplexity"; continue; }
    ev "arm start $tag dev=$dev"
    "$P" -m "${MODEL[$m]}" -dev "$dev" -ngl 99 -fa on -c 512 --chunks 40 -f "$TEXT" > "$OUT/ppl_$tag.log" 2>&1
    rc=$?; sync -f "$OUT/ppl_$tag.log"
    ev "arm end $tag rc=$rc $(grep -o 'Final estimate: PPL = [0-9.]*' "$OUT/ppl_$tag.log" | tail -1)"
  done
done
ev "leg done $LEG"
