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
	local layout live
	live="$(be_list)"
	CONNECTED="$(jq -r '.monitors[].id' <<<"$live" | sort)"
	layout="$(current_layout)"
	jq --arg l "$layout" '{wm, layout: (if $l == "" then null else $l end), mirror, monitors}' <<<"$live"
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

# The revert timer: a transient systemd user timer, so the screen goes back
# even if whatever called apply (the panel) dies. Its unit name is kept in
# $RUN/timer; previous.json is the state before the first unconfirmed apply.
stop_timer() {
	local unit
	unit="$(cat "$RUN/timer" 2>/dev/null || true)"
	[[ -n $unit ]] && systemctl --user stop "$unit.timer" >/dev/null 2>&1
	rm -f "$RUN/timer"
	return 0
}

start_timer() {
	local unit="displayctl-revert-$$-$RANDOM" var
	local -a env=()
	for var in DISPLAY XAUTHORITY WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_RUNTIME_DIR XDG_CONFIG_HOME; do
		[[ -n ${!var:-} ]] && env+=(--setenv="$var=${!var}")
	done
	systemd-run --user --quiet --collect --unit="$unit" --on-active="${REVERT_SECONDS:-15}" \
		--timer-property=AccuracySec=100ms \
		"${env[@]}" /bin/bash "$SELF" revert
	echo "$unit" >"$RUN/timer"
}

cmd_apply() {
	local state
	state="$(mktemp)"
	jq . >"$state" 2>/dev/null || {
		rm -f "$state"
		die "apply: stdin is not a state JSON"
	}
	if ! jq -e '[.monitors[] | select(.enabled)] | length > 0' "$state" >/dev/null; then
		rm -f "$state"
		echo "displayctl: apply: no enabled monitor" >&2
		exit 2
	fi
	# Keep the state from before the first change: a second change inside the
	# countdown still reverts to it.
	[[ -e $RUN/previous.json ]] || cmd_list >"$RUN/previous.json"
	stop_timer
	be_apply_state "$state" || {
		rm -f "$state"
		die "apply failed"
	}
	rm -f "$state"
	start_timer
}

cmd_keep() {
	stop_timer
	rm -f "$RUN/previous.json"
}

cmd_revert() {
	[[ -e $RUN/previous.json ]] || return 0
	stop_timer
	be_apply_state "$RUN/previous.json"
	jq -r '.layout // empty' "$RUN/previous.json" >"$RUN/current"
	rm -f "$RUN/previous.json"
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
	[[ $name =~ ^[A-Za-z0-9._-]+$ ]] || die "save: bad layout name: $name"
	be_save "$name"
	echo "$name" >"$RUN/current"
}

cmd_load() {
	be_layout_names | grep -qxF "$1" || die "load: no layout $1"
	cmd_keep
	echo "$1" >"$RUN/current"
	be_load "$1"
}

# Is layout NAME in the chezmoi source, and does the live copy differ?
cmd_dotfiles_status() {
	local f managed=true differs=false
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
	mapfile -t files < <(be_layout_files "$1")
	chezmoi add "${files[@]}"
}
