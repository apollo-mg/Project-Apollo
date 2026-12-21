# RESULT (partial): .73's two P100s carry one fuse pattern each, under the same VBIOS and InfoROM versions

`PREREG_VBIOS_COMPARE.md` (P4 recorded; P1-P3 and P5 still open). 2026-12-21.

**P4, the out-of-sample fuse classification, is on record before any `gp100-all` run on .73.** The rule frozen from
.194 (eight fuse words, checked by script against `raw/fuse_filtered_194.txt`) puts .73's **01:00.0 in the FIRST
pattern** (predicted to come up under dcr000's `gp100-all`, like .194's 83:00.0) and **02:00.0 in the SECOND**
(predicted to fail the ACR load, like .194's 02, 03 and 82). Neither card was NEW: all eight words match one of the two
patterns exactly, on both reads. `raw/fuse_classify_73.txt`.

**Across six cards the version labels still say nothing.** All six report VBIOS `86.00.4D.00.01`; .73's two also report
the same InfoROM image `H400.0201.00.08` across the two patterns. Fuse pattern: .194 one FIRST and three SECOND, .73 one
of each. So two of six FIRST so far; whether a pattern tracks anything about the board is not known.

**The .73 VBIOS dumps did not happen, and that is the board, not the script.** Both cards report "no rom file": the
Z370 board firmware assigned no expansion-ROM BAR (sysfs resource line 7 is zero on both; lspci lists no Expansion
ROM), so the kernel has no ROM to expose. P5 cannot be tested through sysfs on .73. Ways that remain, none taken without
Mark's go: NVIDIA's `nvflash --save` (a download; read-only use), or envytools' PROM read (needs a register write to
expose the ROM window, so it is not read-only). .194's server board may assign ROM BARs; that is the next dump.

**What this adds to #141 if it holds:** a test of the eight words on two cards they were not found on, with one
prediction each way. It becomes a result only when someone runs `gp100-all` on .73 (not planned; .73 is the daily
server).
