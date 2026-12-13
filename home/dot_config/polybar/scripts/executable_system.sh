#!/usr/bin/env bash
# Polybar: one system icon instead of CPU and memory numbers. Plain normally,
# yellow at 75%, red at 90% of CPU load (1-minute load per core) or memory use,
# with the busier one's percentage shown only then.
cores="$(nproc)"
read -r load _ </proc/loadavg
cpu="$(awk -v l="$load" -v c="$cores" 'BEGIN { printf "%d", l / c * 100 }')"
mem="$(awk '/^MemTotal:/ { t = $2 } /^MemAvailable:/ { a = $2 } END { printf "%d", (t - a) / t * 100 }' /proc/meminfo)"

if [ "$cpu" -ge "$mem" ]; then what="CPU" pct="$cpu"; else what="MEM" pct="$mem"; fi
icon='󰊚' # gauge, as in the Quickshell bar
if [ "$pct" -ge 90 ]; then
	echo "%{F#f7768e}$icon $what $pct%{F-}"
elif [ "$pct" -ge 75 ]; then
	echo "%{F#e0af68}$icon $what $pct%{F-}"
else
	echo "$icon"
fi
