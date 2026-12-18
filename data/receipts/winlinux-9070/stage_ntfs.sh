#!/usr/bin/env bash
# Stage the Windows leg onto the shared NTFS "Games 2TB" drive: models, text, Windows release zips, the run script,
# and MANIFEST.sha256 (pinned hashes, checked again on Windows before anything runs).
# Needs Windows Fast Startup/hibernation off (powercfg /h off), or the volume mounts read-only.
# Usage: stage_ntfs.sh [mountpoint]   (default: wherever the volume labelled "Games 2TB" is mounted)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
BASE=${WININF_BASE:-/mnt/TG_2TB/AI/wininf-b13368}
MNT=${1:-$(findmnt -n -o TARGET -S LABEL="Games 2TB" || true)}
if [ -z "$MNT" ]; then
  echo "The Games 2TB volume is not mounted. Mount it (Dolphin, or: udisksctl mount -b '/dev/disk/by-label/Games\\x202TB')" >&2
  exit 1
fi
opts=$(findmnt -n -o OPTIONS --target "$MNT")
case ",$opts," in *,ro,*) echo "$MNT is mounted read-only (Windows hibernated? run powercfg /h off in Windows, shut down, retry)" >&2; exit 1 ;; esac
DEST="$MNT/apollo-wininf"
[ -e "$DEST/results" ] && { echo "$DEST/results exists: an earlier leg's results are there; copy them off first" >&2; exit 1; }
need=$(( 23 * 1024 * 1024 * 1024 ))
avail=$(df -B1 --output=avail "$MNT" | tail -1)
[ "$avail" -gt "$need" ] || { echo "not enough space on $MNT ($avail bytes free)" >&2; exit 1; }

# source path | relative destination | pinned sha256
FILES=(
  "/mnt/TG_2TB/AI/Models/gemma4/gemma-4-12b-it-Q4_K_M.gguf|models/gemma-4-12b-it-Q4_K_M.gguf|0a270ec9fe6b34f4a0d33992b6135117b484ebc4766ab76b51d4ae8c457e4c42"
  "/mnt/TG_2TB/AI/Models/gpt-oss-20b/gpt-oss-20b-UD-Q6_K_XL.gguf|models/gpt-oss-20b-UD-Q6_K_XL.gguf|f2ead52a7842a556ea10d5edd91a88e5af974856d2485ecaad3aade679832935"
  "/mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.test.raw|data/wiki.test.raw|173c87a53759e0201f33e0ccf978e510c2042d7f2cb78229d9a50d79b9e7dd08"
  "$BASE/dl/llama-b13368-bin-win-vulkan-x64.zip|zips/llama-b13368-bin-win-vulkan-x64.zip|77549767d85ad0fa04d8c5823394baad7b24ee032e2f444b065c65d51e125a07"
  "$BASE/dl/llama-b13368-bin-win-rocm-10.0-x64.zip|zips/llama-b13368-bin-win-rocm-10.0-x64.zip|9c3ccbb938e3bb9eee8028ca7f5ab635448741ba2a3c0d230cf59dce91a65dcc"
)
mkdir -p "$DEST/models" "$DEST/data" "$DEST/zips"
: > "$DEST/MANIFEST.sha256.tmp"
for row in "${FILES[@]}"; do
  IFS='|' read -r src rel sha <<< "$row"
  got=$(sha256sum "$src" | cut -d' ' -f1)
  [ "$got" = "$sha" ] || { echo "source hash mismatch: $src" >&2; exit 1; }
  cp "$src" "$DEST/$rel.part" && mv -f "$DEST/$rel.part" "$DEST/$rel"   # always copy: size equality proves nothing
  printf '%s  %s\n' "$sha" "$rel" >> "$DEST/MANIFEST.sha256.tmp"
  echo "staged $rel"
done
# AMD's Windows ROCm 10.0 libraries (rocm-sdk-libraries + rocm-sdk-device-gfx1201 wheels, unpacked together and
# verified against their RECORD files): kept in AMD's layout, since rocBLAS finds its kernels at ../.kpack/.
ROCM_SRC="$BASE/rocm-win-10.0/x/libs/_rocm_sdk_libraries"
[ -d "$ROCM_SRC/.kpack" ] || { echo "missing $ROCM_SRC" >&2; exit 1; }
rm -rf "$DEST/rocm.part" && mkdir -p "$DEST/rocm.part" && cp -r "$ROCM_SRC" "$DEST/rocm.part/" && rm -rf "$DEST/rocm" && mv "$DEST/rocm.part" "$DEST/rocm"
( cd "$ROCM_SRC/.." && find _rocm_sdk_libraries -type f -print0 | sort -z | xargs -0 sha256sum ) | sed 's#  #  rocm/#' >> "$DEST/MANIFEST.sha256.tmp"
echo "staged rocm/ ($(find "$DEST/rocm" -type f | wc -l) files)"
mv "$DEST/MANIFEST.sha256.tmp" "$DEST/MANIFEST.sha256"
cp "$HERE/run_windows.ps1" "$HERE/HANDOFF_WINDOWS.md" "$DEST/"
sync -f "$DEST/MANIFEST.sha256"
echo "staged to $DEST ($(du -sh "$DEST" | cut -f1)). Hashes are re-checked on Windows before the run."
