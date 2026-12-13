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

# Toggle a TUI in a floating Tokyo Night Alacritty window: open it, or close it
# if a window with this class is already open. i3 floats and sizes it by class.
# Args: class, window title, command...
popup_toggle() {
	local class="$1" title="$2"
	shift 2
	require "$1"
	require i3-msg
	if grep -q "\"class\":\"$class\"" <<<"$(i3-msg -t get_tree)"; then
		i3-msg -q "[class=\"^$class\$\"] kill"
	else
		# Scale 1: Alacritty otherwise reads the laptop panel's physical DPI, grows
		# itself 1.5x and spills past the size i3 sets.
		WINIT_X11_SCALE_FACTOR=1 setsid alacritty --class "$class" --title "$title" \
			--config-file "$HOME/.config/i3/popup.alacritty.toml" -e "$@" </dev/null &>/dev/null &
	fi
}

i3ctl_help() {
	cat <<EOF
Usage: i3ctl <command>

Commands:
  lock
  brightness
  audio
  bluetooth
  network
  system
  herdr
  fingerprint
  workspace
  display
  power
  keys
  cleanup
  doctor
EOF
}
