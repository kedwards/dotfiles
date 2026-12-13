#!/usr/bin/env bash
# Polybar: Bluetooth icon, dimmed when off, blue when on, plus connected devices.
# Prints nothing (module hidden) without an adapter.
IFS=$'\t' read -r state names < <(~/.local/bin/i3ctl bluetooth status 2>/dev/null)
icon=$''
case "$state" in
off) echo "%{F#565f89}$icon%{F-}" ;;
on)
	if [ -n "$names" ]; then
		[ ${#names} -gt 20 ] && names="${names:0:19}…"
		echo "%{F#7aa2f7}$icon%{F-} $names"
	else
		echo "%{F#7aa2f7}$icon%{F-}"
	fi
	;;
*) echo ;;
esac
