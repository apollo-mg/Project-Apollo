#!/bin/bash
# 10-minute telemetry log under nvdriver (R2): nvidia-smi query + hwmon every 30 s
OUT=$HOME/nvdab/r2_telemetry.csv
echo "time,idx,temp_c,util_pct,sm_mhz,mem_mhz,power_w,mem_total_mib" > $OUT
H=$HOME/nvdab/r2_hwmon.txt; : > $H
for i in $(seq 0 20); do
  nvidia-smi --query-gpu=index,temperature.gpu,utilization.gpu,clocks.sm,clocks.mem,power.draw,memory.total --format=csv,noheader,nounits 2>&1 | sed "s/^/$(date +%T),/" >> $OUT
  for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name 2>/dev/null)" = nvdriver ] || continue
    printf '%s %s temp1=%s power1=%s in0=%s\n' "$(date +%T)" "$(readlink -f $h/device | xargs basename)" "$(cat $h/temp1_input 2>/dev/null)" "$(cat $h/power1_average 2>/dev/null)" "$(cat $h/in0_input 2>/dev/null)" >> $H
  done
  sync; sleep 30
done
echo DONE >> $OUT
