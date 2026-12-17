#!/usr/bin/env bash
set -Eeuo pipefail

# Open the wiremix mixer in a floating window, or close it if open.
_audio_mixer() {
	popup_toggle wiremix "Volume Control" wiremix
}

audio_cmd() {
	require pactl

	# Volume step in percent: i3ctl audio up|down [STEP]
	local step="${2:-1}"
	[[ $step =~ ^[0-9]+$ ]] || die "Volume step must be a whole number: $step"

	case "${1:-}" in
	up)
		pactl set-sink-volume @DEFAULT_SINK@ +"${step}%"
		;;
	down)
		pactl set-sink-volume @DEFAULT_SINK@ -"${step}%"
		;;
	mute)
		pactl set-sink-mute @DEFAULT_SINK@ toggle
		;;
	mic-mute)
		pactl set-source-mute "$(pactl get-default-source)" toggle
		;;
	mixer)
		_audio_mixer
		;;
	*)
		die "Usage: i3ctl audio {up [STEP]|down [STEP]|mute|mic-mute|mixer}"
		;;
	esac
}
