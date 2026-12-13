#!/usr/bin/env bash
# Polybar: current audio output as a coloured icon and a short name.
out="$(~/.local/bin/i3ctl audio current 2>/dev/null)" || exit 0
name="${out#* }"
((${#name} > 18)) && name="${name:0:17}…"
echo "%{F#e0af68}${out%% *}%{F-} $name"
