#!/usr/bin/env bash
# i3 backend: xrandr for the live state, autorandr profiles
# (~/.config/autorandr/NAME, matched by EDID) for saved layouts.

AUTORANDR_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/autorandr"

# The character with code $1.
chr() {
	# shellcheck disable=SC2059 # the format is the octal escape itself
	printf "\\$(printf '%03o' "$1")"
}

# Monitor identity from its EDID (hex): "<maker> <model name> <serial>", the
# same whichever port or dock it is plugged into. Laptop panels have no name or
# serial descriptor; their text descriptors stand in.
edid_id() {
	local hex="$1" i k t text name="" serial="" extra="" make
	local -a b=()
	for ((i = 0; i < ${#hex} / 2; i++)); do b[i]=$((16#${hex:i*2:2})); done
	((${#b[@]} >= 128)) || return 0
	make="$(chr $((((b[8] >> 2) & 31) + 64)))$(chr $((((b[8] & 3) << 3 | b[9] >> 5) + 64)))$(chr $(((b[9] & 31) + 64)))"
	for k in 54 72 90 108; do
		((b[k] == 0 && b[k + 1] == 0 && b[k + 2] == 0)) || continue
		t=${b[k + 3]}
		((t == 0xfc || t == 0xff || t == 0xfe)) || continue
		text=""
		for ((i = k + 5; i < k + 18; i++)); do
			((b[i] == 0x0a)) && break
			text+="$(chr "${b[i]}")"
		done
		text="${text%"${text##*[! ]}"}"
		case $t in
		252) name="$text" ;;
		255) serial="$text" ;;
		254) extra="${extra:+$extra }$text" ;;
		esac
	done
	printf '%s\t%s\n' "$(echo "$make ${name:-$extra} $serial" | sed 's/  */ /g; s/ $//')" "${name:-$extra}"
}

# xrandr --props as one JSON object per connected output.
be_list() {
	xrandr --props | awk '
		function flush() { if (out != "") print "END" }
		/^[^ \t]/ {
			flush(); out = ""
			if ($2 != "connected") next
			out = $1; primary = ($3 == "primary"); i = primary ? 4 : 3
			geo = ($i ~ /^[0-9]+x[0-9]+\+/) ? $i : "-"
			rot = "normal"
			if (geo != "-" && $(i + 1) !~ /^\(/) rot = $(i + 1)
			print "OUT", out, primary, geo, rot
			inedid = 0; next
		}
		out == "" { next }
		/^\tEDID:/ { inedid = 1; next }
		inedid && /^\t\t[0-9a-f]+$/ { gsub(/[ \t]/, ""); print "EDID", $0; next }
		{ inedid = 0 }
		/^   [0-9]+x[0-9]+i? / {
			split($1, wh, "x"); if (wh[2] ~ /i$/) next
			for (j = 2; j <= NF; j++) {
				if ($j == "+") { print "PREF"; continue }
				r = $j; cur = (r ~ /\*/); pref = (r ~ /\+/); gsub(/[*+]/, "", r)
				if (r == "") continue
				print "MODE", wh[1], wh[2], r, cur, pref
			}
		}
		END { flush() }
	' | i3_records_to_json
}

# Same-model monitors without serials need their port to tell them apart.
# Use the same fallback for live state and saved autorandr profiles.
i3_unique_ids() {
	jq -s '
		(group_by(.id) | map({key: .[0].id, value: length}) | from_entries) as $counts
		| map(if $counts[.id] > 1 then .id += " @\(.output)" else . end)'
}

# Turn be_list's awk records into the state JSON (monitors array).
i3_records_to_json() {
	local kind a b c d e edid="" mons=() out primary geo rot modes=() id label
	local -A rotdeg=([normal]=0 [left]=90 [inverted]=180 [right]=270)
	while read -r kind a b c d e; do
		case $kind in
		OUT)
			out=$a primary=$b geo=$c rot=$d edid="" modes=()
			;;
		EDID) edid+="$a" ;;
		PREF) [[ ${#modes[@]} -gt 0 ]] && modes[-1]="${modes[-1]%,*},\"preferred\":true}" ;;
		MODE) modes+=("{\"width\":$a,\"height\":$b,\"refresh\":$c,\"current\":$( ((d)) && echo true || echo false),\"preferred\":$( ((e)) && echo true || echo false)}") ;;
		END)
			IFS=$'\t' read -r id label < <(edid_id "$edid")
			mons+=("$(jq -n --arg out "$out" --arg id "${id:-$out}" --arg label "${label:-$out}" \
				--argjson primary "$( ((primary)) && echo true || echo false)" --arg geo "$geo" \
				--argjson rot "${rotdeg[$rot]:-0}" --argjson modes "[$(
					IFS=,
					echo "${modes[*]}"
				)]" '
				($geo != "-") as $on
				| ($geo | capture("^(?<w>[0-9]+)x(?<h>[0-9]+)\\+(?<x>-?[0-9]+)\\+(?<y>-?[0-9]+)")? // {w:"0",h:"0",x:"0",y:"0"}) as $g
				| ([$modes[] | select(.current)][0] // [$modes[] | select(.preferred)][0] // $modes[0]) as $m
				| {id: $id, output: $out, label: (if ($out | startswith("eDP")) then "Built-in display" else $label end),
				   enabled: $on, primary: $primary,
				   x: ($g.x | tonumber), y: ($g.y | tonumber),
				   mode: {width: $m.width, height: $m.height, refresh: $m.refresh},
				   modes: [$modes[] | {width, height, refresh}],
				   rotation: $rot, scale: 1}')")
			;;
		esac
	done
	printf '%s\n' "${mons[@]}" | i3_unique_ids | jq '{wm: "i3",
		mirror: ([.[] | select(.enabled) | "\(.x),\(.y),\(.mode.width)x\(.mode.height)"] | (length >= 2 and (unique | length) == 1)),
		monitors: .}'
}

be_layout_names() {
	local d
	for d in "$AUTORANDR_DIR"/*/; do
		[[ -f $d/config ]] && basename "$d"
	done
	return 0
}
# Monitor ids of profile NAME, from the EDIDs in its setup file.
be_layout_ids() {
	local out edid id
	while read -r out edid; do
		[[ -n $edid ]] || continue
		id="$(edid_id "$edid" | cut -f1)"
		jq -n --arg id "${id:-$out}" --arg output "$out" '{id: $id, output: $output}'
	done <"$AUTORANDR_DIR/$1/setup" | i3_unique_ids | jq -r '.[].id'
}
be_layout_auto() { [[ ! -x "$AUTORANDR_DIR/$1/block" ]]; }
be_layout_files() { echo "$AUTORANDR_DIR/$1"; }

# Apply the state in $1 with one xrandr call. Monitors are found by id, so a
# state saved on another port still applies; connected monitors the state
# doesn't mention are left as they are. Mirroring needs nothing special here:
# the panel puts mirrored monitors at the same position with the same mode.
be_apply_state() {
	local file="$1" live out enabled primary x y w h r deg
	local -a args=()
	local -A rot=([0]=normal [90]=left [180]=inverted [270]=right)
	live="$(be_list)"
	while IFS=$'\t' read -r out enabled primary x y w h r deg; do
		[[ -n $out ]] || continue
		if [[ $enabled == true ]]; then
			args+=(--output "$out" --mode "${w}x$h" --rate "$r" --pos "${x}x$y" --rotate "${rot[$deg]:-normal}")
			[[ $primary == true ]] && args+=(--primary)
		else
			args+=(--output "$out" --off)
		fi
	done < <(jq -r --argjson live "$live" '
		.monitors[] as $m
		| ($live.monitors[] | select(.id == $m.id) | .output) as $out
		| [$out, $m.enabled, $m.primary, $m.x, $m.y, $m.mode.width, $m.mode.height, $m.mode.refresh, $m.rotation] | @tsv' "$file")
	((${#args[@]})) || {
		echo "displayctl: apply: none of the state's monitors is connected" >&2
		return 1
	}
	xrandr "${args[@]}" || return 1
	local hook="${XDG_CONFIG_HOME:-$HOME/.config}/autorandr/postswitch"
	# No profile name: the hook then only redraws the wallpaper, with no
	# "Display: NAME" notification on every change made from the panel.
	[[ -x $hook ]] && { AUTORANDR_CURRENT_PROFILE='' "$hook" >/dev/null 2>&1 || true; }
	return 0
}

be_save() { autorandr --save "$1" --force >/dev/null; }
be_load() { autorandr --load "$1" --force >/dev/null; }
