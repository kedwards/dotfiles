#!/usr/bin/env bash
set -Eeuo pipefail

display_cmd() {
	require xrandr

	# Guard: i3 is X11-only
	if [[ ${XDG_SESSION_TYPE:-} == "wayland" ]]; then
		die "Display control via xrandr not supported on Wayland"
	fi

	# Helper to check output existence. Read once: piping into grep -q under
	# pipefail can fail spuriously when xrandr gets SIGPIPE.
	local xrandr_query
	xrandr_query="$(xrandr --query)"
	has_output() {
		grep -q "^$1 connected" <<<"$xrandr_query"
	}

	case "${1:-}" in
	auto)
		# Auto-detect home vs work setup
		if has_output HDMI-1 && has_output DP-1-1; then
			log "Work setup detected (HDMI-1 + DP-1-1)"
			"$HOME/.screenlayout/work.sh"
		elif has_output DP-3-2 && has_output DP-3-3; then
			log "Home setup detected (DP-3-2 + DP-3-3)"
			"$HOME/.screenlayout/home.sh"
		elif has_output DP-1-2 && has_output DP-1-3; then
			log "Desk setup detected (DP-1-2 + DP-1-3)"
			display_cmd desk
		elif has_output eDP-1; then
			log "Laptop-only setup detected"
			display_cmd laptop
		else
			die "Unable to detect display configuration"
		fi
		;;
	home)
		# Home dual monitors + laptop panel
		[[ -x "$HOME/.screenlayout/home.sh" ]] || die "$HOME/.screenlayout/home.sh not found or not executable"
		"$HOME/.screenlayout/home.sh"
		log "Applied home display layout"
		;;
	work)
		# Work dual monitors + laptop panel
		[[ -x "$HOME/.screenlayout/work.sh" ]] || die "$HOME/.screenlayout/work.sh not found or not executable"
		"$HOME/.screenlayout/work.sh"
		log "Applied work display layout"
		;;
	desk)
		# External dual monitors + laptop panel
		has_output DP-1-2 || die "Output DP-1-2 not found"
		has_output DP-1-3 || die "Output DP-1-3 not found"
		has_output eDP-1 || die "Output eDP-1 not found"

		xrandr \
			--output DP-1-2 --primary --mode 1920x1080 --pos 0x0 --rotate normal \
			--output DP-1-3 --mode 1920x1080 --pos 1920x0 --rotate normal \
			--output eDP-1 --mode 1920x1080 --pos 960x1080 --rotate normal
		;;
	laptop)
		# Laptop only
		has_output eDP-1 || die "Output eDP-1 not found"

		xrandr \
			--output eDP-1 --primary --auto \
			--output DP-1-2 --off \
			--output DP-1-3 --off
		;;
	off)
		# Turn off externals
		xrandr --output DP-1-2 --off --output DP-1-3 --off
		;;
	*)
		die "Usage: i3ctl display {auto|home|work|desk|laptop|off}"
		;;
	esac
}
