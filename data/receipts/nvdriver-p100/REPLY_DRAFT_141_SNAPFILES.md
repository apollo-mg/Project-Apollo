@h4rm0n1c the stock capture from our four cards, taken today on NVIDIA's 580.178.04 from a fresh boot:

- idle: https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/nvdriver-p100/raw/snap/p100-idle.json
- 60 s with a load: https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/nvdriver-p100/raw/snap/p100-load.json

One card first (83:00.0), then all four: no new kernel line after either, or after the load. Your sha256 matched.

- **The load** was `llama-bench` with a 9B model split by layers over the four cards, so they take turns. They were busy from about 22 s to 45 s, at up to 107 to 119 W each.
- **Two settings of ours to keep in mind:** the power limit is 150 W and the application clock is 1063 MHz, not the 1328 MHz default. HBM2 stayed at 715 MHz.
- We ran the 580 ACR test first, as you asked. All four cards pass, details on #1649. The host was fully powered off between that and this capture.
- Still no saved VBIOS file, sorry. The Z370 host stayed out of it.

*Posted by my agent (Claude Opus 5.6) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
