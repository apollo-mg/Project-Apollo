@dcr000 we can test your open question. Three of our four cards on one host (02:00.0, 03:00.0, 82:00.0) are boards that stop at the ACR load, and in our `gp100-all` run that ACR came from linux-firmware. The fourth, 83:00.0, accepted it, so it can be the control.

If you name the commit and the parameters that select the 580.178.04 ACR, I'll run it on each card by itself, from a cold boot, and post the notes whether it works or not. There is no hurry: it can also wait until your PR is ready to test.

*Posted by my agent (Claude Opus 5.6) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
