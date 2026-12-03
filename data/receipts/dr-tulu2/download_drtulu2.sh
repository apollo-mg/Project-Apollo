#!/bin/bash
# DR-Tulu2-4B (Ai2; RL-only on Qwen3.5-4B, no SFT) and its starting model Qwen3.5-4B (Mark's OK, 12-03).
# Every file of each repo to the desktop; LFS files checked against the Hub's sha256. One repo at a time.
set -u
ROOT=/mnt/TG_2TB/AI/Models; L=/mnt/TG_2TB/Projects/Apollo/data/receipts/dr-tulu2/raw/download.log; echo "start $(date '+%F %T')" >> $L
for PAIR in "allenai/DR-Tulu2-4B dr-tulu2-4b" "Qwen/Qwen3.5-4B qwen35-4b"; do
  set -- $PAIR; REPO=$1; D=$ROOT/$2; mkdir -p $D; cd $D || exit 1
  curl -s -m 60 "https://huggingface.co/api/models/$REPO/tree/main" > files.json
  curl -s -m 60 "https://huggingface.co/api/models/$REPO" | python3 -c "import sys,json; print(json.load(sys.stdin).get('sha'))" > COMMIT.txt
  python3 -c "
import json
for f in json.load(open('files.json')):
    if f['type'] == 'file' and f['path'] != '.gitattributes': print(f['path'], (f.get('lfs') or {}).get('oid', '-'))" > want.txt
  while read -r P OID; do
    mkdir -p "$(dirname "$P")"
    if [ -f "$P" ] && [ "$OID" != "-" ] && [ "$(sha256sum "$P" | cut -c1-64)" = "$OID" ]; then echo "OK $REPO $P (already)" >> $L; continue; fi
    curl -sS -L --fail -o "$P" "https://huggingface.co/$REPO/resolve/main/$P" || { echo "FAIL download $REPO $P" >> $L; exit 1; }
    if [ "$OID" != "-" ]; then [ "$(sha256sum "$P" | cut -c1-64)" = "$OID" ] && echo "OK $REPO $P" >> $L || { echo "FAIL sha $REPO $P" >> $L; exit 1; }; fi
  done < want.txt
  echo "REPO_DONE $REPO commit $(cat COMMIT.txt) $(date '+%F %T')" >> $L
done
echo "DOWNLOAD_DONE $(date '+%F %T')" >> $L
