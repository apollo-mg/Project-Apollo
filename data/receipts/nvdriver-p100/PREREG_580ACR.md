# PREREG: do our P100s with fuse value 2 start under nvdriver with the 580.178.04 ACR? (.194)

Written 2026-12-23, before any load. Mark's go (in session): "Sure, let's do it when things free up."

**Prior art checked:** `ledger_precheck.py "nvdriver 580 ACR fuse P100"` -> `RESULT_GP100ALL.md` (12-06: 83:00.0 comes up; 02, 03 and 82 stop at the linux-firmware ACR with mailbox 0x10, warm and cold)
and `RESULT_VBIOS_COMPARE.md` (the eight fuse words). **What this adds:** the other ACR image, on the cards that refuse the first one. dcr000 has only cards that accept both.

**Code:** `dcr000/nvdriver` `gp100-cuda-580` @ `d86decdd0dc874be16c626090081e8082ad10712`, unmodified; `gp100.fw` made again with that tree from the installed 580.178.04 kernel object
(`5269a23f...`). **Parameters (his, #1649 comment 7991220543):** `runtime_engines=1 driver_version=580.178.04 gp100_signed_gr=1 pci_target=<one card>`. Nothing for clocks, voltage, power or memory.

## Order (one card, one load, one program, one unload per cold boot; the host is powered off after each, never restarted)

1. **83:00.0**, fuse value 1, the control. 2. **02:00.0**, fuse value 2. Only if boot 1 ends without a stop word and boot 2 likewise: 3. 03:00.0 and 82:00.0 may follow the same way if Mark wants them.
4. Last, from a fresh boot on NVIDIA's driver: h4rm0n1c's read-only capture (`stock_snapshot.sh`).

`nvdriver_580acr_one.sh` runs the program (`cuda_probe_kernel.py`: context, 64 MiB round trip, a kernel over 1,048,576 integers, every one checked) on NVIDIA's driver on the same card first; if it fails there, nothing is
changed. Under nvdriver it runs without `timeout` and is not killed.

## Stop rules

- The kernel log says STOPPED, CHANGED, REFUSED or STILL PROTECTED, or shows an Xid, an IOMMU fault, a BUG or a call trace: no second load, keep the log, power off, no further card today. A plain refusal by the ACR on
  02:00.0 (0x10 or 0x23) with the card "left as it was" is a result, not an accident; it also ends the day.
- STILL PROTECTED: mains out for a minute before NVIDIA's driver may load.
- Boot 1 fails: 02:00.0 is not tried; the method, not the card, is then in question.
- The program hangs: it is left alone for five minutes, the log is saved, then the host is powered off.

## Predictions

| # | claim | confidence |
|---|---|---|
| A1 | 83:00.0 starts, the program passes, the unload is clean | 0.85 |
| A2 | 02:00.0 passes the version check: mailbox neither 0x10 nor 0x23 (h4rm0n1c's prediction) | 0.80 |
| A3 | 02:00.0 runs the program with every result right | 0.65 |
| A4 | 02:00.0's memory region is released at unload by the linux-firmware image (h4rm0n1c expects it; dcr000 warns it may not) | 0.75 |
| A5 | no voltage register changes in any run | 0.92 |
| A6 | after the power cycle NVIDIA's driver runs the tested cards as before (test program passes, no new kernel line) | 0.97 |

## Limits

One host, one or two cards, one load each: enough for "it can", not for a rate. The IOMMU translates here (DMA-FQ) where dcr000's runs pass-through. No speed is measured: the branch runs at boot clocks.

## Build (2026-12-23, modules stamped 11:26-11:27 EST, before any load)

`make -j 8 modules uvm-bridge modeset-bridge`, kernel 7.0.0-48-generic. The branch's own checks pass for `nvidia_rs.ko` (`306068ef...`) and the UVM bridge (`9b05c83b...`). **The modeset bridge's symbol check failed** (1 of 2
CRCs); that bridge serves displays and is not loaded here. `gp100.fw`: 24 records, `e16649ac...`, byte-identical to the one `gp100-all` made on 12-06, so only the driver's use of it differs. The script
checks these hashes before it does anything. `p100snap.py` matches h4rm0n1c's posted sha256.

## Addendum 1 (2026-12-23, before any load, after a second review of the scripts)

- **Verdict by proof:** boot 1 counts as clean only if the log holds the start marker, the program printed PROBE_OK, both `rmmod` returned 0, the last `4c470317` and `4c470350` are 0, and no warning word appears (any case). The check was
  tested on one good and nine broken made-up logs. **Only CLEAN on 83:00.0 allows 02:00.0.**
- From `insmod` on, a closed terminal and Ctrl-C are ignored, so an interruption can neither kill the program nor leave the module loaded.
- The notes are printed in log order: `4c470033` follows each ACR run, so the first is the load (A2) and a later one the unload (A4). Plain `dmesg` is saved too.
- **A6 and the test program:** without root, before Mark starts anything: the program on NVIDIA's driver on 83 and 02 (boot 1), on 83 (boot 2), on 83 and 02 (boot 3), each time with a look for new kernel lines.

## Addendum 2 (2026-12-23, before any load; Mark's question: does running newer firmware burn a fuse?)

`stock_snapshot.sh` also reads the eight fuse words of all four cards with `fuse_classify.py` (BAR0 read-only, the frozen rule), after the 580 ACR has run under nvdriver. **A7: all four cards read as they did on 12-09
(83:00.0 the first pattern, 02, 03 and 82 the second), 0.97.** Reason for the confidence: .194 went to 580.178.04 on 12-01, and eight days later 83:00.0 still read version 1, although that driver carries the version-2 ACR.

## Deviation 1 (2026-12-23, 13:49 EST, after the program passed on 83:00.0, before its unload)

Boot 1: the module loaded, the ACR and the PMU firmware started (`4c470033` = 0, stages 1 to 13), and the program ended PROBE_OK with 0 wrong of 1,048,576. Then `rmmod nvidia_rs` returned 1: "DMA ownership pins nvidia_rs; unbind this
GPU before unloading". **The script lacked the documented release step** (`echo BDF > /sys/bus/pci/drivers/nvidia_rs/unbind`), so the card was never asked to let go; the verdict NOT CLEAN is right and is the script's fault. No warning word
in the log. The step is added to the script and is run on the still loaded module in the same boot (`finish`). It is the same single load and single unload as planned; the gate for 02:00.0 stays CLEAN on 83:00.0.
