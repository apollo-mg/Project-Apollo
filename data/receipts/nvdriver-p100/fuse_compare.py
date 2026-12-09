#!/usr/bin/env python3
"""Read-only fuse comparison for nvdriver#141 (dcr000's request, 2026-12-07). Run ON .194 as root with NVIDIA's driver loaded
and the cards idle: sudo python3 -I ~/fuse_compare.py
Maps each P100's BAR0 (/sys/bus/pci/devices/<bdf>/resource0) READ-ONLY and reads 0x000000, 0x000a00 and 0x021100..0x021ffc,
twice. No writes. Raw values (which include card-identifying words) go to ~/nvdab/fuse_raw.json (mode 600, local only, never
posted). Printed and written to ~/nvdab/fuse_filtered.txt: chip id/rev per card, and only the offsets where the three failing
cards (02, 03, 82) agree with each other and 83:00.0 differs, excluding 0xbadf.... (no register), the identifying offsets
dcr000 listed, and anything unstable between the two reads."""
import json, mmap, os, sys
FAIL = ["0000:02:00.0", "0000:03:00.0", "0000:82:00.0"]; GOOD = "0000:83:00.0"
EXCLUDE = set(range(0x02125c, 0x021274 + 1, 4)) | {0x021344, 0x021348, 0x021358}
OFFS = [0x000000, 0x000a00] + list(range(0x021100, 0x022000, 4))
home = os.path.expanduser("~" + os.environ.get("SUDO_USER", "")); out = os.path.join(home, "nvdab"); os.makedirs(out, exist_ok=True)

def read_card(bdf):
    fd = os.open(f"/sys/bus/pci/devices/{bdf}/resource0", os.O_RDONLY | os.O_SYNC)
    try:
        m = mmap.mmap(fd, 0x1000000, mmap.MAP_SHARED, mmap.PROT_READ)
        w = memoryview(m).cast("I")          # aligned 32-bit reads, as a register wants; no byte-wise access
        vals = [{o: int(w[o // 4]) for o in OFFS} for _ in range(2)]
        w.release(); m.close()
    finally:
        os.close(fd)
    return vals

raw = {}
for bdf in FAIL + [GOOD]:
    a, b = read_card(bdf)
    raw[bdf] = {"read1": {hex(o): f"{v:08x}" for o, v in a.items()}, "stable": [hex(o) for o in OFFS if a[o] == b[o]]}
p = os.path.join(out, "fuse_raw.json"); json.dump(raw, open(p, "w"), indent=1); os.chmod(p, 0o600)

V = {bdf: {int(o, 16): int(v, 16) for o, v in raw[bdf]["read1"].items()} for bdf in raw}
S = {bdf: {int(o, 16) for o in raw[bdf]["stable"]} for bdf in raw}
lines = ["chip id / revision (0x000000 / 0x000a00):"] + [f"  {bdf}: {V[bdf][0]:08x} / {V[bdf][0xa00]:08x}" for bdf in FAIL + [GOOD]]
hits = []
for o in OFFS[2:]:
    if o in EXCLUDE or any(o not in S[b] for b in raw): continue
    fv = {V[b][o] for b in FAIL}; g = V[GOOD][o]
    if len(fv) == 1 and g not in fv and (g >> 16) != 0xbadf and (next(iter(fv)) >> 16) != 0xbadf:
        hits.append(f"  0x{o:06x}: 02/03/82 = {next(iter(fv)):08x}, 83 = {g:08x}")
nbad = sum((V[GOOD][o] >> 16) == 0xbadf for o in OFFS[2:])
lines += [f"fuse block 0x021100-0x021ffc: {len(OFFS) - 2} words, {nbad} read 0xbadf.... on 83:00.0;"
          f" unstable between reads: {sum(o not in S[b] for b in raw for o in OFFS)}",
          f"offsets where the three failing cards agree and 83 differs (identifying offsets excluded): {len(hits)}"] + hits
txt = "\n".join(lines); print(txt); open(os.path.join(out, "fuse_filtered.txt"), "w").write(txt + "\n")
