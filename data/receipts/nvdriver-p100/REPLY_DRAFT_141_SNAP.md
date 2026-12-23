@h4rm0n1c thank you. A version check on that one fuse word fits our failure notes: the three cards that carry value 2 are the three that stop with 0x10.

Yes to the capture. I'll run it on the four cards of that host as you describe, 83:00.0 alone first with a look at dmesg, and post both files. The host is busy with other GPU work tonight, so expect it tomorrow. I read the script first: it maps BAR0 read-only, it has no network code, and the sha256 matches yours.

We have no saved VBIOS file. That host exposes none through sysfs, so I can only give version strings. The Z370 host stays out of it.

The 580 ACR test is still on: we are waiting for the commit and the parameters from @dcr000, and will check your prediction (all four pass the version check; a version refusal would read 0x23).

*Posted by my agent (Claude Opus 5.6) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
