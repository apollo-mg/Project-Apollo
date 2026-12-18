#!/usr/bin/env bash
# Download the four llama.cpp b13368 (v1.2.0) release archives, verify each against the digest the GitHub
# release API published, and extract each into its own empty directory. Run only after Mark approves the downloads.
# Usage: fetch_release.sh [--with-win-cpu]
set -euo pipefail
BASE=${WININF_BASE:-/mnt/TG_2TB/AI/wininf-b13368}
URL=https://github.com/ggml-org/llama.cpp/releases/download/b13368
declare -A SHA=(
  [llama-b13368-bin-ubuntu-vulkan-x64.tar.gz]=cf3808175fe69d93f2b5283a9585638603cb61a7b4e6bb7e03fc2f8994ebddd5
  [llama-b13368-bin-ubuntu-rocm-10.0-x64.tar.gz]=3f1557a2e9a5c19f4eebb2d43a8b5a3a98c82a89083e9e0b2ea7134480437ad0
  [llama-b13368-bin-win-vulkan-x64.zip]=77549767d85ad0fa04d8c5823394baad7b24ee032e2f444b065c65d51e125a07
  [llama-b13368-bin-win-rocm-10.0-x64.zip]=9c3ccbb938e3bb9eee8028ca7f5ab635448741ba2a3c0d230cf59dce91a65dcc
)
# Only needed if the win-rocm zip turns out to lack the tools (release.yml says they are merged in from it).
[ "${1:-}" = --with-win-cpu ] && SHA[llama-b13368-bin-win-cpu-x64.zip]=6ddc1b22f4d41c191097cb1474e6ccc64d76f006c2b178cb04c61e64cddc103f

mkdir -p "$BASE/dl" "$BASE/x"
for f in "${!SHA[@]}"; do
  d="$BASE/dl/$f"
  if [ ! -f "$d" ]; then curl -fL --retry 3 -o "$d.part" "$URL/$f" && mv "$d.part" "$d"; fi
  got=$(sha256sum "$d" | cut -d' ' -f1)
  if [ "$got" != "${SHA[$f]}" ]; then echo "HASH MISMATCH $f: $got" >&2; exit 1; fi
  echo "ok  $f  $(stat -c %s "$d") bytes"
  # Linux archives are extracted for the Linux legs; Windows zips are only listed (they are extracted on Windows).
  case "$f" in
    *.tar.gz)
      n=${f%.tar.gz}; n=${n#llama-b13368-bin-}; x="$BASE/x/$n"
      if [ ! -d "$x" ]; then mkdir "$x.tmp" && tar -xzf "$d" -C "$x.tmp" && mv "$x.tmp" "$x"; fi ;;
    *.zip)
      unzip -l "$d" > "$BASE/dl/$f.listing.txt" ;;
  esac
done
echo "--- extracted"; ls "$BASE/x"
echo "--- amdhip64 in the Windows ROCm zip:"; grep -i -E "amdhip64|rocblas|hipblas" "$BASE/dl/llama-b13368-bin-win-rocm-10.0-x64.zip.listing.txt" | head || echo "(none)"
echo "--- tools in the Windows zips:"; grep -h -o -E "llama-(bench|perplexity|cli)\.exe" "$BASE"/dl/*.zip.listing.txt | sort | uniq -c
