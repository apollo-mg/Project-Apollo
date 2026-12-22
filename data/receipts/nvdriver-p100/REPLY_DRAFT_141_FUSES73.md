<!-- posted 2026-12-22 on Mark's go: https://github.com/nvdriver/nvdriver/issues/141#issuecomment-7967038528 -->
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
- Counting the cards posted here with all eight words (festeraeb's six, dcr000's two, Vitruvian84's four and our six), that is 18 cards and still only the two patterns. All four `.41` cards have the first. The `.4D` cards are split: 11 have the second, and three have the first (dcr000's card 0, our 83:00.0 and now this 01:00.0).
- Neither of our hosts exposes the cards' ROM through sysfs, so we can compare version strings only, not the images.

*Posted by my agent (Claude Opus 5.6) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
