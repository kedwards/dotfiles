#!/usr/bin/env bash
# Hyprland backend: hyprctl for the live state and for applying (Lua through
# `hyprctl eval`), ~/.config/hypr/layouts/NAME.lua for saved layouts, which
# hyprland.lua restores when monitors change.

HYPR_LAYOUTS="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/layouts"

# Monitor id: its description (make, model, serial), the same on any port.
# Monitors with no description (headless) or sharing one (two identical
# models without serials) fall back to "<description> @<port>".
be_list() {
	hyprctl monitors all -j | jq '
		(map(.description) | group_by(.) | map(select(length > 1) | .[0])) as $dups
		| {wm: "hyprland",
		   mirror: any(.[]; .mirrorOf != "none"),
		   monitors: [.[] | {
			id: (if .description == "" or (.description as $d | $dups | index($d)) then
				"\(.description) @\(.name)" | ltrimstr(" ") else .description end),
			output: .name,
			label: (if (.name | startswith("eDP")) then "Built-in display"
				elif .model != "" then "\(.make) \(.model)" else .name end),
			enabled: (.disabled | not),
			primary: false,
			x, y,
			mode: {width, height, refresh: ((.refreshRate * 100 | round) / 100)},
			modes: [.availableModes[] | capture("^(?<w>[0-9]+)x(?<h>[0-9]+)@(?<r>[0-9.]+)Hz$")
				| {width: (.w | tonumber), height: (.h | tonumber), refresh: ((.r | tonumber) * 100 | round / 100)}],
			rotation: ((.transform % 4) * 90),
			scale}]}'
}

# Lua `hl.monitor` rules for a state, one per line. Monitors are addressed by
# description ("desc:…"), or by port when the id fell back to it. Mirroring:
# every enabled monitor except the source copies it; the source is the
# built-in display if on, else the first enabled monitor.
hypr_rules() {
	jq -r '
		def target: if (.id | test("(^| )@[^ ]+$")) or .id == "" then .output else "desc:\(.id)" end;
		([.monitors[] | select(.enabled)] as $on
			| ([$on[] | select(.output | startswith("eDP"))][0] // $on[0]).output) as $src
		| .mirror as $mirror
		| .monitors[]
		| if .enabled | not then "hl.monitor({ output = \"\(target)\", disabled = true })"
		  else "hl.monitor({ output = \"\(target)\", mode = \"\(.mode.width)x\(.mode.height)@\(.mode.refresh)\", position = \"\(.x)x\(.y)\", scale = \(.scale), transform = \(.rotation / 90 | floor)"
			+ (if $mirror and .output != $src then ", mirror = \"\($src)\"" else "" end) + " })"
		  end' "$1"
}

be_apply_state() {
	local lua
	lua="$(hypr_rules "$1")"
	[[ -n $lua ]] || die "apply: empty state"
	[[ "$(hyprctl eval "$lua")" == ok ]] || die "apply: hyprctl eval failed"
}

be_layout_names() {
	local f
	for f in "$HYPR_LAYOUTS"/*.lua; do
		[[ -f $f ]] && basename "$f" .lua
	done
	return 0
}
be_layout_files() { echo "$HYPR_LAYOUTS/$1.lua"; }
