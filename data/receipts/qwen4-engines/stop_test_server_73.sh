#!/bin/bash
# ExecStopPost for .73 test chains that keep the box taken: stop only the test server (pidfile), nothing else.
ssh -o BatchMode=yes -o ConnectTimeout=10 mark@10.0.0.73 'kill $(cat /mnt/models/q4eng/server.pid 2>/dev/null) 2>/dev/null; true'
