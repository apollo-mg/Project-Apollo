#!/bin/bash
# Dory 2.0 4B BF16 GGUF from NVIDIA's own page (Mark's OK, 2026-12-23), size- and hash-checked. Home drive: the project drive is nearly full.
set -u
DST=$HOME/models/dory2; F=NVIDIA-Nemotron-Labs-Dory2.0-4B-BF16.gguf; SHA=9cbc59e3100d768affe4372fb0cc5cbc2ed28c3e19529171aadd254f344ccd17
mkdir -p "$DST" && cd "$DST" || exit 1
curl -sS -L --fail --retry 5 -C - -o "$F.part" "https://huggingface.co/nvidia/NVIDIA-Nemotron-Labs-Dory2.0-4B-GGUF/resolve/main/$F" || { echo FAIL_DOWNLOAD; exit 1; }
[ "$(stat -c %s "$F.part")" = 8243634912 ] || { echo FAIL_SIZE; exit 1; }
H=$(sha256sum "$F.part" | cut -c1-64); [ "$H" = "$SHA" ] || { echo "FAIL_SHA $H"; exit 1; }
mv "$F.part" "$F"; echo "DOWNLOAD_OK $H $(date '+%F %T')"
