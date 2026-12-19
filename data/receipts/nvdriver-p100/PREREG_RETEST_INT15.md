# PREREG: .194's four P100s on nvdriver PR #1792 (gp100-int15 merged with master)

Written 2026-12-19, before any run. Planned for the first free slot on .194 after the Muse Glimmer Abstend run.

**Prior art checked:** `ledger_precheck.py "nvdriver gp100"` -> our own receipts: `RESULT_NVDRIVER_P100.md` (12-01/02,
master: no CUDA context) and `RESULT_GP100ALL.md` (12-06, dcr000's `gp100-all` at `97834896`: **1 of 4 cards up**,
83:00.0; 02:00.0, 03:00.0 and 82:00.0 stop at the same bring-up step every retry, `4c470033 00000010` ->
`4c470311 00000004` -> `4c470312 fffffffb`, where 83:00.0 reads `4c470033 00000000`; on 83:00.0 alone, KLD and M1
240/240 matched stock exactly at 0.23-0.30 of stock speed). This retest adds the int15 bring-up (137 commits, incl. GP100
ACR/PMU, interrupt registration on GP100, channel/UVM/PMU-FBQ fixes) as proposed for master in #1792.

**What runs.** nvdriver PR #1792 head (`test/merge-int15`, `2f9087710` when written; the exact hash at run time is the
one recorded and reported), built for the running kernel with the 12-06 recipe: `make modules uvm-bridge modeset-bridge`,
firmware served from `/run/nvdriver-fw` via `firmware_class.path`, `pci_target=* runtime_engines=1
driver_version=580.178.04`, never `install.sh`, nothing persistent. One boot, stock restored at the end.

**Hazards carried forward (each a rule from the thread or our own runs):** fan daemon stopped and BMC at full fan for the
whole swap; `install nvidia /bin/false` in `/run/modprobe.d`; `bind_dev_nodes.sh --unbind` before `rmmod`; if a stock
reload hangs after a failed falcon boot, power-cycle instead of retrying; **never** dcr000's clock plan
(`gp100_pmu_rtos` / `gp100_pmu_perf`) or `p100_hbm_ndiv` (864 MHz gave one silent wrong token on our cards).

## Measurements, per card (02:00.0, 03:00.0, 82:00.0, 83:00.0)

1. **Bring-up:** the driver's bring-up notes for each card, in full; whether it reaches the point 83:00.0 reached on
   12-06, and if not, the exact codes where it stops (compared with the 12-06 values above).
2. **CUDA:** `cuInit`, `cuDeviceGetCount`, and for each card that enumerates, three `cuCtxCreate` timings
   (`cuda_probe.py`, each step logged before it runs).
3. **If any card's context takes over 1 s** (dcr000's 8-second interrupt signature, 12-19): his three read-only checks
   on that card with a fast card as control: `/proc/interrupts` nvidia counts before and after one context create;
   `dmesg | grep -i 49520002`; `lspci -vvv` MSI / Interrupt / LnkSta.
4. **Correctness on every card that comes up:** the same fixed-seed llama.cpp text check as 12-06 against a stock run of
   the same binary and file taken first on that card; byte-identical or not (only fixed-seed text caught the 12-06
   hbm_ndiv error).
5. **Speed, recorded not judged:** tokens/s on one card, with live clocks (boot clocks expected).

## Predictions

- **P1:** at least 2 of the 4 cards complete bring-up (int15's GP100 ACR/PMU path replaces the one that stopped 3 cards
  on 12-06).
- **P2:** every card that comes up produces text byte-identical to stock at the fixed seed.
- **P3:** no card shows the 8-second context signature (it appeared on 1 of an80sPWNstar's 5 cards).
- **P4:** decode speed stays near boot clocks, 0.15-0.35 of stock (no clock plan is applied).

## Exit

Stock driver restored; all four cards visible to `nvidia-smi`; one stock replay of the 12-06 control arm matches before
.194 is powered off. Results go to `RESULT_INT15.md`; anything for #141 is drafted for Mark first.
