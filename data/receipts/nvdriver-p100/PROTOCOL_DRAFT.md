# DRAFT protocol: nvdriver (QuixiAI, open-source Rust kernel driver) on Tesla P100, A/B against NVIDIA's driver (2026-12-01; nothing run)

**Why (Mark, 12-01):** nvdriver (github.com/QuixiAI/nvdriver, MIT, created 2026-11-27) claims drop-in parity with NVIDIA
580.178.04 and lists Pascal as "HAL + Unicorn-verified offline (untested on physical silicon)"; the authors ask for
testers. Its V100 speedup comes from a default HBM2 clock raise (877.5 -> 1,107 MHz), which is GV100-only, so on P100 the
expected outcome is parity, not speed. What we can add that their parity suites do not: tests that catch silent numeric
drift (byte-identical M1 replays, KLD against a CPU reference, backend op tests).

## Where

**.194** (BMC power control: a hang is a power-cycle away). Not .73: it is the daily server and has no BMC.
Version: nvdriver reports `driver_version` (default 580.178.04) to the user-space libraries, which refuse a mismatch.
.194 runs 580.173.02 user space. Option 1: load with `driver_version=580.173.02` (quick; their ABI was validated against
.178 user space). Option 2: update .194's NVIDIA packages to 580.178.04 first (matches their reference; .73 runs it and
replayed .194 byte for byte on 11-24), then rerun the stock baseline. Mark's call.

## Steps (root steps are Mark's; nothing is installed persistently: no install.sh, no DKMS, no blacklist)

1. **Baseline on NVIDIA's driver (me):** one fixed llama.cpp binary (mainline `33aeb17f8` + sm60 fp32 carve-out, built
   by `build_engine.sh`); M1 Qwen3.5-9B Q8_0 on one card; wikitext KLD against `stack-drift/raw/kld_base.bin` (CPU);
   `llama-bench` pp512/tg128 for the 9B (one card) and Qwen3.8-27B Q8_0 (two cards, layer split); `test-backend-ops`
   MUL_MAT and FLASH_ATTN_EXT on CUDA0; `nvidia-smi -q` clocks, ECC counters, power before and after.
2. **Build nvdriver on .194 (me, no root):** clone at a pinned commit; Rust toolchain from its `rust-toolchain.toml`
   (rustup, user-level) with the `x86_64-unknown-none` target; `make modules` only. Read the build and module source
   for anything it writes outside the tree.
3. **Swap for one session (Mark, root):** stop GPU users; `sudo systemctl stop nvidia-persistenced`;
   `sudo rmmod nvidia_uvm nvidia_drm nvidia_modeset nvidia`; `sudo insmod kernel-open/nvidia_rs.ko [driver_version=...]`;
   create device nodes if missing (`sudo nvidia-modprobe -c0 -u`); check `nvidia-smi`. Note: their `install.sh` copies the
   module into `/lib/modules` but never unloads NVIDIA's own `nvidia` module, so which driver binds after a reboot is
   unclear -- one more reason not to use it.
4. **Same tests on nvdriver (me).** Gates: M1 answers byte-identical to step 1 (240/240); KLD to the CPU equal to step 1
   to every printed digit; backend ops pass; speed within noise (no Pascal clock unlock exists).
5. **Restore (Mark):** reboot (BMC if hung). Nothing persisted, so NVIDIA's driver loads; replay one stored arm to
   confirm.

## Report

Results to Tom (butter-and-iron) and, if useful, an issue on the nvdriver repo (facts only; Mark posts).

## Done 2026-12-01: .194 upgraded to 580.178.04 and validated

Mark ran `upgrade_194_to_580.178.04.sh` (UPGRADE_OK; DKMS modules for all three kernels; 11 server-branch packages
re-held); BMC power cycle. Validation with the drift study's unpatched `33aeb17f8` build (`validate_178.sh`): KLD against
the CPU base 0.006451, same top 94.588 % (the 11-24 figures to every printed digit); M1 Qwen3.5-9B on one card
(`DR_N194V178_1`) gives the same answer text as `DR_N194_1` (580.173.02) on 240 of 240. The driver update changed nothing
measurable. Records: `raw/state_validate.log`, `raw/kld_178.log`, `quant-abstention/raw/main_DR_N194V178_1.jsonl`.
