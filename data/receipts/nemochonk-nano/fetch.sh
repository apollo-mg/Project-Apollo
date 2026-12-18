#!/usr/bin/env bash
# ggml-org/NemoChonk-Nano-95B-A7B-Preview-GGUF: MXFP4 (original MXFP4 experts) + BF16 vision projector.
# Resumable; each file verified against the Hugging Face LFS sha256.
set -uo pipefail
D=~/AI/Models/nemochonk; mkdir -p "$D"; cd "$D"
U=https://huggingface.co/ggml-org/NemoChonk-Nano-95B-A7B-Preview-GGUF/resolve/main
while read -r f sha; do
  for try in 1 2 3; do aria2c -x 16 -s 16 -k 64M --continue=true --file-allocation=none --console-log-level=warn --summary-interval=0 -d "$D" -o "$f" "$U/$f" && break; echo "retry $try $f"; sleep 10; done
  got=$(sha256sum "$f" | cut -d" " -f1)
  if [ "$got" = "$sha" ]; then echo "OK $f $(stat -c %s "$f")"; else echo "HASH MISMATCH $f $got"; exit 1; fi
done <<LIST
NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf 52fdf74c8b99e85edf99ba063331668c2001119cc6b1c3d505ac723499928115
mmproj-NemoChonk-Nano-95B-A7B-Preview-BF16.gguf 89b57b7d5c2a9b0085b7ea87cef42567d34dcf51c0918cce0d7f29bcd18fc4fd
LIST
echo FETCH_OK
