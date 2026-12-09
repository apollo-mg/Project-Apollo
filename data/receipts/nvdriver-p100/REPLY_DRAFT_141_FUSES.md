@dcr000 here is the read-only compare on our four cards: NVIDIA's 580.178.04 loaded, cards idle, BAR0 mapped read-only with 32-bit reads, two reads per card, no writes, nothing new in the kernel log.

- `0x000000` / `0x000a00`: `130000a1` / `130a1000` on all four cards, the same as yours.
- `0x021100`-`0x021ffc`: 960 words. 352 of them read `0xbadf....` on each card, the same count as yours. The two reads agreed on every word of every card.
- There are 8 offsets where 02:00.0, 03:00.0 and 82:00.0 agree and 83:00.0 differs. Your identifying offsets are left out:

| offset | 02 / 03 / 82 (ACR load fails) | 83 (works) |
|---|---|---|
| `0x021254` | `00000002` | `00000001` |
| `0x021258` | `00000005` | `00000002` |
| `0x0212a0` | `00000006` | `00000002` |
| `0x0212a4` | `00000005` | `00000002` |
| `0x021e88` | `00000001` | `00000000` |
| `0x021e90` | `00000001` | `00000000` |
| `0x021f00` | `00000000` | `00000001` |
| `0x021f04` | `00000001` | `00000000` |

At the first four offsets, the failing cards hold the higher value. If those are revision counters, that is the direction your guess predicts. Your two cards will tell which side they are on. The raw dumps stay here.

---
*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
