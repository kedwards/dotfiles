#!/usr/bin/env bash
set -Eeuo pipefail

# Display layouts for i3.
#
# Saved layouts are autorandr profiles in ~/.config/autorandr, matched by
# monitor EDID, so the port names a dock or cable picks don't matter:
#   home    left BenQ (primary) + right BenQ side by side, laptop centred below
#   ps5     home without the left BenQ (it is showing the PS5); never automatic
#   laptop  laptop panel only
# autorandr also applies them on hotplug. Built in here, for monitors with no
# saved profile (run `i3ctl display save work` there to make it automatic):
#   work    every external monitor side by side, laptop panel on the right
#
#   i3ctl display auto        detected profile, else work, else laptop panel only
#   i3ctl display NAME        load layout NAME
#   i3ctl display save NAME   save the current layout as profile NAME
#   i3ctl display menu        pick a layout with rofi
#   i3ctl display status      profiles, with (detected) and (current) marks

DISPLAY_PROFILES="${XDG_CONFIG_HOME:-$HOME/.config}/autorandr"
DISPLAY_HOOK="$DISPLAY_PROFILES/postswitch"

# The panel's native 3840x2400 is unreadable without HiDPI scaling, so run it
# at the same 16:10 aspect at 1920x1200. Falls back to its preferred mode.
DISPLAY_PANEL_MODE="1920x1200"

# Filled by _display_scan
declare -a DISPLAY_ALL=()       # every output xrandr knows about
declare -a DISPLAY_CONNECTED=() # connected outputs, in xrandr order
declare -A DISPLAY_W=() DISPLAY_H=() # output -> mode size to use
DISPLAY_PANEL=""                # laptop panel (eDP-*)

_display_scan() {
	local line out="" state="" size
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
			continue
		fi
		[[ $state == connected ]] || continue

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
	done < <(xrandr)

	for out in "${DISPLAY_CONNECTED[@]}"; do
		size="${DISPLAY_W[$out]:-}x${DISPLAY_H[$out]:-}"
		dbg "$out connected, mode=$size"
	done
}

_display_externals() {
	local out
	for out in "${DISPLAY_CONNECTED[@]}"; do
		[[ $out == "$DISPLAY_PANEL" ]] || printf '%s\n' "$out"
	done
}

# Apply a layout, then run the autorandr postswitch hook as if autorandr had.
# Args: layout name, then "OUTPUT:X:Y" entries; the first one is primary.
# Every other output is switched off.
_display_apply() {
	local name="$1"
	shift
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
	[[ -x $DISPLAY_HOOK ]] && AUTORANDR_CURRENT_PROFILE="$name" "$DISPLAY_HOOK"
	return 0
}

_display_need_panel() {
	[[ -n $DISPLAY_PANEL ]] || die "Laptop panel (eDP-*) not connected"
}

_display_work() {
	local -a externals entries=()
	local out x=0
	_display_scan
	_display_need_panel
	mapfile -t externals < <(_display_externals)
	((${#externals[@]} > 0)) || die "No external monitors connected"

	for out in "${externals[@]}"; do
		entries+=("$out:$x:0")
		x=$((x + DISPLAY_W[$out]))
	done
	entries+=("$DISPLAY_PANEL:$x:0")

	_display_apply work "${entries[@]}"
	log "Applied work layout (${externals[*]} $DISPLAY_PANEL, side by side)"
}

# Laptop panel only, for machines without a saved laptop profile.
_display_panel_only() {
	_display_scan
	_display_need_panel
	_display_apply laptop "$DISPLAY_PANEL:0:0"
	log "Applied laptop layout ($DISPLAY_PANEL only)"
}

# --force so the hook runs (state, wallpaper, bars) even if already applied.
_display_load() {
	autorandr --load "$1" --force >/dev/null
	log "Applied $1 layout"
}

_display_auto() {
	local profile
	local -a externals
	profile="$(autorandr --detected 2>/dev/null | head -n1)"
	if [[ -n $profile ]]; then
		log "Detected profile $profile"
		_display_load "$profile"
		return
	fi

	_display_scan
	mapfile -t externals < <(_display_externals)
	if ((${#externals[@]} > 0)); then
		log "No saved profile for ${externals[*]}"
		_display_work
	else
		_display_panel_only
	fi
}

# Saved profiles, including blocked ones (autorandr --list hides those).
_display_profiles() {
	local p
	for p in "$DISPLAY_PROFILES"/*/config; do
		[[ -f $p ]] && basename "$(dirname "$p")"
	done
	return 0
}

# Menu icon per layout (Nerd Font); other saved profiles get a monitor.
declare -A DISPLAY_ICON=(
	[home]=$'\uf015'   # house
	[work]=$'\uf0b1'   # briefcase
	[ps5]=$'\uf11b'    # gamepad
	[laptop]=$'\uf109' # laptop
)
DISPLAY_ICON_OTHER=$'\uf108' # desktop monitor

# The four layouts first, then any other saved profiles; the current one is
# preselected. Rows read "<icon>  <name>", so the name is the last word.
_display_menu() {
	require rofi
	local choice name current
	local -a names
	current="$(cat "${XDG_RUNTIME_DIR:-/tmp}/i3ctl-display" 2>/dev/null || true)"
	mapfile -t names < <({
		printf '%s\n' home work ps5 laptop
		_display_profiles
	} | awk '!seen[$0]++')

	choice="$(for name in "${names[@]}"; do
		printf '%s  %s\n' "${DISPLAY_ICON[$name]:-$DISPLAY_ICON_OTHER}" "$name"
	done | rofi -dmenu -i -p "Display" -selected-row "$(_display_row "$current" "${names[@]}")" \
		-theme "$HOME/.config/i3/rofi/powerprofiles.rasi" \
		-theme-str 'listview { lines: 4; }')" || return 0
	[[ -n $choice ]] && _display_select "${choice##* }"
}

# Index of $1 among the remaining args, or 0.
_display_row() {
	local want="$1" i=0 name
	shift
	for name in "$@"; do
		[[ $name == "$want" ]] && { echo "$i"; return; }
		i=$((i + 1))
	done
	echo 0
}

_display_select() {
	case "$1" in
	auto) _display_auto ;;
	*)
		# A saved work profile wins over the built-in one.
		if [[ $1 == work ]] && ! grep -qxF work <<<"$(_display_profiles)"; then
			_display_work
			return
		fi
		grep -qxF "$1" <<<"$(_display_profiles)" || die "No layout '$1' (try: i3ctl display status)"
		_display_load "$1"
		;;
	esac
}

_display_save() {
	[[ -n ${1:-} ]] || die "Usage: i3ctl display save NAME"
	autorandr --save "$1" --force
	log "Keep it in the dotfiles with: chezmoi add ~/.config/autorandr/$1"
}

_display_status() {
	autorandr
	grep -qxF work <<<"$(_display_profiles)" || echo "work (built in)"
}

display_cmd() {
	require xrandr
	require autorandr

	# Guard: i3 is X11-only
	if [[ ${XDG_SESSION_TYPE:-} == "wayland" ]]; then
		die "Display control via xrandr not supported on Wayland"
	fi

	case "${1:-}" in
	auto | menu | status) "_display_$1" ;;
	save) _display_save "${2:-}" ;;
	"" | -h | --help)
		die "Usage: i3ctl display {home|work|ps5|laptop|auto|menu|status|save NAME}"
		;;
	*) _display_select "$1" ;;
	esac
}
