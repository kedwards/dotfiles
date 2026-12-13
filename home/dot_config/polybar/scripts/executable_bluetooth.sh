#!/usr/bin/env bash
# Polybar: Bluetooth glyph as in the Quickshell bar: dim when off, plain when on,
# a connected glyph while a device is connected. Hidden without an adapter.
IFS=$'\t' read -r state names < <(~/.local/bin/i3ctl bluetooth status 2>/dev/null)
case "$state" in
off) echo "%{F#565f89}󰂲%{F-}" ;;
on) [ -n "$names" ] && echo "󰂱" || echo "󰂯" ;;
*) echo ;;
esac
