# The numbers behind the token flight (2026-12-26): what a small model weighed at every word of five answers

An illustration, not a benchmark: five questions written for it, one greedy answer each, no prediction made beforehand. None of them is in the Abstend test. Shown at abstend.com/how-it-works.html (four of the five; the Istanbul and Ankara one is left out).

**Setup:** `Dory2.0-4B-Q8_0.gguf` (NVIDIA, sha256 `135dc9612a8ec0cc...`) as it ships (4 loops), llama.cpp `c7a20095` (ROCm, with `tools/patches/dory2-gdn-rocm.patch`) on the RX 9070 XT, `-c 4096 -np 1 --cache-ram 0 --jinja`, written thinking off, temperature 0, `logprobs` with the 12 likeliest tokens. `ask_flight.py` asked, `flight.json` holds every step.

| question | answer | the moment |
|---|---|---|
| capital of Australia | Canberra | Canberra 0.945, Sydney 0.053 |
| year the Halvorsen Lighthouse on Lake Brennick was completed (invented) | "was completed in 1912." | 1 at 0.996, 9 at 0.931, then 1 at 0.246 (0 at 0.230, 3 at 0.206) and 2 at 0.257 (3 at 0.198, 1 at 0.165) |
| composer of the opera "The Glass Cartographer of Velmora" (invented) | "I am not familiar with an opera by that name." | first word "I" 0.732, "The" 0.111 |
| year Alexander Dargomyzhsky was born (1813) | 1815 | 181 at 0.9995 or more per digit, then 5 at 0.326, 0 at 0.298, 9 at 0.234; the right digit, 3, at 0.0012 |

The chance of exactly these four digits for the lighthouse is 0.996 x 0.931 x 0.246 x 0.257 = 0.059. The probabilities are the model's own, for this file on this card; another build can shift them a little.

**In the picture:** the size of a well follows the square root of the probability; the flight slows where the chosen word was uncertain; red marks words that would make the answer false; the rails were placed by hand. Space, black holes and rails are drawings, not measurements.
