<!-- Posted 2026-12-02 as https://github.com/QuixiAI/nvdriver/issues/141#issuecomment-7367096733 with Mark's OK; text below is what went out. -->
@ehartford @Selten23 -- retested on the same four Tesla P100-PCIE-16GB at master `846728b`, unmodified. Kernel 7.0.0-44-generic, user space 580.178.04.

**How it was loaded (one boot, no `install.sh`):** `make modules uvm-bridge modeset-bridge`; `gp100.fw` extracted with `tools/extract_gv100_firmware.py --family gp100` and served through `firmware_class.path`; `insmod nvidia_rs.ko 'pci_target=*' runtime_engines=1 driver_version=580.178.04`, then both bridges as `install.sh` loads them, then `tools/bind_dev_nodes.sh --bind`.

**Fixed since `e83dd0e`**
- FB size reads 16384 MiB per card (was 2,035,968 MiB).
- Temperature is per card and tracks NVIDIA's driver: 35/33/31/30 C under nvdriver against 36/33/31/30 C on NVIDIA's driver just before the swap. Over 10 minutes it rose 1-2 C on each card. hwmon `temp1_input` agrees with nvidia-smi.
- Shutdown: a graceful poweroff with engines live completed in under 20 s. At `e83dd0e` it hung.
- The firmware pack loads: `NOTE_LEGACY_FW` = 10 records on all four cards.

**Still open**
- CUDA: `cuInit` = 0 and `cuDeviceGetCount` = 4 (each 15.73 GiB, cc 6.0), but `cuDevicePrimaryCtxRetain` returns 801 within 0.1 s, on card 0 and on card 3. The kernel log at that moment shows UVM cmd 0x4b rmStatus 0x10006, then RM_CONTROL `0xd01` status 0x56. That is the stop Selten23 reported at `3adcd77`, so unmodified master does not yet reach the `776f029` stage.
- Some telemetry is still placeholder:
  - `power.draw` is N/A.
  - `utilization.gpu` reads 99 % on idle cards.
  - Application and max clocks show V100-SXM2 values: 1290 / 1530 MHz graphics and 877 MHz memory.
  - The current memory clock reads 1431 MHz; NVIDIA's driver reports 715 MHz on these cards.
- nvidia-smi reports P0 at 1189 MHz SM on idle cards (NVIDIA's driver: 405 MHz). Wall power at idle is 430-437 W, against 218-226 W on NVIDIA's driver, the same as at `e83dd0e`.
- Rejected during nvidia-smi and CUDA init:
  - RM_ALLOC class 0xc639, 0xc640 and 0x73 (status 0x56)
  - RM_CONTROL 0x20810110, 0x20801357, 0x2080852f and 0x2080a613 (status 0x56)
  - RM_CONTROL 0x2080014b (status 0x57)

After a reboot, NVIDIA's driver came back with nothing left over: KLD against a CPU reference and a 240-item answer replay on one card were identical to the pre-test baseline (KLD 0.000603, 240 of 240 answers).

We can run #344 or a later master on the same four cards with the same checks.

---
*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
