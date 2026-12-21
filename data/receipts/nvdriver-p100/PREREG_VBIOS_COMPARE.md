# PREREG: are .194's four P100 VBIOS images the same bytes, or only the same version?

Written 2026-12-21, before any dump. Mark's go (12-21): "sounds like a worthy side project".

**Prior art checked:** `ledger_precheck.py "VBIOS dump compare GP100 cards"` -> no VBIOS image comparison. Related:
`RESULT_GP100ALL.md` (12-06: under dcr000's `gp100-all` only 83:00.0 comes up) and `REPLY_DRAFT_141_VBIOS.md` (12-15:
all four report VBIOS `86.00.4D.00.01`; the three that fail the ACR load carry the second fuse pattern, 83:00.0 the first).
**What this adds:** "it is not the VBIOS" rested on the version string alone. A label is not the file; this compares
the images.

## Method

- `dump_vbios_194.sh` (as root on .194): sysfs ROM read of 02:00.0, 03:00.0, 82:00.0, 83:00.0, with size, sha256, and
  the stock driver's VBIOS and InfoROM image versions. Read-only. Dumps stay local (`~/vbios-dumps`, mode 700).
- h4rm0n1c's vbios-lab at `d8ba5bc` (0.9.1; audited 12-21: standard-library decoders, no network in the package;
  716 of 718 tests pass, the two failures are its optional Capstone and matplotlib extras), cloned outside this repo.
  `inventory` over the four, then `pairwise` for each card against 83:00.0, and `initscripts` 83:00.0 against each.
- Reported: whole-file hashes equal or not; for each pair, which BIT tables and init scripts differ and where; the
  falcon ucode table (BIT 'p') per card. Posted (only with Mark's go): decoded values, PCI IDs, VBIOS version.

## Predictions

- **P1:** the four images differ as whole files (per-board data), so whole-file hashes are not all equal.
- **P2:** every BIT 'P' table, init script and the falcon ucode table are identical across the four. If so, the VBIOS
  cannot be what separates the fuse patterns, and the ACR failure points at the driver's handling of the fuses.
- **P3:** if anything structural differs, it does not split 83:00.0 from the other three (no prediction of a lead).

## Limits

Four boards of one model and one VBIOS version. vbios-lab does not derive GP100's memory strap selection (its README),
so HBM configuration is out of scope. A sysfs read can fail with the driver bound; then the card is reported unread.
