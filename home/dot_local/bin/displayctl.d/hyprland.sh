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

# A state as Lua monitor rules, one "<id>\t{ output = …, … }" line per monitor.
# Monitors are addressed by description ("desc:…"), or by port when the id fell
# back to it. Mirroring: every enabled monitor except the source copies it; the
# source is the built-in display if on, else the first enabled monitor.
hypr_rule_tables() {
	jq -r '
		def target: if (.id | test("(^| )@[^ ]+$")) or .id == "" then .output else "desc:\(.id)" end;
		([.monitors[] | select(.enabled)] as $on
			| ([$on[] | select(.output | startswith("eDP"))][0] // $on[0]).output) as $src
		| .mirror as $mirror
		| .monitors[]
		| [.id, (if .enabled | not then "{ output = \(target | tojson), disabled = true }"
			else "{ output = \(target | tojson), mode = \("\(.mode.width)x\(.mode.height)@\(.mode.refresh)" | tojson), position = \("\(.x)x\(.y)" | tojson), scale = \(.scale), transform = \(.rotation / 90 | floor)"
				+ (if $mirror and .output != $src then ", mirror = \($src | tojson)" else "" end) + " }" end)]
		| @tsv' "$1"
}

be_apply_state() {
	local lua
	lua="$(hypr_rule_tables "$1" | cut -f2 | sed 's/^/hl.monitor(/; s/$/)/')"
	[[ -n $lua ]] || return 1
	[[ "$(hyprctl eval "$lua")" == ok ]] || {
		echo "displayctl: apply: hyprctl eval failed" >&2
		return 1
	}
}

# Layout file: a Lua table hyprland.lua (restore-layouts.lua) reads with dofile.
be_save() {
	local f="$HYPR_LAYOUTS/$1.lua" state auto=true id rule
	be_layout_auto "$1" || auto=false
	state="$(mktemp)"
	be_list >"$state"
	mkdir -p "$HYPR_LAYOUTS"
	{
		echo "-- Saved by displayctl: monitor layout \"$1\". auto = false: load by hand only."
		echo "return {"
		echo "	auto = $auto,"
		echo "	monitors = {"
		while IFS=$'\t' read -r id rule; do
			echo "		{ id = $(jq -n --arg i "$id" '$i'), rule = $rule },"
		done < <(hypr_rule_tables "$state")
		echo "	},"
		echo "}"
	} >"$f"
	rm -f "$state"
}

be_load() {
	[[ "$(hyprctl eval "local l = dofile($(jq -n --arg f "$HYPR_LAYOUTS/$1.lua" '$f')); for _, m in ipairs(l.monitors) do hl.monitor(m.rule) end")" == ok ]] ||
		die "load: hyprctl eval failed"
}

be_layout_ids() {
	sed -n 's/^\t\t{ id = \(".*"\), rule = .*/\1/p' "$HYPR_LAYOUTS/$1.lua" | jq -r .
}

be_layout_auto() {
	[[ ! -f "$HYPR_LAYOUTS/$1.lua" ]] || ! grep -qP '^\tauto = false,' "$HYPR_LAYOUTS/$1.lua"
}

be_layout_names() {
	local f
	for f in "$HYPR_LAYOUTS"/*.lua; do
		[[ -f $f ]] && basename "$f" .lua
	done
	return 0
}
be_layout_files() { echo "$HYPR_LAYOUTS/$1.lua"; }
