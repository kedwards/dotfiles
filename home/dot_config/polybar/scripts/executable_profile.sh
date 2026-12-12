#!/usr/bin/env bash
# Polybar: current power profile as a coloured icon; empty (module hidden)
# without power-profiles-daemon.
command -v powerprofilesctl >/dev/null || { echo; exit 0; }
case "$(powerprofilesctl get 2>/dev/null)" in
performance) echo "%{F#f7768e}%{F-}" ;;
balanced) echo "%{F#7aa2f7}%{F-}" ;;
power-saver) echo "%{F#9ece6a}%{F-}" ;;
*) echo "%{F#565f89}%{F-}" ;;
esac
