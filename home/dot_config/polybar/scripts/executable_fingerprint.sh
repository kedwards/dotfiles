#!/usr/bin/env bash
# Polybar: fingerprint glyph as in the Quickshell bar, accent blue while
# enrolling or testing. Prints nothing (module hidden) without a reader.
icon=$'\U000f0237'
case "$(~/.local/bin/i3ctl fingerprint status 2>/dev/null)" in
busy) echo "%{F#7aa2f7}$icon%{F-}" ;;
idle) echo "$icon" ;;
*) echo ;;
esac
