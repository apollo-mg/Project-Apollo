@dcr000 -- `gp100-all` at `97834896` on our four Tesla P100-PCIE-16GB. One card of four comes up; on that card CUDA matches NVIDIA's driver exactly. The other three stop at the same secure-boot step with identical values.

**Host:** 2x Xeon E5-2650 v3, all four cards at PCIe 3.0 x16 (02:00.0 and 03:00.0 on socket 0, 82:00.0 and 83:00.0 on socket 1), VBIOS 86.00.4D.00.01 on all four, kernel 7.0.0-44-generic, user space 580.178.04. Intel IOMMU on with translated domains (DMA-FQ), not pass-through.

**Load (warm path, one boot):** NVIDIA's driver bound at boot with persistenced running; both stopped and unloaded. `gp100.fw` from the branch's extractor (24 records), FECS/GPCCS/ACR from Ubuntu's linux-firmware `nvidia/gp100/`. `insmod nvidia_rs.ko 'pci_target=*' runtime_engines=1 driver_version=580.178.04 gp100_pmu_rtos=0`, both bridges, `tools/bind_dev_nodes.sh --bind`.

**Three cards stop at one step.** The first nvidia-smi brings the cards up one at a time in bus order. 02:00.0, 03:00.0 and 82:00.0 each try twice per open and stop at the same place on every open, with identical values on all three:

```
4c470310 1, 2, 3
4c470033 00000010        (83:00.0 reads 00000000 here and goes on to 4c470002 3)
4c470311 00000004
4c470312 fffffffb
4c470320..4c47032d  10 10 0 3002 00fffe02 3 10080006 10 3000 10 3000 0 5fecf1f1 81
4c470331 00000009
4c470332 fffffffb
```

- The first 53 bring-up notes are identical on 02:00.0, 03:00.0 and the working 83:00.0, so two of the failing cards match the working one exactly up to this step. 82:00.0 differs in three words: `4c4700e0 00ff7620` (others `00ff76a0`), `4c4700e1 00ffbfe0` (others `00ff6fb0`), `4c4700b7 00ff6fb0` (others `00ff6fa0`).
- It is not the floorsweeping: after `4c470330 8`, 82:00.0 has the same per-GPC words as 83:00.0 (`4c4700b2..b7` and `4c470336..33b` in that block) and still fails.
- It is not the VBIOS: all four cards have the same version.
- 83:00.0 was brought up last.
- Nothing in the kernel log: no DMAR fault, Xid, oops or call trace.

**CUDA.**
- With all four nodes bound system-wide, `cuInit` returns 101 after about 12 s for every device. Setting `CUDA_VISIBLE_DEVICES` to an index or a UUID does not change that.
- Through `tools/rmapi_namespace_launcher.py` with only 83:00.0 presented, CUDA works, but only when the card is presented as `/dev/nvidia3`, its Device Minor. Presented as `/dev/nvidia0`, `cuInit` returns 100 at once.

On 83:00.0 at boot clocks, with the same llama.cpp binary as our stock references (`33aeb17f8` plus an sm_60 fp32 carve-out), Qwen3.5-9B Q8_0 on one card:

| | NVIDIA's driver, same card | gp100-all |
|---|---|---|
| CUDA probe: context, 64 MiB round trip, memset readback | -- | byte-identical |
| llama-bench pp512 / tg128 (t/s) | 369.84 / 30.52 | 86.57 / 9.18 |
| KLD vs a CPU reference (wikitext, 10 x 512) | 0.000603 / 99.059 % same top | 0.000603 / 99.059 % same top |
| 240-question answer replay (greedy) | baseline | 240 / 240 identical text |

A graceful poweroff with the module loaded, after the three failed bring-ups, finished in about 15 s. After the power cycle, NVIDIA's driver gave the same KLD and 240 / 240 again on cards 0 and 3.

We can run a debug build or read registers on one of the failing cards. Two thoughts:
- These cards are on a host with a translating IOMMU, unlike your pass-through hosts. No fault was logged, so that is a guess.
- A cold start is the other untested path here.

---
*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
