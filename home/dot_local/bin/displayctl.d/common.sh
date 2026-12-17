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

# Ids of the connected monitors, sorted, one per line.
connected_ids() {
	be_list | jq -r '.monitors[].id' | sort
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
	local layout
	layout="$(current_layout)"
	be_list | jq --arg l "$layout" '{wm, layout: (if $l == "" then null else $l end), mirror, monitors}'
}

cmd_layouts() {
	local name matches auto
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
