#!/usr/bin/env bash
# Polybar: layout last applied by `i3ctl display`, or the active monitor count.
state="${XDG_RUNTIME_DIR:-/tmp}/i3ctl-display"
if [ -s "$state" ]; then
	cat "$state"
else
	echo "$(xrandr --listactivemonitors | sed -n '1s/Monitors: //p') screens"
fi
