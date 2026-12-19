#!/usr/bin/env bash
set -euo pipefail
cd ~/nemochonk/src
date; cmake --build build --target llama-server llama-bench test-backend-ops -j 36 2>&1 | tail -3; date
mkdir -p ~/glimmer/bin; cp build/bin/llama-server build/bin/llama-bench build/bin/test-backend-ops ~/glimmer/bin/
sha256sum ~/glimmer/bin/* | sed "s#$HOME#~#"; git diff --stat; echo REBUILD_OK
