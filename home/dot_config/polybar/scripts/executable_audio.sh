#!/usr/bin/env bash
# Polybar (tail = true): volume as in the Quickshell bar, "<glyph> 76%" or a dim
# "<glyph> muted", redrawn whenever PipeWire reports a sink or default change.
show() {
	local vol mute glyph
	vol="$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | awk -F/ 'NR == 1 { gsub(/[ %]/, "", $2); print $2 }')"
	mute="$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null | awk '{ print $2 }')"
	[ -n "$vol" ] || { echo; return; }
	if [ "$mute" = yes ]; then
		echo "%{F#565f89}󰝟 muted%{F-}"
		return
	fi
	if [ "$vol" -le 0 ]; then glyph="󰕿"; elif [ "$vol" -lt 50 ]; then glyph="󰖀"; else glyph="󰕾"; fi
	echo "$glyph $vol%"
}

show
pactl subscribe 2>/dev/null | grep --line-buffered -E "'change' on (sink|server)" |
	while read -r _; do show; done
