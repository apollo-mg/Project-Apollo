#!/usr/bin/env bash
# fetch_tier.sh BASE_URL DIR LIST PARK   (runs on .194) Completes DIR from LIST ("name size sha|-"), keeps files that are already whole, checks every size and
# hash, last line bad=0|bad=<why>. Stops by itself when the ssh that started it is gone, and refuses to start if table + tier would pass the /dev/shm quota (48.6 GiB).
set -uo pipefail
P=$PPID; U=$1; T=$2; L=$3; mkdir -p "$T"; [ -d "$4" ] && find "$4" -maxdepth 1 -type f -exec mv -t "$T" {} +
need=$(awk '{s+=$2} END {printf "%d", s}' "$L"); all=$(du -sB1 /dev/shm 2>/dev/null | cut -f1); own=$(du -sB1 "$T" | cut -f1)
[ $((all - own + need)) -lt 50500000000 ] || { echo "bad=space: others $((all - own)) + tier $need"; exit; }
cd "$T" || { echo bad=dir; exit; }
while read -r f size sha; do
  [ -d /proc/$P ] || exit
  if [ "$(stat -c %s "$f" 2>/dev/null)" != "$size" ]; then timeout 900 curl -fsSL -C - --retry 5 --retry-delay 5 -o "$f" "$U/$f"; fi
  [ "$(stat -c %s "$f" 2>/dev/null)" = "$size" ] || { echo "bad=size:$f"; exit; }
  [ "$sha" = - ] || [ "$(sha256sum "$f" | cut -d' ' -f1)" = "$sha" ] || { echo "bad=hash:$f"; exit; }
done < "$L"
ln -sf /dev/shm/q4kfc/ngram_embedding.safetensors ngram_embedding.safetensors; echo bad=0
