# PREREG: dcr000's `gp100-all` branch of nvdriver on .194's four Tesla P100s -- does CUDA run, and are the numbers the same as NVIDIA's driver? (2026-12-06, written before the swap)

**Why:** on 2026-12-02 master `846728b` stopped at CUDA context creation on these cards (801 at RM_CONTROL 0xd01,
`RESULT_NVDRIVER_P100.md`). Since then dcr000 posted a GP100 branch on #141 (`dcr000/nvdriver` `gp100-all`, on top of the
#411 runtime stack: gm200-style secure boot on the PMU, FECS/GPCCS from linux-firmware) with CUDA, a compute kernel and
llama.cpp output identical to NVIDIA's driver on two P100s; an80sPWNstar (five P100s) and phamid (one SXM2) confirmed
CUDA. Speed is the cards' boot clocks (no clock control without dcr000's per-card plan). Mark offered .194 (12-06).

**Prior art checked:** `ledger_precheck.py "nvdriver P100 open driver CUDA context"` -> our `RESULT_NVDRIVER_P100.md`
(`e83dd0e` and `846728b`). **What this adds:** a third host and four more cards on the branch, with a numerical check
(KLD against a CPU reference and a 240-answer replay) that the thread's reports (text match on one prompt, pattern tests)
do not have.

## What runs

- **Code:** `dcr000/nvdriver` `gp100-all` at `97834896` (2026-12-05 20:57 UTC), unmodified, in a git worktree on .194.
  `make modules uvm-bridge modeset-bridge`. Not `install.sh`.
- **Firmware:** `gp100.fw` extracted by the branch's `tools/extract_gv100_firmware.py --family gp100` from NVIDIA's
  580.178.04 object (24 records, sha256 `e16649ac...`), served from `/run/nvdriver-fw` via `firmware_class.path` (this
  boot only); FECS/GPCCS/ACR from Ubuntu's linux-firmware `nvidia/gp100/` (already on .194).
- **Load (Mark, root, one script):** fan daemon stopped and BMC full fan for the session; NVIDIA's modules blocked via
  `/run/modprobe.d` and unloaded; `insmod nvidia_rs.ko 'pci_target=*' runtime_engines=1 driver_version=580.178.04
  gp100_pmu_rtos=0`; the two bridges (best effort); `tools/bind_dev_nodes.sh --bind`. Warm path: NVIDIA's driver
  initialised the cards at boot. `gp100_pmu_rtos=0` sets all four clock-plan switches to 0 (the branch's "auto" would
  also leave our cards at boot clocks, since they have no plan file; this makes it explicit). `p100_hbm_ndiv` stays at
  its default 0 (no memory overclock). Every other parameter at the commit's default.
- **Tests (as mark):** `cuda_probe.py` on each card; then on card 0 only, with the same patched llama.cpp binary as the
  stock baseline (`33aeb17f8` + sm60 fp32 carve-out): `llama-bench` 9B Q8_0 pp512/tg128, KLD of Qwen3.5-9B Q8_0 against
  `~/drift/kld_base.bin` (10 chunks of 512), and M1 thinking off greedy through `llama-server` (arm `NVDAB_GP100ALL_9B`).
  Clocks and temperatures from the driver's hwmon files before and after.
- **Stock reference:** `NVDAB_STOCK_9B` and its two restore replays (240/240 each); KLD 0.000603 / same top 99.059 %;
  `bench9_STOCK.md` pp512 368.3, tg128 30.43 t/s.

## Checks and predictions (probabilities mine, written now)

| # | check | prediction |
|---|---|---|
| G1 | nvidia-smi lists four P100s with 16 GB each | holds (0.85) |
| G2 | CUDA context and a 64 MiB host->device->host copy, byte-identical, on all four cards | holds (0.7) |
| G3 | KLD to the CPU base on card 0 is exactly the stock value, 0.000603 / 99.059 % | holds given G2 (0.75) |
| G4 | M1 answer text on card 0 identical to `NVDAB_STOCK_9B` on 240 of 240 | holds given G2 (0.7) |
| G5 | speed at boot clocks: tg128 between 0.15 and 0.40 of stock (4.6 to 12.2 t/s) | holds given G2 (0.6) |
| G6 | no Xid, fault or call-trace line in dmesg from load to the end of the tests | holds (0.55) |
| G7 | graceful poweroff (BMC soft-off) completes within 3 minutes | holds (0.6) |

**Restore:** power cycle (BMC hard-off if G7 fails), then the restore check (KLD + M1 9B on NVIDIA's driver, same binary)
must match the stock reference. **Report:** facts only; a reply on #141 drafted for Mark's OK.
