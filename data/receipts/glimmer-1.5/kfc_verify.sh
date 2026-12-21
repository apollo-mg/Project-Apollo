#!/usr/bin/env bash
# On .194: re-check one arm's files against the pinned hashes before it runs. Usage: kfc_verify.sh meta|3.35|4.35
set -uo pipefail
A=~/AI/Models/abstend
if [ "$1" = meta ]; then
  [ "$(sha256sum $A/Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf | cut -d' ' -f1)" = ded20b3bb3e98b9872a53e6e4c59b4b2e4c77d793c9559ac5c534d415addeb91 ] && echo "verify meta OK" && exit 0
  echo "verify meta FAILED"; exit 1
fi
D=$A/Muse-Glimmer-1.5-30B-EXL3-KFC-${1}bpw; n=0
while read -r f size sha; do
  [ "$(stat -c %s "$D/$f" 2>/dev/null)" = "$size" ] || { echo "verify $1 SIZE FAILED $f"; exit 1; }
  if [ "$sha" != "-" ]; then [ "$(sha256sum "$D/$f" | cut -d' ' -f1)" = "$sha" ] || { echo "verify $1 HASH FAILED $f"; exit 1; }; n=$((n+1)); fi
done < ~/kfc/kfc_${1}_files.txt
echo "verify $1 OK ($n LFS files by sha256, all by size)"
