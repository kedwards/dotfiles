#!/usr/bin/env bash
set -Eeuo pipefail

# Lock with i3lock over a blurred screenshot. With an enrolled finger, a
# fingerprint watcher runs beside i3lock and ends it on a match, as hyprlock's
# native fprintd support does; passwords go through i3lock's PAM service,
# which run_once_install-fingerprint.sh writes without pam_fprintd so Enter
# never waits on the reader.
lock_cmd() {
	require i3lock
	require magick

	if command -v scrot >/dev/null 2>&1; then
		screenshot() { scrot -zo "$1"; }
	elif command -v maim >/dev/null 2>&1; then
		screenshot() { maim "$1"; }
	else
		die "Missing screenshot tool (scrot or maim)"
	fi

	local finger=false
	# Not local: the EXIT trap runs after this function returns and needs it.
	img="$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/i3lock.XXXXXX.png")"
	trap 'rm -f -- "${img:-}"' EXIT INT TERM

	if command -v fprintd-list >/dev/null &&
		grep -q '^ - #' <<<"$(fprintd-list "$USER" 2>/dev/null)"; then
		finger=true
	fi

	screenshot "$img"
	local -a draw=(-blur 5x4)
	if $finger; then
		# Hint under i3lock's indicator on every monitor (it centres one on each).
		local geo w h x y
		draw+=(-font JetBrains-Mono-Bold -pointsize 20 -fill '#c0caf5' -undercolor '#1a1b26cc' -gravity NorthWest)
		while read -r geo; do
			[[ $geo =~ ^([0-9]+)/[0-9]+x([0-9]+)/[0-9]+\+([0-9]+)\+([0-9]+)$ ]] || continue
			w="${BASH_REMATCH[1]}" h="${BASH_REMATCH[2]}" x="${BASH_REMATCH[3]}" y="${BASH_REMATCH[4]}"
			draw+=(-annotate "+$((x + w / 2 - 255))+$((y + h / 2 + 110))" "  Type your password or touch the sensor  ")
		done < <(xrandr --listactivemonitors | awk 'NR > 1 { print $3 }')
	fi
	magick "$img" "${draw[@]}" "$img"

	i3lock --nofork -i "$img" &
	local lock=$!

	# xss-lock waits for every copy of its sleep-lock fd to close before letting
	# the machine suspend; i3lock closes its own once locked, so drop ours.
	if [[ -n ${XSS_SLEEP_LOCK_FD:-} ]]; then
		eval "exec ${XSS_SLEEP_LOCK_FD}>&-"
	fi

	local watcher=""
	if $finger; then
		(
			source "$BASE_DIR/fingerprint.sh"
			_fp_watch && kill "$lock" 2>/dev/null
		) &
		watcher=$!
	fi

	wait "$lock" || true
	# Unlocked by password: stop the watcher (it stops its fprintd-verify).
	# After a finger match it has already exited, so kill may fail.
	[[ -n $watcher ]] && kill "$watcher" 2>/dev/null || true
	return 0
}
