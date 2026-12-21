#!/usr/bin/env bash
set -Eeuo pipefail

# Focus the herdr terminal if one is open, else open Ghostty attached to the
# persistent herdr session (herdr starts or attaches to it).
herdr_cmd() {
	require i3-msg
	require herdr
	i3-msg -q '[class="^term\.herdr$"] focus' 2>/dev/null && return 0
	# Drop herdr's pane variables, or herdr refuses to start when this runs
	# from inside a herdr pane ("nested herdr is disabled").
	local var
	for var in $(compgen -e | grep '^HERDR_'); do unset "$var"; done
	setsid ghostty --class=term.herdr --title=herdr -e herdr </dev/null &>/dev/null &
}
