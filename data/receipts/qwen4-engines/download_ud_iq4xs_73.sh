#!/bin/bash
# Runs ON .73 (Mark's OK, 12-06): unsloth/Qwen4-35B-A3B-GGUF UD-IQ4_XS, pinned revision, both shards, sha256 against the Hub's
# LFS oid. The one file every engine in PROTOCOL_DRAFT.md is tested on. Usage: download_ud_iq4xs_73.sh WANT_FILE REV
set -u
WANT=$1; REV=$2; D=/mnt/models/qwen4-35b-a3b-ud-iq4xs; L=$D/download.log; mkdir -p $D/UD-IQ4_XS; cd $D || exit 1
echo "start rev $REV $(date '+%F %T')" >> $L
while read -r P OID SIZE; do
  if [ -f "$P" ] && [ "$(stat -c %s "$P")" = "$SIZE" ] && [ "$(sha256sum "$P" | cut -c1-64)" = "$OID" ]; then echo "OK $P (already)" >> $L; continue; fi
  curl -sS -L --fail -C - -o "$P" "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/$REV/$P" || { echo "FAIL download $P" >> $L; exit 1; }
  [ "$(sha256sum "$P" | cut -c1-64)" = "$OID" ] && echo "OK $P sha ${OID:0:12}" >> $L || { echo "FAIL sha $P" >> $L; exit 1; }
done < "$WANT"
echo "DOWNLOAD_DONE $(date '+%F %T')" >> $L
