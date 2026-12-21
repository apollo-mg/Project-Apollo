@dcr000 @festeraeb two more cards for the eight words, on a second host: a Z370 desktop (i7-8700K) with two Tesla P100-PCIE-16GB on NVIDIA's 580.178.04, read the same way as our four (BAR0 mapped read-only, 32-bit reads, two reads per card, no writes). Each card was classified by the rule from our 12-09 compare, unchanged.

- `0x000000` / `0x000a00`: `130000a1` / `130a1000` on both, as on our other four.

| offset | 01:00.0 | 02:00.0 |
|---|---|---|
| `0x021254` | `00000001` | `00000002` |
| `0x021258` | `00000002` | `00000005` |
| `0x0212a0` | `00000002` | `00000006` |
| `0x0212a4` | `00000002` | `00000005` |
| `0x021e88` | `00000000` | `00000001` |
| `0x021e90` | `00000000` | `00000001` |
| `0x021f00` | `00000001` | `00000000` |
| `0x021f04` | `00000000` | `00000001` |

- 01:00.0 matches our 83:00.0 (the first pattern, the card that loads ACR). 02:00.0 matches our 02, 03 and 82 (the second). Neither has a third pattern, and both reads agreed.
- Both report VBIOS `86.00.4D.00.01` and InfoROM `H400.0201.00.08`, so here too the versions are the same across the two patterns.
- The prediction for `gp100-all` on this host is that 01:00.0 comes up and 02:00.0 stops at the ACR load. We have not run it, because this box is our daily server; it is written down first so that a run can check it.
- VBIOS images: this board assigns no expansion ROM BAR, so there is no sysfs ROM to read here. A matching version string does not show that the images are the same, so we will compare the four from our other host with h4rm0n1c's vbios-lab when it is next up.

*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
