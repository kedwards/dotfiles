#!/usr/bin/env bash
set -Eeuo pipefail

audio_cmd() {
	require pactl

	# Volume step in percent: i3ctl audio up|down [STEP]
	local step="${2:-1}"
	[[ $step =~ ^[0-9]+$ ]] || die "Volume step must be a whole number: $step"

	# Sinks that can play: "name<TAB>description", skipping any whose active
	# port is "not available" (HDMI with no audio-capable monitor, an empty
	# headphone jack). PipeWire won't keep those as default, so cycling onto
	# one gets stuck there.
	usable_sinks() {
		LC_ALL=C pactl list sinks | awk '
			function flush() {
				if (name != "" && !(port in dead)) print name "\t" desc
				name = ""; desc = ""; port = ""; delete dead
			}
			/^Sink #/ { flush() }
			/^\tName: / { name = $2 }
			/^\tDescription: / { desc = substr($0, index($0, ": ") + 2) }
			/^\t\t[^\t].*\)$/ && /not available\)$/ {
				p = $0
				sub(/^\t\t/, "", p)
				dead[substr(p, 1, index(p, ": ") - 1)] = 1
			}
			/^\tActive Port: / { port = substr($0, index($0, ": ") + 2) }
			END { flush() }
		'
	}

	switch_sink() {
		local -a names descs
		local current next=0 i name desc input
		current="$(pactl get-default-sink)"
		while IFS=$'\t' read -r name desc; do
			names+=("$name")
			descs+=("$desc")
		done < <(usable_sinks)

		((${#names[@]} > 0)) || die "No audio output available"

		# Next after the current default; the first one if the default is unusable.
		for i in "${!names[@]}"; do
			if [[ ${names[$i]} == "$current" ]]; then
				next=$(((i + 1) % ${#names[@]}))
				break
			fi
		done

		pactl set-default-sink "${names[$next]}"
		while read -r input _; do
			pactl move-sink-input "$input" "${names[$next]}"
		done < <(pactl list short sink-inputs)

		log "Audio output: ${descs[$next]}"
		command -v notify-send >/dev/null &&
			notify-send -t 2000 -h string:x-dunst-stack-tag:audio-output "Audio output" "${descs[$next]}"
		return 0
	}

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
	switch)
		switch_sink
		;;
	*)
		die "Usage: i3ctl audio {up [STEP]|down [STEP]|mute|mic-mute|switch}"
		;;
	esac
}
