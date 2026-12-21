#!/usr/bin/env bash
set -Eeuo pipefail

log() { echo "[i3ctl] $*" >&2; }
dbg() { [[ ${VERBOSE:-false} == "true" ]] && echo "[debug] $*" >&2 || true; }
die() {
	log "ERROR: $*"
	exit 1
}

require() {
	command -v "$1" >/dev/null 2>&1 || die "Missing dependency: $1"
}

# Toggle a TUI in a floating Tokyo Night Ghostty window: open it, or close it
# if a window with this class is already open. i3 floats and sizes it by class.
# Ghostty needs a dotted (GTK app id) class, so the window gets popup.<name>.
# Args: name, window title, command...
popup_toggle() {
	local class="popup.$1" title="$2"
	shift 2
	require "$1"
	require i3-msg
	if grep -q "\"class\":\"$class\"" <<<"$(i3-msg -t get_tree)"; then
		i3-msg -q "[class=\"^$class\$\"] kill"
	else
		setsid ghostty --class="$class" --title="$title" \
			--config-file="$HOME/.config/ghostty/popup.ghostty" -e "$@" </dev/null &>/dev/null &
	fi
}

i3ctl_help() {
	cat <<EOF
Usage: i3ctl <command>

Commands:
  lock
  brightness
  audio
  system
  herdr
  workspace
  window maximize
  display
  keys
  cleanup
  doctor
EOF
}
