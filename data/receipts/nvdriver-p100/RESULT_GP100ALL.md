# RESULT: dcr000's `gp100-all` nvdriver branch on .194's four Tesla P100s -- one card of four comes up, and on that card CUDA reproduces NVIDIA's driver exactly (KLD 0.000603 / 99.059 % same top, 240 of 240 answers word for word) at 0.23-0.30 of its speed; the other three stop at the same secure-boot step with identical values every time

**Prereg:** `PREREG_RETEST_GP100ALL.md` (`75b283db`, committed before the swap). **Run:** 2026-12-06 00:14-01:49, .194
(2x Xeon E5-2650 v3; four Tesla P100-PCIE-16GB at PCIe 3.0 x16, 02:00.0 and 03:00.0 on socket 0, 82:00.0 and 83:00.0 on
socket 1; VBIOS 86.00.4D.00.01 on all four; kernel 7.0.0-44-generic; NVIDIA 580.178.04 user space; Intel IOMMU on,
translated domains (DMA-FQ), not pass-through). **Code:** `dcr000/nvdriver` `gp100-all` @ `97834896`, unmodified, `make
modules uvm-bridge modeset-bridge` (all three build checks pass). **Load (Mark, root):** `nvdriver_swap_gp100all.sh`
(fan daemon stopped and BMC full fan; NVIDIA's modules blocked via `/run/modprobe.d` and unloaded; `gp100.fw` from the
branch's extractor, 24 records, `e16649ac...`; linux-firmware `nvidia/gp100/`; `insmod nvidia_rs.ko 'pci_target=*'
runtime_engines=1 driver_version=580.178.04 gp100_pmu_rtos=0`; both bridges; `bind_dev_nodes.sh --bind`). Warm path.
**Logs:** `raw/state_gp100all.log`, `raw/g1_kernel_bringup.txt`, `raw/g2_kernel.txt`, `raw/g2_card83.log`, bench and KLD
logs; M1 rows `quant-abstention/raw/main_NVDAB_{GP100ALL83,RESTORE_G,RESTORE_G83}_9B.jsonl`.

## What happened

1. **All four cards bind; one comes up.** The first nvidia-smi brings the cards up one at a time in bus order. 02:00.0,
   03:00.0 and 82:00.0 each run the GP100 bring-up twice per open and stop at the same place every time, with identical
   values on all three:
   `4c470310 1, 2, 3` -> `4c470033 00000010` -> `4c470311 00000004` -> `4c470312 fffffffb`, then the snapshot
   `4c470320..32d` = `10 10 0 3002 00fffe02 3 10080006 10 3000 10 3000 0 5fecf1f1 81`, `4c470331 9`, `4c470332 fffffffb`.
   83:00.0, last in line, reads `4c470033 00000000` at the same step and goes on to `4c470002 3`. nvidia-smi lists only
   83:00.0. The first 53 bring-up notes are identical on 02:00.0, 03:00.0 and the working 83:00.0, so two failing cards match
   the working one exactly up to the failing step; 82:00.0 differs in three words that look like addresses (`4c4700e0`
   `00ff7620` vs `00ff76a0`, `4c4700e1` `00ffbfe0` vs `00ff6fb0`, `4c4700b7` `00ff6fb0` vs `00ff6fa0`). Not the floorsweeping: after `4c470330 8`, 82:00.0 carries the
   same per-GPC words as 83:00.0 (`4c4700b2..b7` and `4c470336..33b` in that block) and still fails. Not the VBIOS (the same on all four).
   No DMAR (IOMMU) fault, Xid, oops or call trace anywhere in the session's kernel log.
2. **CUDA system-wide fails; one card alone works.** With all four nodes bound, `cuInit` returns 101 after about 12 s for
   every device, and `CUDA_VISIBLE_DEVICES` (index or UUID) does not change it. Through the branch's
   `rmapi_namespace_launcher.py` with only 83:00.0 presented it works -- but only as `/dev/nvidia3`, the card's Device
   Minor; presented as `/dev/nvidia0`, `cuInit` returns 100 at once.
3. **On 83:00.0, the numbers are NVIDIA's.** Same llama.cpp binary as every stock reference (`33aeb17f8` + sm60 fp32
   carve-out), Qwen3.5-9B Q8_0, one card:

| | NVIDIA's driver, card 0 (12-01 baseline; 12-06 restore) | NVIDIA's driver, card 83 (12-06 restore) | gp100-all, card 83 |
|---|---|---|---|
| CUDA probe (context, 64 MiB round trip, memset readback) | -- | -- | byte-identical, 1.0 s |
| llama-bench pp512 / tg128 (t/s) | 368.28 / 30.43; 368.42 / 30.48 | 369.84 / 30.52 | 86.57 / 9.18 |
| KLD to the CPU base, 10 x 512 | 0.000603 / 99.059 % | 0.000603 / 99.059 % | **0.000603 / 99.059 %** |
| M1 240 answers vs `NVDAB_STOCK_9B` (greedy) | 240 / 240 | 240 / 240 | **240 / 240** text and grade |

4. **Graceful poweroff** with the module loaded (and three failed bring-ups): chassis off about 15 s after `poweroff`.
   After the power cycle NVIDIA's driver, both cards: identical to the baseline (table above).

| # | prediction | result |
|---|---|---|
| G1 nvidia-smi lists four P100s (0.85) | **fails:** one (83:00.0) |
| G2 CUDA context + 64 MiB round trip on all four (0.70) | **fails:** three cards never come up and `cuInit` fails system-wide; holds on 83:00.0 alone through the launcher |
| G3 KLD exactly stock (0.75) | **holds** on 83:00.0 |
| G4 M1 240/240 identical (0.70) | **holds** on 83:00.0 |
| G5 tg128 0.15-0.40 of stock (0.60) | **holds:** 0.30 (pp512 0.23) |
| G6 no Xid, fault or call-trace line (0.55) | **holds** |
| G7 graceful poweroff within 3 min (0.60) | **holds:** ~15 s |

## Reading

1. **Where it runs, it is exact.** The first numerical check on the branch -- a KLD against a CPU reference and a 240-answer
   replay rather than one prompt's text -- matches NVIDIA's driver to the last printed digit on the same card. At boot clocks
   it is a correct, slow driver.
2. **Bring-up is the blocker on this host,** at one secure-boot step with a fixed failure signature. Candidates the data
   rules out: VBIOS, floorsweeping, everything the first 53 notes record (02 and 03 match the working card on all of them), a one-off race (every retry fails the same way, and the order was strictly sequential).
   One host difference from the working reports: our IOMMU translates (DMA-FQ) where dcr000's and phamid's ran
   pass-through; no IOMMU fault was logged, so that is a lead, not a cause.
3. **Two usability gaps for multi-card hosts:** one failed card makes `cuInit` fail for every card, and the launcher must
   present a card under its Device Minor.

## Deviations

G2-G6 ran on 83:00.0 alone through the namespace launcher (Mark, root), not system-wide on card 0 as registered, because
only that card came up and system-wide CUDA failed; the restore check added card 83 on NVIDIA's driver as the same-card
control. The launcher was run three times: the first with a script bug (HOME stayed /root; nothing reached the card), the
second presenting the card as `/dev/nvidia0` (twice, `cuInit` 100), the third as `/dev/nvidia3` (the run above). A first
test run with all nodes bound was stopped after the four probes failed; its leftover `llama-bench` was killed by PID.

## Limits

One host, one commit, warm path only (no cold start), boot clocks only, one model and binary.

## Follow-up (2026-12-06 evening, dcr000's two tests on 02:00.0; not preregistered)

dcr000 read the notes on #141: the three cards stop inside the signed linux-firmware ACR (`ucode_load.bin`), which halts with
0x10 in PMU MAILBOX0 (success is 0; the driver writes `0xcafebeef` first). He asked for two tests, both run on 02:00.0:

1. **One card alone, warm hand-over** (`nvdriver_swap_gp100all_one.sh`, `pci_target=0000:02:00.0`): nvidia-smi finds no device;
   every attempt stops at `4c470033 00000010` / `4c470312 fffffffb`; the first attempt's 112 notes are identical, ids and
   values, to the four-card load. So the failure is not an interaction between cards.
2. **Cold start** (`nvdriver_cold_gp100all.sh`): one boot with `module_blacklist=nvidia,...` on the kernel command line (Mark
   edited `/etc/default/grub` and reverted it after), after a graceful poweroff and 30 s off; `gp100_cold_post=1`. The cold POST
   ran from the card's own VBIOS and finished (power-on values `40002020` / `20` / `300`, VBIOS extent `0002db8c`, nine DEVINIT
   steps, POST 2, `0x100ce0` `209`), then the ACR failed exactly as before, both attempts. The failure snapshot matches the warm
   one except `4c470324` (`1ffffe02` cold, `00fffe02` warm).

**Reading:** the ACR failure on these cards survives a cold start, so it is a property of the cards (with this linux-firmware
ACR), not state left by NVIDIA's driver. A fuse-revision check is one untested explanation. Logs: `raw/g3_kernel_onecard.txt`,
`raw/g4_kernel_cold.txt`, `raw/notes_02_onecard_attempt1.txt`, `raw/notes_02_cold_attempt1.txt`.
- After the one-card and cold-start tests, a power cycle back to NVIDIA's driver: 02:00.0 KLD 0.000603 / 99.059 %, M1 240/240 identical to the baseline, bench 368.65 / 30.47 (`restore_check_c.sh`).
