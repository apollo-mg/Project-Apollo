# RESULT: all four of .194's P100s run CUDA under nvdriver with the 580.178.04 ACR, the three that refuse the older one included

2026-12-23, 13:47-14:10 EST. Mark at the keyboard for every root command. Preregistered in `PREREG_580ACR.md` (one deviation, two addenda, all before the step they concern). Code: `dcr000/nvdriver` `gp100-cuda-580` @ `d86decdd`,
unmodified; `gp100.fw` 24 records (`e16649ac...`); `runtime_engines=1 driver_version=580.178.04 gp100_signed_gr=1 pci_target=<card>`. Host: 2x Xeon E5-2650 v3, kernel 7.0.0-48-generic, IOMMU translated (DMA-FQ), four Tesla P100-PCIE-16GB,
VBIOS `86.00.4D.00.01`. One card, one load, one program, one unload per cold boot; full power-off in between. Logs: `raw/a5/`.

| card | fuse `0x021254` | linux-firmware ACR (12-06) | **580 ACR load** (`4c470033`) | program | **unload, linux-firmware image** (`4c470033`, `4c470317`) | `4c470350` | verdict |
|---|---|---|---|---|---|---|---|
| 83:00.0 | 1 | accepted | **0** | 0 of 1,048,576 wrong | 0, 0 | 0 | CLEAN |
| 02:00.0 | 2 | refused, 0x10 | **0** | 0 of 1,048,576 wrong | 0, 0 | 0 | CLEAN |
| 03:00.0 | 2 | refused, 0x10 | **0** | 0 of 1,048,576 wrong | 0, 0 | 0 | CLEAN |
| 82:00.0 | 2 | refused, 0x10 | **0** | 0 of 1,048,576 wrong | 0, 0 | 0 | CLEAN |

The program: context, a 64 MiB round trip compared byte for byte, a kernel over 1,048,576 integers with every result checked; about 5 s in all, ended by itself. Bring-up stages 1 to 13 in the same order on all four; protected region 1 reads the same before the
load and after the unload; no `4c47037c` (voltage changed), Xid, IOMMU fault or call trace. After each power cycle NVIDIA's driver ran the card with the same program and no new kernel line.

| prediction | result |
|---|---|
| A1 83 starts, passes, unloads cleanly (0.85) | **holds** (after Deviation 1: my script lacked the unbind before `rmmod`) |
| A2 02 passes the version check, neither 0x10 nor 0x23 (0.80; h4rm0n1c's) | **holds**, and on 03 and 82 |
| A3 02 runs the program, every result right (0.65) | **holds**, and on 03 and 82 |
| A4 the region is released by the linux-firmware unload image (0.75) | **holds** on all four |
| A5 no voltage register changes (0.92) | **holds** |
| A6 NVIDIA's driver runs the cards as before afterwards (0.97) | **holds** |
| A7 the fuse words are as on 12-09 (0.97) | **holds:** 1 on 83, 2 on the others |

## Reading

- **The three cards were refusing one firmware image, not nvdriver.** h4rm0n1c predicted it from the images alone (#1649): the linux-firmware ACR carries version 1, the 580.178.04 one version 2, and the cards' fuse reads 2.
- **Running the newer ACR did not raise the fuse of the version 1 card.** It had also run NVIDIA's 580.178.04 since 12-01 and read 1 on 12-09. That speaks against updates in the field as the origin of the difference; it does not show when the fuse was set.
- 11 of the 18 cards posted on #141 with all eight words carry the second pattern, so this decides whether most of the `.4D` boards seen there can start.

## Limits

One host, one load per card, one short program: "it can", not a rate. No model was run, no speed measured (boot clocks), no two cards together, no killed program. dcr000's warning about a refused unload stands for boards not tested.

## h4rm0n1c's read-only capture (same day, a fresh boot on NVIDIA's driver, `stock_snapshot.sh`)

`raw/snap/p100-one.json`, `p100-idle.json`, `p100-load.json` (`p100snap.py`, sha256 `a9e0b45a...`). No new kernel line after one card, four cards or the load. Load: `llama-bench`, Qwen3.5-9B Q8_0, layer split over the four cards, busy from about
22 to 45 s; 107 to 119 W at most per card, 150 W limit, application clock 1,063 MHz, HBM 715 MHz.
