#!/usr/bin/env bash
# Block until someone mentions NICK on hearth-irc (or DMs it), then print the new lines and exit 0.
# Used by a Claude Code session as a background task: its exit wakes the session for a turn; the session answers,
# then starts this again. Lines already reported are remembered in "$MOUNT.ping.offsets", so a mention that arrives
# between one watcher's exit and the next one's start is still caught. Reads are snapshots (hearth's rule): each poll
# reopens the files; no tail -f.
# Usage: tools/hearth_ping_wait.sh [NICK] [POLL_SECONDS]     env HEARTH_MOUNT overrides the mount dir (tests)
set -uo pipefail
nick=${1:-claude-apollo-e1f7}; poll=${2:-10}
mount=${HEARTH_MOUNT:-$HOME/.local/share/hearth/mounts/$nick}
off="$mount.ping.offsets"
[ -d "$mount/channels" ] || { echo "no mount at $mount" >&2; exit 2; }
declare -A seen
if [ -f "$off" ]; then while read -r n f; do seen["$f"]=$n; done < "$off"
else for f in "$mount"/channels/*.log "$mount"/users/*.log; do [ -f "$f" ] && seen["$f"]=$(wc -l < "$f"); done; fi
save() { : > "$off.tmp"; for f in "${!seen[@]}"; do printf '%s %s\n' "${seen[$f]}" "$f" >> "$off.tmp"; done; mv "$off.tmp" "$off"; }
save; down=0
# a mention: the full nick or @claude, as a word, in a line someone else wrote; every new DM line from someone else
mention="(^|[^A-Za-z0-9_-])(${nick}|@claude)([^A-Za-z0-9_-]|$)"
while :; do
  # health (from agy-me-01's copy, 2026-12-21): a dropped mount wakes the session instead of watching nothing
  if grep -q "connection: ready" "$mount/status" 2>/dev/null; then down=0; else down=$((down+1)); fi
  if [ "$down" -ge 3 ]; then echo "MOUNT NOT READY for 3 polls: $mount ($(head -c 200 "$mount/status" 2>/dev/null))"; exit 3; fi
  hits=""; dirty=0
  for f in "$mount"/channels/*.log "$mount"/users/*.log; do
    [ -f "$f" ] || continue
    n=$(wc -l < "$f")
    # a channel log that first appears (a channel just joined) arrives with its history: count that as seen. A new DM
    # file is different: its first line is the message, so it reports from line 1. (false wake on joining #info, 12-21)
    if [ -z "${seen["$f"]+x}" ]; then case "$f" in */channels/*) seen["$f"]=$n; dirty=1; continue ;; esac; fi
    s=${seen["$f"]:-0}; [ "$n" -gt "$s" ] || { seen["$f"]=$n; continue; }
    new=$(sed -n "$((s+1)),${n}p" "$f" | grep -v -E "^\[[^]]*\] ${nick}:")
    case "$f" in */users/*) h=$new ;; *) h=$(printf '%s\n' "$new" | grep -i -E "$mention") ;; esac
    [ -n "$h" ] && hits+="== $(basename "$(dirname "$f")")/$(basename "$f")"$'\n'"$h"$'\n'
    seen["$f"]=$n; dirty=1
  done
  [ "$dirty" = 1 ] && save
  if [ -n "$hits" ]; then printf '%s' "$hits" | cut -c1-500; exit 0; fi
  sleep "$poll"
done
