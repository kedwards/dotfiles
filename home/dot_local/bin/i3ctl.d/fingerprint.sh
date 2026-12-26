#!/usr/bin/env bash
set -Eeuo pipefail

# Finger unlock for i3lock; sourced by lock.sh. Enrolling, testing and removing
# fingers live in Quickshell's FingerprintPanel.qml.

# Loop fprintd-verify until a finger matches (exit 0). For i3ctl lock, which
# runs it beside i3lock and sends TERM if the password unlocks first; the trap
# stops the running fprintd-verify too, so the reader is free again for sudo.
_fp_watch() {
	local out vpid=""
	out="$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/i3ctl-fpwatch.XXXXXX")"
	trap '[[ -n $vpid ]] && kill "$vpid" 2>/dev/null; rm -f "$out"; exit 1' TERM INT
	while :; do
		fprintd-verify "$USER" >"$out" 2>&1 &
		vpid=$!
		wait "$vpid" || true
		vpid=""
		if grep -q 'verify-match' "$out"; then
			rm -f "$out"
			return 0
		fi
		sleep 1
	done
}
