#!/usr/bin/env bash
set -Eeuo pipefail

#   i3ctl system monitor   open/close btop in the floating popup
system_cmd() {
	case "${1:-}" in
	monitor) popup_toggle btop "System Monitor" btop ;;
	*) die "Usage: i3ctl system monitor" ;;
	esac
}
