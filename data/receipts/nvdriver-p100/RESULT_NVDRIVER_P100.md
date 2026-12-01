# RESULT: nvdriver on Tesla P100 (GP100), our first test (four cards) -- it binds all four cards and brings up enough for nvidia-smi, but CUDA sees no device, telemetry is placeholder, and the host hangs on shutdown

**Protocol:** `PROTOCOL_DRAFT.md`. **Date:** 2026-12-01, .194 (4x Tesla P100-PCIE-16GB, VBIOS as shipped), Ubuntu 26.04.1,
kernel 7.0.0-44 (the stock baseline ran on -43), NVIDIA 580.178.04 server branch (upgraded from 580.173.02 and validated
the same day: KLD and M1 replay identical). **nvdriver:** github.com/QuixiAI/nvdriver `e83dd0e` (2026-12-01), Rust 1.100.0
per its `rust-toolchain.toml`, `make modules` only (no `install.sh`, no DKMS), loaded by hand for one boot.
**Records:** `raw/nvd/` (kernel log of the session, nvidia-smi output and `-q`, straces of nvidia-smi and of CUDA device
listing, the CPU-fallback KLD log), `raw/state_ab.log`, the scripts in this folder.

## What happened, in order

1. **Load with no options:** `insmod nvidia_rs.ko driver_version=580.178.04` binds no GPU. `pci_target` defaults to empty
   ("empty acquires no GPUs"), and the probe returns silently. The load still prints "GPU/CUDA unsupported", a fixed
   string. Then nvidia-smi's library found the idle cards and reloaded NVIDIA's driver onto them through `nvidia-modprobe`.
2. **`pci_target=*`** (NVIDIA's modules blocked for the boot via `/run/modprobe.d`): all four P100s bound; each logs "Rust
   PCI/DMA preparation complete; engine initialization and CUDA unavailable"; NVML fails with "GPU access blocked by the
   operating system"; no `/proc/driver/nvidia`.
3. **`pci_target=* runtime_engines=1`** (the README's recommended options): engine bring-up runs on all four (bringup notes
   `4c470001..4c470004`), and **nvidia-smi works**: four "Tesla P100" at 580.178.04, CUDA 13.0. Several RM calls are
   rejected along the way (RM_ALLOC class 0x73 status 0x56; RM_CONTROL 0x20810110, 0x20801357, 0x2080852f, 0x2080a613
   status 0x56; 0x2080014b status 0x57).
4. **Telemetry is placeholder on Pascal.** nvidia-smi: memory total 2,035,968 MiB (real 16 GB), SM clock 1,290 MHz of a
   1,530 maximum (P100 PCIe: 1,328), memory clock 877 MHz (P100 HBM2 is rated 715; 877 is V100's stock), power limit
   300 W, power draw N/A, ECC Disabled (Enabled under NVIDIA's driver). nvdriver's hwmon nodes report the same values on
   all four cards to the digit: 35.000 C, 39.5 W, 800 mV, 555 MHz GPC, 877 MHz memory. Real GPU temperature was not
   observable for the whole session; the run was made with the host's fan daemon stopped and the BMC in full-fan mode
   (the daemon would have read a placeholder or failed read and dropped the fans).
5. **CUDA sees no device.** `llama-cli --list-devices` and `llama-perplexity` report "failed to initialize CUDA: no
   CUDA-capable device is detected" and fall back to the CPU (the KLD run gave 0.000000 because it was CPU against a CPU
   base). The kernel log during CUDA init: RM_CONTROL `0x800292` status 0x56 (not supported) once per GPU, and UVM cmd
   0x4b rmStatus 0x10006. So no A/B measurement on the GPUs was possible.
6. **Idle power under nvdriver: ~420-430 W** at the wall (fans at full) against 218-226 W normally.
7. **Shutdown hangs.** A graceful poweroff with `runtime_engines` live did not complete in 90 s or in three further
   minutes (ssh down, chassis on, ~421 W). Recovered with a hard BMC power-off (`tools/s194.sh hardoff`, added for this).

## For the nvdriver developers (facts only)

Filed 2026-12-01 as **QuixiAI/nvdriver#141** (text: `ISSUE_DRAFT_NVDRIVER.md`). An earlier report, #57, had one P100
reaching first-open with a clean teardown; ours adds what is below.


GP100 / Tesla P100-PCIE-16GB (10de:15f8), x4, kernel 7.0.0-44-generic, user space 580.178.04: binds and runs the
first-open engine stages with `pci_target=* runtime_engines=1`; NVML works; CUDA init fails on RM_CONTROL 0x800292
(NOT_SUPPORTED) plus UVM 0x4b rmStatus 0x10006; FB size, clocks, power, voltage and temperature are reported as fixed
values (2,035,968 MiB; 877 MHz memory; 35 C on every card); host shutdown hangs with engines live. The empty
`pci_target` default plus the fixed "GPU/CUDA unsupported" and "engine initialization and CUDA unavailable" log lines make
the no-options load look like an architecture refusal.

## Restore

STOCK baseline (kernel -43): KLD to CPU 0.000603 / 99.059 % same top; M1 9B `NVDAB_STOCK_9B`; llama-bench 9B pp512 368.3
tg128 30.43, 27B pp512 103.1 tg128 9.84; op tests FLASH_ATTN_EXT 4373/4373, MUL_MAT f16 384/384, q8_0 122/122 (K-quant
MUL_MAT aborts in the PR 32891 test binary on sm_60 under NVIDIA's driver too -- a llama.cpp assert). Restore check on
kernel -44 after the hard power cycle (`restore_check.sh`, NVIDIA's driver, same binary): KLD 0.000603 / 99.059 % (identical to
every printed digit) and M1 9B `NVDAB_RESTORE44_9B` byte-identical to `NVDAB_STOCK_9B` on 240 of 240. The nvdriver session
and the hard power-off left no trace; the kernel change from -43 to -44 changed nothing measurable. Also seen after the
hard boot: `systemd-networkd-wait-online.service` failed (not investigated).
