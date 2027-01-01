# P100 registers at idle and six load points, two cards (for h4rm0n1c's vbios-lab)

2027-01-01, .73, two Tesla P100-PCIE-16GB, NVIDIA driver 580.178.04, VBIOS 86.00.4D.00.01 on both, memory 715 MHz, 150 W limit, P0 throughout. Script `p100_points.py` (registers only read; 5 samples per point, 25 s after each clock change; load: one llama-bench per card,
Qwen3.5-9B Q8_0, text generation). Every value with its own nvidia-smi reading before and after: `p100_points_2027-01-01.csv` and `.json`. Application clock 1328 before and after on both cards, no new driver lines in the kernel log.
0x0202f4 and 0x0202f8 were not read. Means of 5 samples, card 0 / card 1:

| point | nvidia-smi clock, MHz | board power, W | temp, C | 0x132a58 bits 4-15, times 12.656 | 0x02034c | 0x0202e8 low byte | 0x020330 / 1000 |
|---|---|---|---|---|---|---|---|
| idle | 405 / 405 | 25.3 / 25.2 | 29 / 32 | 405 / 405 | 66.0 / 64.0 | 82.0 / 81.0 | 4.4 / 5.5 |
| 544 | 544 / 544 | 80.1 / 80.1 | 37 / 40 | 544 / 544 | 65.0 / 64.0 | 81.0 / 81.0 | 47.6 / 49.5 |
| 810 | 810 / 810 | 98.4 / 99.3 | 39 / 42 | 813 / 823 | 65.6 / 65.0 | 81.6 / 81.0 | 63.7 / 65.6 |
| 1063, cool | 1063 / 1063 | 114.9 / 115.3 | 38 / 40 | 1073 / 1076 | 67.8 / 66.0 | 82.8 / 82.0 | 76.4 / 78.1 |
| 1063, warm | 1063 / 1063 | 117.7 / 115.8 | 44 / 47 | 1076 / 1076 | 67.0 / 66.0 | 83.0 / 82.0 | 77.9 / 79.5 |
| 1189 | 1189 / 1189 | 135.7 / 134.8 | 44 / 46 | 1202 / 1202 | 74.0 / 73.0 | 88.0 / 87.0 | 88.6 / 89.4 |
| 1328 asked | 1279 / 1269 | 149.5 / 148.2 | 46 / 49 | 1283 / 1268 | 78.6 / 76.8 | 91.6 / 90.0 | 96.7 / 96.2 |

What the numbers show:

- **0x132a58 follows the graphics clock.** Bits 4 to 15 count steps of 12.656 MHz: exact at idle and 544, up to one step above nvidia-smi under load from 810 on.
- **0x136258, 0x136458 and 0x136e58 are other clocks with a floor.** In the same steps they stay at 772, 772 and 835 at idle and 544, and rise with the graphics clock from 810 on.
- **0x02034c and 0x0202e8 move together** and hardly change up to 1063, then climb at 1189 and 1328. 0x0202ec always reads the same as 0x0202e8.
- **0x020330 rises with board power.** If it is milliwatts (a guess from the size), it is 0.59 to 0.69 of the board's power under load. 0x020334 is similar but noisier, with samples near zero.
- **1328 is not reached at 150 W under this load:** 1252 to 1303 MHz, throttle reason 0x4 (power cap).
- **The two cards differ in two registers,** with the same VBIOS version: 0x10e5c0 reads 0 on card 0 and 2 on card 1 (read once, idle), 0x13212c reads 01000004 and 00014010 at every point. h4rm0n1c takes 0x10e5c0 for the memory timing row; not checked here.
  The same two cards also fall on different sides of the fuse-word split (card 0 is 01:00.0, FIRST; card 1 is 02:00.0, SECOND; INDEX, "split one each way on the eight .194 fuse words"). Two cards, so this may be chance; .194's four would tell.
- Constant at all points: 0x020340, 0x020344, 0x020348, 0x00e118, 0x00e11c, 0x00e120, 0x020050, 0x020154, 0x020158, 0x132128.

Names and units above are read off the pattern, not from documentation. nvidia-smi and the registers are read moments apart.
