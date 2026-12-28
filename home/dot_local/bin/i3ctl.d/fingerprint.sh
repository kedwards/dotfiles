#!/usr/bin/env bash
set -Eeuo pipefail

# Finger unlock for i3lock; sourced by lock.sh. Enrolling, testing and removing
# fingers live in Quickshell's FingerprintPanel.qml.

# Loop fprintd-verify until a finger matches (exit 0). For i3ctl lock, which
# runs it beside i3lock and sends TERM if the password unlocks first; the trap
# stops the running fprintd-verify too, so the reader is free again for sudo.
# Every result goes to the journal: journalctl -t i3ctl-fingerprint
_fp_watch() {
	local out result last="" start vpid=""
	out="$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/i3ctl-fpwatch.XXXXXX")"
	trap '[[ -n $vpid ]] && kill "$vpid" 2>/dev/null
		_fp_log "stopped without a match; last wait $((SECONDS - ${start:-SECONDS}))s, $(_fp_retries "$out") unreadable scans"
		rm -f "$out"; exit 1' TERM INT
	_fp_log "waiting for a finger"
	while :; do
		start=$SECONDS
		# stdbuf: keep the output written so far if the trap stops it mid-wait.
		stdbuf -oL fprintd-verify "$USER" >"$out" 2>&1 &
		vpid=$!
		wait "$vpid" || true
		vpid=""
		result="$(sed -n 's/^Verify result: \(.*\) (done)$/\1/p' "$out")"
		if [[ -n $result ]]; then
			_fp_log "$result after $((SECONDS - start))s, $(_fp_retries "$out") unreadable scans"
			last=""
		else
			# An error, such as the reader being in use, repeats every second: log it once.
			result="$(tail -n1 "$out")"
			[[ $result == "$last" ]] || _fp_log "error: ${result:-no output from fprintd-verify}"
			last="$result"
		fi
		if [[ $result == verify-match ]]; then
			rm -f "$out"
			return 0
		fi
		sleep 1
	done
}

_fp_log() { logger -t i3ctl-fingerprint -- "$1" || true; }

# Scans in the fprintd-verify output $1 that the reader couldn't use.
_fp_retries() { grep -c '(not done)$' "$1" || true; }
