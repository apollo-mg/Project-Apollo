#!/usr/bin/env bash
# meta-models/Muse-Glimmer-1.5-30B-GGUF @916bf4e6: the QAD INT4 model as Q4_K + the INT4 DFlash-2 drafter. aria2c -x16; sha256 vs HF LFS.
set -uo pipefail
D=~/AI/Models/abstend; mkdir -p "$D"; cd "$D"
U=https://huggingface.co/meta-models/Muse-Glimmer-1.5-30B-GGUF/resolve/916bf4e6737f6e99751310a7d4c569f21da516aa
while read -r f sha; do
  for try in 1 2 3; do aria2c -x 16 -s 16 -k 64M --continue=true --file-allocation=none --console-log-level=warn --summary-interval=0 -d "$D" -o "$f" "$U/$f" && break; echo "retry $try $f"; sleep 10; done
  got=$(sha256sum "$f" | cut -d" " -f1)
  if [ "$got" = "$sha" ]; then echo "OK $f $(stat -c %s "$f")"; else echo "HASH MISMATCH $f $got"; exit 1; fi
done <<LIST
Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf ded20b3bb3e98b9872a53e6e4c59b4b2e4c77d793c9559ac5c534d415addeb91
dflash-Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf f60ab6dee1087d830cea161e8b9aa0190fe4e1dd857a78caa892aa2664f461d2
LIST
echo FETCH_OK
