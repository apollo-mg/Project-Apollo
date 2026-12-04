#!/bin/bash
# ExecStopPost for abstend chains (2026-12-04): restart only the desktop services the chain itself paused, which the
# chain recorded in FILE. A service that was off when the chain started stays off. Before this, the launch line started
# every service in hosts.json's pause list unconditionally, and Clef (off by choice, an older build that crashes under
# the system ROCm) was restarted into a segfault loop. Usage: restore_paused.sh FILE UNIT...   (UNITs in start order)
f=$1; shift
[ -s "$f" ] || exit 0
for u in "$@"; do grep -qw -- "$u" "$f" && systemctl --user start "$u"; done
rm -f "$f"
