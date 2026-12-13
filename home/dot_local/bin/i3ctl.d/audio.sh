#!/usr/bin/env bash
set -Eeuo pipefail

# Nerd Font icons for an output, by its active port
AUDIO_ICON_HEADPHONES=$''
AUDIO_ICON_MONITOR=$''
AUDIO_ICON_SPEAKER=$''

# Sinks that can play, one per line: "name<TAB>label<TAB>icon". Skips any
# whose active port is "not available" (HDMI with no audio-capable monitor, an
# empty headphone jack): PipeWire won't keep those as default, so switching to
# one gets stuck there.
_audio_sinks() {
	LC_ALL=C pactl list sinks | awk \
		-v hp="$AUDIO_ICON_HEADPHONES" -v mon="$AUDIO_ICON_MONITOR" -v spk="$AUDIO_ICON_SPEAKER" '
		function flush(   label, icon) {
			if (name != "" && !(port in dead)) {
				# "Meteor Lake-P HD Audio Controller HDMI / DisplayPort 2 Output"
				# -> "HDMI / DisplayPort 2"; "USB Audio Analog Stereo" -> "USB Audio"
				label = desc
				sub(/^.*Controller /, "", label)
				sub(/ Analog Stereo$/, "", label)
				sub(/ Output$/, "", label)
				icon = spk
				if (port ~ /[Hh]eadphone/) icon = hp
				else if (port ~ /HDMI|DisplayPort|hdmi/) icon = mon
				print name "\t" label "\t" icon
			}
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

# Make sink $1 the default and move every playing stream to it.
_audio_use() {
	local name="$1" label="$2" input
	pactl set-default-sink "$name"
	while read -r input _; do
		pactl move-sink-input "$input" "$name"
	done < <(pactl list short sink-inputs)

	log "Audio output: $label"
	command -v notify-send >/dev/null &&
		notify-send -t 2000 -h string:x-dunst-stack-tag:audio-output "Audio output" "$label"
	return 0
}

# Fill names/labels/icons with the usable sinks and set cur to the default's
# index (-1 if the default isn't usable).
_audio_load() {
	local name label icon i=0 current
	names=() labels=() icons=()
	cur=-1
	current="$(pactl get-default-sink)"
	while IFS=$'\t' read -r name label icon; do
		names+=("$name")
		labels+=("$label")
		icons+=("$icon")
		[[ $name == "$current" ]] && cur=$i
		i=$((i + 1))
	done < <(_audio_sinks)
	((${#names[@]} > 0)) || die "No audio output available"
}

# Cycle to the next usable output.
_audio_switch() {
	local -a names labels icons
	local cur next
	_audio_load
	next=$(((cur + 1) % ${#names[@]}))
	_audio_use "${names[$next]}" "${labels[$next]}"
}

# Pick an output with rofi; the current one is preselected.
_audio_menu() {
	require rofi
	local -a names labels icons
	local cur i choice
	_audio_load

	choice="$(for i in "${!names[@]}"; do
		printf '%s  %s\n' "${icons[$i]}" "${labels[$i]}"
	done | rofi -dmenu -i -p "Audio output" -format i -selected-row "$((cur < 0 ? 0 : cur))" \
		-theme "$HOME/.config/i3/rofi/powerprofiles.rasi" \
		-theme-str "window { width: 440px; } listview { lines: ${#names[@]}; }")" || return 0

	[[ $choice =~ ^[0-9]+$ ]] && _audio_use "${names[$choice]}" "${labels[$choice]}"
	return 0
}

# Open the wiremix mixer in a floating Tokyo Night window, or close it if open.
_audio_mixer() {
	require wiremix
	require i3-msg
	if grep -q '"class":"wiremix"' <<<"$(i3-msg -t get_tree)"; then
		i3-msg -q '[class="^wiremix$"] kill'
	else
		setsid alacritty --class wiremix --title "Volume Control" \
			--config-file "$HOME/.config/wiremix/alacritty.toml" -e wiremix </dev/null &>/dev/null &
	fi
}

# Current output as "<icon> <label>", for the polybar output module.
_audio_current() {
	local -a names labels icons
	local cur
	_audio_load
	if ((cur < 0)); then
		echo "$AUDIO_ICON_SPEAKER ?"
	else
		echo "${icons[$cur]} ${labels[$cur]}"
	fi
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
	switch)
		_audio_switch
		;;
	menu)
		_audio_menu
		;;
	current)
		_audio_current
		;;
	mixer)
		_audio_mixer
		;;
	*)
		die "Usage: i3ctl audio {up [STEP]|down [STEP]|mute|mic-mute|switch|menu|mixer|current}"
		;;
	esac
}
