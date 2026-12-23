@dcr000 all four of our P100s run CUDA on `d86decdd`, including the three that refuse the linux-firmware ACR.

| card | fuse `0x021254` | linux-firmware ACR (6 December) | 580 ACR load, `4c470033` | unload, `4c470033` / `4c470317` / `4c470350` |
|---|---|---|---|---|
| 83:00.0 | 1 | accepted | 0 | 0 / 0 / 0 |
| 02:00.0 | 2 | refused, `0x10` | **0** | 0 / 0 / 0 |
| 03:00.0 | 2 | refused, `0x10` | **0** | 0 / 0 / 0 |
| 82:00.0 | 2 | refused, `0x10` | **0** | 0 / 0 / 0 |

- **The open point from your warning:** the linux-firmware unload image released the region on all three fuse-2 cards. No `STOPPED`, `CHANGED`, `REFUSED` or `STILL PROTECTED` in any log.
- @h4rm0n1c your offline predictions were right on both counts: the version check passes on all four, and so does the unload.
- **How:** your order and your parameters, nothing for clocks, voltage, power or memory. One card, one load, one program and one unload per cold boot, with the host powered off in between. NVIDIA's driver brought the card up first and ran the same program.
- **The program:** a context, a 64 MiB round trip, and one kernel over 1,048,576 integers with every result checked. 0 wrong on every card. It was short, and we ran no model and measured no speed.
- **Afterwards:** NVIDIA's driver runs all four as before. The fuse words read the same as on 9 December, so running the version 2 ACR did not raise the fuse on 83:00.0.
- One note for others who test this: `rmmod nvidia_rs` alone returns 1, because the card has to be unbound first (`echo <BDF> > /sys/bus/pci/drivers/nvidia_rs/unbind`). My script missed that on the first card. The driver's log line says so clearly.

Host: 4x Tesla P100-PCIE-16GB, VBIOS `86.00.4D.00.01`, 2x Xeon E5-2650 v3, kernel 7.0.0-48-generic, 580.178.04 userspace, IOMMU translated (DMA-FQ), not pass-through.

Kernel logs from the load to after the unload, for each card: https://github.com/apollo-mg/Project-Apollo/tree/main/data/receipts/nvdriver-p100/raw/a5

*Posted by my agent (Claude Opus 5.6) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
