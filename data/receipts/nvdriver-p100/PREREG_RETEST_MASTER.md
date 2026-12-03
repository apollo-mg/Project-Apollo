# PREREG: nvdriver retest on 4x Tesla P100 at master `846728b` (2026-12-02, written before the swap)

**Why:** our report (QuixiAI/nvdriver#141, run at `e83dd0e`) drew two answers. The maintainer says `0658135` ("Wave 7B:
Pre-GSP Maxwell & Pascal full parity (#141, #81, #84)") fixes the temperature decode, replaces the blocking teardown with
a bounded one, and brings Pascal to parity, and asks for a retest on master. Selten23, testing one P100 and one P104 on
fork builds, reports `cuInit` and `cuDeviceGet` succeeding but CUDA context creation failing (801, or no return in 30 s),
and asks whether unmodified master reaches the same stage on our cards.

**Prior art checked:** `ledger_precheck.py "nvdriver P100 open driver CUDA context"` -> our own `RESULT_NVDRIVER_P100.md`
(`e83dd0e`: nvidia-smi only, CUDA no device, placeholder telemetry, shutdown hang). This adds: the same host and checks
on code 400+ commits later that claims fixes for each finding.

## What runs

- **Code:** QuixiAI/nvdriver `846728b` (master at 2026-12-02 18:55 PST), unmodified. `make modules uvm-bridge
  modeset-bridge` as `install.sh` builds by default. Not `install.sh` itself (it writes `/etc/modprobe.d` and udev rules).
- **Firmware:** master requests `nvidia-rs/580.178.04/gp100.fw` at bring-up (`adapter_start.rs`); `install.sh` extracts it
  from NVIDIA's `nv-kernel.o_binary`. We extract it the same way (`tools/extract_gv100_firmware.py --family gp100`) into
  `/run/nvdriver-fw/` and point `firmware_class.path` there for this boot only (both reset at reboot).
- **Load (Mark, root):** the 12-01 swap (fan daemon stopped, BMC full fan, NVIDIA modules blocked via `/run/modprobe.d`),
  then `insmod nvidia_rs.ko 'pci_target=*' runtime_engines=1 driver_version=580.178.04`, then the two bridges
  (best effort, as `install.sh`), then `tools/bind_dev_nodes.sh --bind`.
- **Host:** .194, kernel 7.0.0-44, NVIDIA 580.178.04 user space, same as 12-01. Stock reference = 12-01 baseline and the
  restore check (`NVDAB_STOCK_9B`, KLD 0.000603 / 99.059 %).

## Checks and predictions (probabilities are mine, written now)

| # | check | prediction |
|---|---|---|
| R1 | nvidia-smi lists four P100s | holds (0.85) |
| R2 | temperatures are real: they differ between cards, change over 10 minutes, and stock idle (32-38 C just before the swap) is in range; FB total reads 16 GB | holds (0.6) |
| R3 | CUDA enumerates: `cuInit` = 0 and `cuDeviceGetCount` = 4 (ctypes probe on `libcuda.so.1`, each step logged before it runs, 60 s timeout) | holds (0.6) |
| R4 | CUDA context: `cuDevicePrimaryCtxRetain` + `cuCtxSetCurrent` return 0, and a 64 MiB host->device->host copy round-trips byte-identical | fails (0.2 that it holds) |
| R5 | if R4 holds: M1 Qwen3.5-9B Q8_0 on one card byte-identical to `NVDAB_STOCK_9B` (240/240) and KLD to the CPU base equal to 0.000603 / 99.059 % | holds given R4 (0.5) |
| R6 | graceful poweroff (BMC soft-off) completes within 3 minutes | holds (0.5) |

No test is run on the GPUs beyond these. The BMC has no GPU temperature sensors (checked 2026-12-02: CPU, PCH, system,
VRM and DIMM only), so R2 rests on the cards' own readings against the stock reading just before the swap.

**Restore:** reboot (BMC hard-off if R6 fails), then `restore_check.sh` (KLD + M1 9B on NVIDIA's driver, same binary).
**Report:** facts only, a reply on #141 drafted for Mark's OK.
