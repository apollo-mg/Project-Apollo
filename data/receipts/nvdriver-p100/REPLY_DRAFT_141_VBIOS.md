@festeraeb ours, from `nvidia-smi -q` on 2026-12-02 under the stock driver: all four cards report VBIOS `86.00.4D.00.01` (02:00.0, 03:00.0, 82:00.0, 83:00.0). The three that fail the ACR load carry the second pattern; 83:00.0, which loads ACR and runs CUDA under gp100-all, carries the first. So, like dcr000's card 0, 83:00.0 is a `.4D` card with the first pattern that works: the eight words predicted all four of ours, and the VBIOS version did not.

*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
