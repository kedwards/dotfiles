#!/usr/bin/env bash
set -Eeuo pipefail

# i3 has no "maximize": fullscreen covers the bar. Fake it by floating the
# window and sizing it to the workspace rect, which excludes the bar's dock
# area. A mark remembers the state so the same key restores the tiled spot.
MAX_MARK="_maximized"

window_maximize() {
	require i3-msg
	require jq

	local marked
	marked="$(
		i3-msg -t get_tree |
			jq --arg m "$MAX_MARK" '[.. | objects | select(.focused == true) | (.marks // [])[] | select(. == $m)] | length'
	)"

	if [[ $marked -gt 0 ]]; then
		i3-msg -q "floating disable, unmark $MAX_MARK"
	else
		# ppt and "move position center" use the whole output (bar included),
		# so size and place in pixels from the focused workspace's rect.
		local x y w h
		read -r x y w h < <(
			i3-msg -t get_workspaces |
				jq -r '.[] | select(.focused) | .rect | "\(.x) \(.y) \(.width) \(.height)"'
		)
		i3-msg -q "mark --add $MAX_MARK, floating enable, resize set $w px $h px, move absolute position $x px $y px"
	fi
}

window_cmd() {
	local sub="${1:-}"
	case "$sub" in
	maximize) window_maximize ;;
	*) die "Usage: i3ctl window maximize" ;;
	esac
}
