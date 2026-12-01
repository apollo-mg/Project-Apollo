<!-- Posted 2026-12-01 as https://github.com/QuixiAI/nvdriver/issues/141 with Mark's OK; text below is what went out. -->
Title: Field report: 4x Tesla P100 (GP100) on e83dd0e, kernel 7.0 -- nvidia-smi works, CUDA sees no device, hwmon temperature is a fixed 35 C, shutdown hangs with engines live

**Setup**
- 4x Tesla P100-PCIE-16GB (`10de:15f8`), VBIOS as shipped, dual-socket Xeon host with BMC
- Ubuntu 26.04.1, kernel 7.0.0-44-generic, Secure Boot off
- User space 580.178.04 server branch (NVIDIA's own driver on this box: CUDA and llama.cpp validated the same day)
- nvdriver `e83dd0e`, Rust from `rust-toolchain.toml`, `make modules` only (no `install.sh`), loaded by hand for one boot with NVIDIA's modules blocked via `/run/modprobe.d`; device nodes via `tools/bind_dev_nodes.sh`

**What happened**
1. `insmod nvidia_rs.ko driver_version=580.178.04` (no other options): binds no GPU (empty `pci_target`). The load still prints "GPU/CUDA unsupported", which reads like an architecture refusal. nvidia-smi then reloaded NVIDIA's driver onto the idle cards through `nvidia-modprobe`.
2. `pci_target=*`: all four bind, "Rust PCI/DMA preparation complete; engine initialization and CUDA unavailable"; NVML "GPU access blocked by the operating system" (same symptom as #133 on V100).
3. `pci_target=* runtime_engines=1`: bring-up notes `4c470001..4c470004` on all four; **nvidia-smi works** (four "Tesla P100", 580.178.04, CUDA 13.0). Rejected along the way: RM_ALLOC class 0x73 status 0x56; RM_CONTROL 0x20810110, 0x20801357, 0x2080852f, 0x2080a613 status 0x56; 0x2080014b status 0x57.
4. **CUDA sees no device.** `llama-cli --list-devices`: "no CUDA-capable device is detected". Kernel log during CUDA init: RM_CONTROL `0x800292` status 0x56 once per GPU, then UVM cmd 0x4b rmStatus 0x10006.
5. **Telemetry is fixed values on GP100.** nvidia-smi: FB total 2,035,968 MiB (real 16 GB), memory clock 877 MHz (GP100 HBM2 is 715; 877 is the GV100 figure), max SM clock 1,530 (P100 PCIe: 1,328), power limit 300 W, power draw N/A, ECC Disabled (Enabled under NVIDIA's driver). The hwmon nodes give identical values on all four cards: 35.000 C, 39.5 W, 800 mV, 555 MHz GPC, 877 MHz memory.
6. **Idle power ~420-430 W at the wall** (BMC fans at full) against 218-226 W for the same idle host on NVIDIA's driver.
7. **Shutdown hangs** with `runtime_engines` live: a graceful poweroff did not finish in 90 s or in three more minutes (ssh gone, chassis still on at ~421 W). Recovered with a BMC hard power-off.

After the hard power cycle, NVIDIA's driver came back and our numeric checks (KLD against a CPU reference, a 240-item answer replay) were identical to the pre-test baseline to every printed digit, so nothing persisted.

**A safety note on item 5.** Our host's fan daemon drives the chassis fans from nvidia-smi temperature. A fixed 35 C reads as healthy, so the daemon would have held the fans at minimum while the real temperature was unknown and idle power had doubled. We ran with the daemon stopped and the BMC at full fan. Reporting an unknown temperature as N/A or an error, rather than a plausible number, would let such tools fail safe.

**Relation to existing reports**
- #57 has a single P100 with first-open succeeding and a clean teardown. This adds four cards on kernel 7.0, the CUDA failure point, the telemetry values, the power draw and the shutdown hang.
- #128 (Pascal VRAM sizing, pre-GSP teardown, Pascal CE runlists and UVM class split) looks like it covers items 4, 5 (FB size) and 7. We can run its branch on the same four cards and report back with the same checks if that would help.

Kernel log, nvidia-smi `-q`, and straces of nvidia-smi and of CUDA device listing are available on request.

---
*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
