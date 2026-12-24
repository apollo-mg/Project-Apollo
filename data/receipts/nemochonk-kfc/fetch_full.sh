#!/usr/bin/env bash
# Addendum 3: the full-size MXFP4 file (Mark's OK, 2026-12-23) downloaded to the desktop's home drive, size- and hash-checked. .194 has 18 GB of disk free and a 48.6 GiB /dev/shm quota, so it goes there in two parts.
set -u
DST=$HOME/models/nemochonk; F=NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf; SHA=52fdf74c8b99e85edf99ba063331668c2001119cc6b1c3d505ac723499928115
SIZE=$(curl -s "https://huggingface.co/api/models/ggml-org/NemoChonk-Nano-95B-A7B-Preview-GGUF/tree/5b23cecc099385045e5a93341377e3996b42a536" | python3 -c "import json,sys; print([f['size'] for f in json.load(sys.stdin) if f['path']=='$F'][0])")
mkdir -p "$DST" && cd "$DST" || exit 1
curl -sS -L --fail --retry 8 --retry-delay 5 -C - -o "$F.part" "https://huggingface.co/ggml-org/NemoChonk-Nano-95B-A7B-Preview-GGUF/resolve/5b23cecc099385045e5a93341377e3996b42a536/$F" || { echo FAIL_DOWNLOAD; exit 1; }
[ "$(stat -c %s "$F.part")" = "$SIZE" ] || { echo "FAIL_SIZE want $SIZE"; exit 1; }
H=$(sha256sum "$F.part" | cut -c1-64); [ "$H" = "$SHA" ] || { echo "FAIL_SHA $H"; exit 1; }
mv "$F.part" "$F"; echo "DOWNLOAD_OK $SIZE $H $(date '+%F %T')"
