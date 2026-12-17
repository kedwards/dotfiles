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
