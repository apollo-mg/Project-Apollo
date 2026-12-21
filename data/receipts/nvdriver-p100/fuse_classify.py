#!/usr/bin/env python3
"""PREREG_VBIOS_COMPARE.md addendum 1: classify every NVIDIA GPU on this host by the eight fuse words that separated
.194's cards (RESULT_GP100ALL.md, REPLY_DRAFT_141_FUSES.md). Run as root with NVIDIA's driver loaded:
    sudo python3 -I fuse_classify.py
Maps each card's BAR0 (/sys/bus/pci/devices/<bdf>/resource0) READ-ONLY and reads boot0 (0x000000), 0x000a00 and the
eight offsets, twice, as fuse_compare.py did on .194. No writes to the card. Prints only those words, which were
already public on #141 and identify no board, and the class. The rule below is frozen from .194 (12-07) and must not
be edited to fit a new card: a card that matches neither pattern is reported as NEW, with no prediction."""
import mmap, os, socket
from pathlib import Path

OFFS = [0x021254, 0x021258, 0x0212a0, 0x0212a4, 0x021e88, 0x021e90, 0x021f00, 0x021f04]
FIRST = [0x1, 0x2, 0x2, 0x2, 0x0, 0x0, 0x1, 0x0]    # 83:00.0 on .194: loads ACR, CUDA up under gp100-all
SECOND = [0x2, 0x5, 0x6, 0x5, 0x1, 0x1, 0x0, 0x1]   # 02/03/82 on .194: ACR load fails under gp100-all
GP100_BOOT0 = 0x130000a1


def read(bdf):
    fd = os.open(f"/sys/bus/pci/devices/{bdf}/resource0", os.O_RDONLY | os.O_SYNC)
    try:
        m = mmap.mmap(fd, 0x1000000, mmap.MAP_SHARED, mmap.PROT_READ)
        w = memoryview(m).cast("I")
        vals = [[int(w[o // 4]) for o in [0, 0xa00] + OFFS] for _ in range(2)]
        w.release(); m.close()
    finally:
        os.close(fd)
    return vals


host = socket.gethostname().split(".")[0]
cards = sorted(p.name for p in Path("/sys/bus/pci/devices").iterdir()
               if (p / "vendor").read_text().strip() == "0x10de" and (p / "class").read_text().startswith("0x03"))
print(f"{host}: {len(cards)} NVIDIA display device(s)")
for bdf in cards:
    a, b = read(bdf)
    if a != b:
        print(f"  {bdf}: UNSTABLE between the two reads; not classified"); continue
    boot0, rev, words = a[0], a[1], a[2:]
    if boot0 != GP100_BOOT0:
        cls = f"not GP100 A1 (boot0 {boot0:08x}); not classified"
    elif words == FIRST:
        cls = "FIRST pattern -> predicted to come up under gp100-all"
    elif words == SECOND:
        cls = "SECOND pattern -> predicted to fail the ACR load under gp100-all"
    else:
        cls = "NEW pattern -> no prediction"
    print(f"  {bdf}: boot0 {boot0:08x} / {rev:08x}  words " + " ".join(f"{v:x}" for v in words) + f"  {cls}")
