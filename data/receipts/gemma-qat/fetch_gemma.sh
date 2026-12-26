#!/usr/bin/env bash
# Google's three Gemma 4 12B files (Mark's OK, 2026-12-26) to the desktop's home drive: the ordinary model, the QAT weights before rounding, the QAT Q4_0 GGUF. Pinned revisions; every LFS file checked by size and sha256.
set -u; W=$HOME/models/gemma4-12b; mkdir -p "$W"
python3 - "$W" <<'P'
import hashlib, json, os, subprocess, sys, urllib.request
W = sys.argv[1]; bad = 0
for repo, rev, sub in (("google/gemma-4-12B-it", "43c9d014b231", "it"), ("google/gemma-4-12B-it-qat-q4_0-unquantized", "b6ed86275a6a", "qat-unq"), ("google/gemma-4-12B-it-qat-q4_0-gguf", "29d097773436", "qat-gguf")):
    d = json.load(urllib.request.urlopen(f"https://huggingface.co/api/models/{repo}?blobs=true", timeout=60)); assert d["sha"].startswith(rev), (repo, d["sha"]); os.makedirs(f"{W}/{sub}", exist_ok=True)
    for s in d["siblings"]:
        f, z, h = s["rfilename"], s.get("size"), (s.get("lfs") or {}).get("sha256"); p = f"{W}/{sub}/{f}"
        if f.startswith(("mmproj", ".git")) or f.endswith((".png", ".jpg", ".pdf")) or "/" in f: continue
        for _ in range(5):
            if os.path.exists(p) and os.path.getsize(p) == z: break
            subprocess.run(["curl", "-fsSL", "-C", "-", "--retry", "5", "-o", p, f"https://huggingface.co/{repo}/resolve/{d['sha']}/{f}"])
        ok = os.path.getsize(p) == z
        if ok and h:
            x = hashlib.sha256(); fh = open(p, "rb")
            while b := fh.read(1 << 24): x.update(b)
            ok = x.hexdigest() == h
        bad += not ok; print("ok " if ok else "BAD", sub, f, z, (h or "")[:16], flush=True)
print("FETCH_OK" if not bad else "FETCH_FAIL", flush=True)
P
