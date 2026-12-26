#!/usr/bin/env bash
# Runs on .194. Both parts of AtomicChat's Hy4.1-flash IQ2_XXS (Mark's OK, 2026-12-26) into memory: part 1 in /dev/shm, part 2 in /tmp (48.6 GiB quota each). Size- and hash-checked; stops with the ssh that started it. Last line OK or FAIL.
set -u; P=$PPID; U=https://huggingface.co/AtomicChat/Hy4.1-flash-GGUF/resolve/ecded506764ef675f8af4ec9c2ddf1cdf650ecf3/IQ2_XXS; N=Hy4.1-flash-GSQ-RCO-IQ2_XXS
get(){ local f=$1 d=$2 s=$3 h=$4 t; mkdir -p $d; for t in 1 2 3 4 5 6; do [ -d /proc/$P ] || return 1; [ "$(stat -c %s $d/$f 2>/dev/null)" = $s ] && break; timeout 1500 curl -fsSL -C - --retry 5 --retry-delay 5 -o $d/$f $U/$f; done
  [ "$(stat -c %s $d/$f)" = $s ] || { echo "size $f"; return 1; }; [ "$(openssl dgst -sha256 -r $d/$f | cut -d' ' -f1)" = $h ] || { echo "hash $f"; return 1; }; echo "ok $f $(date +%T)"; }
get $N-00001-of-00002.gguf /dev/shm/hy 49277507968 6b1065c96ae157327a6528daa9dc1b239e5e6c6a5d8a9d365ec190cfaf353110 & A=$!
get $N-00002-of-00002.gguf /tmp/hy 35640346784 f160130da0e6f742db5a4093b151533cd57ddbe7b7b5813b47efc75cce536aee & B=$!
wait $A; a=$?; wait $B; b=$?; [ $a$b = 00 ] && ln -sf /tmp/hy/$N-00002-of-00002.gguf /dev/shm/hy/ && echo OK || echo FAIL
