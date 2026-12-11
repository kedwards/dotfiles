#!/usr/bin/env bash
set -Eeuo pipefail

# Display presets for i3 (xrandr).
#
#   home    left BenQ (primary) + right BenQ side by side, laptop centred below
#   ps5     home without the left BenQ (it is showing the PS5); laptop below
#   reach   every external monitor side by side, laptop panel on the right
#   laptop  laptop panel only
#   auto    home if both home monitors are present, reach if any other
#           external monitor is, otherwise laptop
#
# Home monitors are matched by EDID serial number, not port name, because
# port names (DP-1-2, DP-3-2, ...) change with the dock and cable used.

DISPLAY_HOME_LEFT_SERIAL="ET83M0174504U"  # BenQ GW2780
DISPLAY_HOME_RIGHT_SERIAL="ETM5M0047604U" # BenQ GW2780

# The panel's native 3840x2400 is unreadable without HiDPI scaling, so run it
# at the same 16:10 aspect at 1920x1200. Falls back to its preferred mode.
DISPLAY_PANEL_MODE="1920x1200"

# Filled by _display_scan
declare -a DISPLAY_ALL=()       # every output xrandr knows about
declare -a DISPLAY_CONNECTED=() # connected outputs, in xrandr order
declare -A DISPLAY_SERIAL=()    # output -> EDID serial
declare -A DISPLAY_W=() DISPLAY_H=() # output -> mode size to use
DISPLAY_PANEL=""                # laptop panel (eDP-*)

# Print the serial-number descriptor (tag 0xff) of a hex EDID, if any.
_display_edid_serial() {
	local hex="$1" off block text i
	for off in 54 72 90 108; do
		block="${hex:off*2:36}"
		[[ ${block:0:6} == "000000" && ${block:6:2} == "ff" ]] || continue
		text=""
		for ((i = 10; i < 36; i += 2)); do
			case "${block:i:2}" in
			0a | 00) break ;;
			*) text+="$(printf '%b' "\\x${block:i:2}")" ;;
			esac
		done
		printf '%s' "${text%"${text##*[![:space:]]}"}"
		return 0
	done
}

_display_scan() {
	local line out="" state="" in_edid=false hex="" size
	local -A preferred=()

	while IFS= read -r line; do
		if [[ $line =~ ^([^[:space:]]+)\ (connected|disconnected) ]]; then
			out="${BASH_REMATCH[1]}"
			state="${BASH_REMATCH[2]}"
			DISPLAY_ALL+=("$out")
			if [[ $state == connected ]]; then
				DISPLAY_CONNECTED+=("$out")
				[[ -z $DISPLAY_PANEL && $out == eDP* ]] && DISPLAY_PANEL="$out"
			fi
			in_edid=false
			continue
		fi
		[[ $state == connected ]] || continue

		if [[ $line =~ ^[[:space:]]+EDID: ]]; then
			in_edid=true
			hex=""
			continue
		fi
		if $in_edid; then
			if [[ $line =~ ^[[:space:]]+([0-9a-f]{32})$ ]]; then
				hex+="${BASH_REMATCH[1]}"
				continue
			fi
			in_edid=false
			DISPLAY_SERIAL[$out]="$(_display_edid_serial "$hex")"
		fi

		# Mode lines: "   1920x1080     60.00*+  50.00". "+" marks the
		# preferred mode; fall back to the first (largest) mode listed.
		if [[ $line =~ ^[[:space:]]+([0-9]+)x([0-9]+)[[:space:]] ]]; then
			if [[ $out == "$DISPLAY_PANEL" && ${BASH_REMATCH[1]}x${BASH_REMATCH[2]} == "$DISPLAY_PANEL_MODE" ]]; then
				DISPLAY_W[$out]="${BASH_REMATCH[1]}"
				DISPLAY_H[$out]="${BASH_REMATCH[2]}"
				preferred[$out]=1
			elif [[ -z ${DISPLAY_W[$out]:-} || ($line == *+* && -z ${preferred[$out]:-}) ]]; then
				DISPLAY_W[$out]="${BASH_REMATCH[1]}"
				DISPLAY_H[$out]="${BASH_REMATCH[2]}"
				[[ $line == *+* ]] && preferred[$out]=1
			fi
		fi
	done < <(xrandr --prop)

	for out in "${DISPLAY_CONNECTED[@]}"; do
		size="${DISPLAY_W[$out]:-}x${DISPLAY_H[$out]:-}"
		dbg "$out connected, serial='${DISPLAY_SERIAL[$out]:-}', preferred=$size"
	done
}

# Output whose EDID serial matches $1, or empty.
_display_by_serial() {
	local out
	for out in "${DISPLAY_CONNECTED[@]}"; do
		[[ ${DISPLAY_SERIAL[$out]:-} == "$1" ]] && { printf '%s' "$out"; return 0; }
	done
	return 0
}

_display_externals() {
	local out
	for out in "${DISPLAY_CONNECTED[@]}"; do
		[[ $out == "$DISPLAY_PANEL" ]] || printf '%s\n' "$out"
	done
}

# Apply a layout. Args: "OUTPUT:X:Y" entries; the first one is primary.
# Every other output is switched off.
_display_apply() {
	local -a args=()
	local -A placed=()
	local entry out x y primary=true

	for entry in "$@"; do
		IFS=: read -r out x y <<<"$entry"
		placed[$out]=1
		args+=(--output "$out" --mode "${DISPLAY_W[$out]}x${DISPLAY_H[$out]}" --pos "${x}x${y}" --rotate normal)
		if $primary; then
			args+=(--primary)
			primary=false
		fi
	done
	for out in "${DISPLAY_ALL[@]}"; do
		[[ -n ${placed[$out]:-} ]] || args+=(--output "$out" --off)
	done

	dbg "xrandr ${args[*]}"
	xrandr "${args[@]}"
}

_display_need_panel() {
	[[ -n $DISPLAY_PANEL ]] || die "Laptop panel (eDP-*) not connected"
}

_display_home() {
	local left right
	_display_need_panel
	left="$(_display_by_serial "$DISPLAY_HOME_LEFT_SERIAL")"
	right="$(_display_by_serial "$DISPLAY_HOME_RIGHT_SERIAL")"
	[[ -n $left ]] || die "Home left monitor (serial $DISPLAY_HOME_LEFT_SERIAL) not connected"
	[[ -n $right ]] || die "Home right monitor (serial $DISPLAY_HOME_RIGHT_SERIAL) not connected"

	local lw=${DISPLAY_W[$left]} rw=${DISPLAY_W[$right]} pw=${DISPLAY_W[$DISPLAY_PANEL]}
	local top=$((DISPLAY_H[$left] > DISPLAY_H[$right] ? DISPLAY_H[$left] : DISPLAY_H[$right]))
	local px=$(((lw + rw - pw) / 2))
	((px < 0)) && px=0

	_display_apply "$left:0:0" "$right:$lw:0" "$DISPLAY_PANEL:$px:$top"
	log "Applied home layout ($left | $right, $DISPLAY_PANEL below)"
}

_display_ps5() {
	local right
	_display_need_panel
	right="$(_display_by_serial "$DISPLAY_HOME_RIGHT_SERIAL")"
	[[ -n $right ]] || die "Home right monitor (serial $DISPLAY_HOME_RIGHT_SERIAL) not connected"

	local rw=${DISPLAY_W[$right]} pw=${DISPLAY_W[$DISPLAY_PANEL]}
	local px=$(((rw - pw) / 2))
	((px < 0)) && px=0

	_display_apply "$right:0:0" "$DISPLAY_PANEL:$px:${DISPLAY_H[$right]}"
	log "Applied ps5 layout ($right, $DISPLAY_PANEL below; left monitor off)"
}

_display_reach() {
	local -a externals entries=()
	local out x=0
	_display_need_panel
	mapfile -t externals < <(_display_externals)
	((${#externals[@]} > 0)) || die "No external monitors connected"

	for out in "${externals[@]}"; do
		entries+=("$out:$x:0")
		x=$((x + DISPLAY_W[$out]))
	done
	entries+=("$DISPLAY_PANEL:$x:0")

	_display_apply "${entries[@]}"
	log "Applied reach layout (${externals[*]} $DISPLAY_PANEL, side by side)"
}

_display_laptop() {
	_display_need_panel
	_display_apply "$DISPLAY_PANEL:0:0"
	log "Applied laptop layout ($DISPLAY_PANEL only)"
}

_display_auto() {
	local -a externals
	mapfile -t externals < <(_display_externals)

	if [[ -n $(_display_by_serial "$DISPLAY_HOME_LEFT_SERIAL") && -n $(_display_by_serial "$DISPLAY_HOME_RIGHT_SERIAL") ]]; then
		log "Detected home monitors"
		_display_home
	elif ((${#externals[@]} > 0)); then
		log "Detected external monitors: ${externals[*]}"
		_display_reach
	else
		log "No external monitors detected"
		_display_laptop
	fi
}

_display_status() {
	local out
	for out in "${DISPLAY_CONNECTED[@]}"; do
		printf '%-10s %-5s %4sx%-5s serial=%s\n' "$out" \
			"$([[ $out == "$DISPLAY_PANEL" ]] && echo panel || echo ext)" \
			"${DISPLAY_W[$out]:-?}" "${DISPLAY_H[$out]:-?}" "${DISPLAY_SERIAL[$out]:-none}"
	done
}

display_cmd() {
	require xrandr

	# Guard: i3 is X11-only
	if [[ ${XDG_SESSION_TYPE:-} == "wayland" ]]; then
		die "Display control via xrandr not supported on Wayland"
	fi

	case "${1:-}" in
	home | ps5 | reach | laptop | auto | status)
		_display_scan
		"_display_$1"
		;;
	*)
		die "Usage: i3ctl display {home|reach|ps5|laptop|auto|status}"
		;;
	esac
}
