#!/usr/bin/env bash
# Shared by both backends. A backend defines:
#   be_list               state JSON (without "layout")
#   be_apply_state FILE   apply the state in FILE
#   be_save NAME          save the current state as layout NAME
#   be_load NAME          apply saved layout NAME
#   be_layout_ids NAME    the monitor ids of saved layout NAME, one per line
#   be_layout_auto NAME   exit 0 if NAME may be restored automatically
#   be_layout_names       saved layout names, one per line
#   be_layout_files NAME  live files of layout NAME (for chezmoi), one per line

die() {
	echo "displayctl: $*" >&2
	exit 1
}

# Ids of the connected monitors, sorted, one per line. Commands that compare
# several layouts call load_connected first, so xrandr/hyprctl runs once.
CONNECTED=""
load_connected() { CONNECTED="$(be_list | jq -r '.monitors[].id' | sort)"; }
connected_ids() {
	[[ -n $CONNECTED ]] || load_connected
	echo "$CONNECTED"
}

# Does saved layout NAME cover exactly the connected monitors?
layout_matches() {
	[[ "$(be_layout_ids "$1" | sort)" == "$(connected_ids)" ]]
}

# The current layout: the last one applied if it still matches the connected
# monitors, else the first automatic one that matches, else nothing. A name
# that doesn't match (e.g. i3ctl's built-in "work" fallback at another desk)
# never counts, so Keep can't overwrite another desk's layout.
current_layout() {
	local last name
	last="$(cat "$RUN/current" 2>/dev/null || true)"
	if [[ -n $last ]] && be_layout_names | grep -qxF "$last" && layout_matches "$last"; then
		echo "$last"
		return
	fi
	while read -r name; do
		[[ -n $name ]] || continue
		if be_layout_auto "$name" && layout_matches "$name"; then
			echo "$name"
			return
		fi
	done < <(be_layout_names)
}

cmd_list() {
	local layout live pending=null left
	live="$(be_list)"
	CONNECTED="$(jq -r '.monitors[].id' <<<"$live" | sort)"
	layout="$(current_layout)"
	if pending_valid; then
		left=$(($(jq -r .expires "$PENDING") - $(date +%s)))
		((left < 0)) && left=0
		pending="{\"seconds\": $left}"
	fi
	jq --arg l "$layout" --argjson p "$pending" \
		'{wm, layout: (if $l == "" then null else $l end), mirror, pending: $p, monitors}' <<<"$live"
}

cmd_layouts() {
	local name matches auto
	load_connected
	while read -r name; do
		[[ -n $name ]] || continue
		matches=false auto=false
		layout_matches "$name" && matches=true
		be_layout_auto "$name" && auto=true
		jq -n --arg n "$name" --argjson m "$matches" --argjson a "$auto" '{name: $n, matches: $m, auto: $a}'
	done < <(be_layout_names) | jq -s .
}

# The pending revert, $RUN/pending.json: {wm, unit, expires, previous}, where
# previous is the state from before the first unconfirmed apply and unit the
# transient systemd user timer that reverts to it (so the screen goes back even
# if whatever called apply, the panel, dies). A record whose timer is gone or
# that was made under the other window manager is stale and ignored.
# apply/keep/revert/save/load run under $RUN/lock, so the timer's revert can't
# interleave with an apply.
PENDING="$RUN/pending.json"

pending_valid() {
	local unit
	[[ -f $PENDING ]] || return 1
	[[ "$(jq -r .wm "$PENDING" 2>/dev/null)" == "$WM" ]] || return 1
	unit="$(jq -r '.unit // empty' "$PENDING")"
	[[ -n $unit ]] && systemctl --user is-active --quiet "$unit.timer"
}

stop_timer() {
	local unit
	unit="$(jq -r '.unit // empty' "$PENDING" 2>/dev/null || true)"
	[[ -n $unit ]] && { systemctl --user stop "$unit.timer" >/dev/null 2>&1 || true; }
	return 0
}

# Start a new revert timer and record it in the pending record.
start_timer() {
	local unit="displayctl-revert-$$-$RANDOM" var secs="${REVERT_SECONDS:-15}"
	local -a env=()
	for var in DISPLAY XAUTHORITY WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_RUNTIME_DIR XDG_CONFIG_HOME; do
		[[ -n ${!var:-} ]] && env+=(--setenv="$var=${!var}")
	done
	systemd-run --user --quiet --collect --unit="$unit" --on-active="$secs" \
		--timer-property=AccuracySec=100ms \
		"${env[@]}" /bin/bash "$SELF" revert --timer "$unit"
	jq --arg u "$unit" --argjson e "$(($(date +%s) + secs))" '.unit = $u | .expires = $e' "$PENDING" >"$PENDING.tmp" &&
		mv "$PENDING.tmp" "$PENDING"
}

# Does the state in $1 leave at least one connected monitor on?
leaves_monitor_on() {
	[[ -n "$(comm -12 <(jq -r '.monitors[] | select(.enabled) | .id' "$1" | sort) <(connected_ids))" ]]
}

cmd_apply() {
	local state ok=true
	state="$(mktemp)"
	jq -e '.monitors | type == "array"' >/dev/null 2>&1 <<<"$(tee "$state")" || {
		rm -f "$state"
		die "apply: stdin is not a state JSON"
	}
	if ! leaves_monitor_on "$state"; then
		rm -f "$state"
		echo "displayctl: apply: no connected monitor would be on" >&2
		exit 2
	fi
	# Keep the state from before the first change, so a second change inside
	# the countdown still reverts to it; a stale record is replaced.
	if ! pending_valid; then
		stop_timer
		cmd_list | jq --arg wm "$WM" '{wm: $wm, previous: .}' >"$PENDING"
	fi
	be_apply_state "$state" || ok=false
	rm -f "$state"
	# Restart the countdown either way: after a failed apply the screen may be
	# half-changed, and the revert must still happen.
	stop_timer
	start_timer
	$ok || die "apply failed (reverting in ${REVERT_SECONDS:-15}s)"
}

cmd_keep() {
	stop_timer
	rm -f "$PENDING"
}

# Revert to the state before the first unconfirmed apply. From the timer
# (--timer UNIT) only if that timer is still the current one: an apply that
# replaced it owns the revert now.
cmd_revert() {
	local from_timer="" prev
	[[ ${1:-} == --timer ]] && from_timer="${2:-}"
	[[ -f $PENDING ]] || return 0
	[[ -z $from_timer || "$(jq -r '.unit // empty' "$PENDING")" == "$from_timer" ]] || return 0
	[[ "$(jq -r .wm "$PENDING")" == "$WM" ]] || {
		rm -f "$PENDING"
		return 0
	}
	stop_timer
	prev="$(mktemp)"
	jq .previous "$PENDING" >"$prev"
	rm -f "$PENDING"
	if leaves_monitor_on "$prev"; then
		be_apply_state "$prev"
		jq -r '.layout // empty' "$prev" >"$RUN/current"
	else
		echo "displayctl: revert: the saved state has no connected monitor; left as is" >&2
	fi
	rm -f "$prev"
}

valid_name() {
	[[ $1 =~ ^[A-Za-z0-9._-]+$ && $1 != .* ]] || die "bad layout name: $1"
}

# Save as NAME, or as the current layout. With neither (monitors no saved
# layout covers), refuse: the panel then asks for a name.
cmd_save() {
	local name="$1"
	[[ -n $name ]] || name="$(current_layout)"
	if [[ -z $name ]]; then
		echo "displayctl: save: name required (no saved layout matches these monitors)" >&2
		exit 2
	fi
	valid_name "$name"
	# A typed name that already belongs to other monitors is refused, so
	# another desk's layout is never overwritten by accident.
	if be_layout_names | grep -qxF "$name" && ! layout_matches "$name"; then
		echo "displayctl: save: layout $name exists for other monitors" >&2
		exit 3
	fi
	be_save "$name"
	echo "$name" >"$RUN/current"
}

cmd_load() {
	valid_name "$1"
	be_layout_names | grep -qxF "$1" || die "load: no layout $1"
	cmd_keep
	echo "$1" >"$RUN/current"
	be_load "$1"
}

# Is layout NAME in the chezmoi source, and does the live copy differ?
cmd_dotfiles_status() {
	local f managed=true differs=false
	valid_name "$1"
	while read -r f; do
		if ! chezmoi source-path "$f" >/dev/null 2>&1; then
			managed=false
		elif [[ -n "$(chezmoi diff "$f" 2>/dev/null)" ]]; then
			differs=true
		fi
	done < <(be_layout_files "$1")
	jq -n --argjson m "$managed" --argjson d "$differs" '{managed: $m, differs: ($m and $d)}'
}

# Copy layout NAME into the chezmoi source (chezmoi then commits and pushes).
cmd_dotfiles_add() {
	local -a files
	valid_name "$1"
	mapfile -t files < <(be_layout_files "$1")
	chezmoi add "${files[@]}"
}
