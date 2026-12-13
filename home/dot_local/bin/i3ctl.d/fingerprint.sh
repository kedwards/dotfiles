#!/usr/bin/env bash
set -Eeuo pipefail

# Fingerprints for i3, the twin of Quickshell's FingerprintPanel.qml: enroll,
# test and remove fingers for login (greeter), unlock (i3ctl lock) and sudo.
# Talks to fprintd through its CLI; enroll and remove are polkit-protected, so
# the first one asks for your password in lxpolkit. Progress and results show
# as one dunst notification that updates in place.
#
#   i3ctl fingerprint menu     enrolled fingers, test, "Add a finger…"
#   i3ctl fingerprint status   "none" (no reader), "idle" or "busy", for polybar
#   i3ctl fingerprint watch    exit 0 once an enrolled finger matches (i3ctl lock)

FP_ICON=$'\U000f0237'   # fingerprint, as in the Quickshell panel
FP_ICON_BIN=$'\U000f01b4'
FP_ICON_ADD=$''
FP_ICON_TEST=$''
FP_FINGERS=(
	left-thumb left-index-finger left-middle-finger left-ring-finger left-little-finger
	right-thumb right-index-finger right-middle-finger right-ring-finger right-little-finger
)
FP_BUSY="${XDG_RUNTIME_DIR:-/tmp}/i3ctl-fingerprint-busy"

# "right-index-finger" -> "Right index"
_fp_label() {
	local s="${1%-finger}"
	s="${s/-/ }"
	printf '%s' "${s^}"
}

_fp_list() {
	fprintd-list "$USER" 2>/dev/null
}

_fp_has_reader() {
	grep -q '^Device at ' <<<"$(_fp_list)"
}

# Enrolled fingers, one per line ("right-index-finger").
_fp_enrolled() {
	sed -n 's/^ - #[0-9]*: \(\S*\)$/\1/p' <<<"$(_fp_list)"
}

# One notification, replaced in place; optional progress bar 0-100.
_fp_notify() {
	local body="$1" value="${2:-}"
	local -a hints=(-h string:x-dunst-stack-tag:fingerprint)
	[[ -n $value ]] && hints+=(-h "int:value:$value")
	command -v notify-send >/dev/null && notify-send -t 4000 "${hints[@]}" "Fingerprint" "$body"
	log "$body"
	return 0
}

_fp_busy() { touch "$FP_BUSY"; }
_fp_idle() { rm -f "$FP_BUSY"; }

_fp_enroll() {
	local finger="$1" label path stages stage=0 line result done=false
	label="$(_fp_label "$finger")"
	path="$(sed -n 's/^Device at \(\S*\)$/\1/p' <<<"$(_fp_list)")"
	stages="$(busctl get-property net.reactivated.Fprint "$path" \
		net.reactivated.Fprint.Device num-enroll-stages 2>/dev/null | awk '{ print $2 }')"
	[[ $stages =~ ^[0-9]+$ && $stages -gt 0 ]] || stages=0

	_fp_busy
	trap _fp_idle RETURN
	_fp_notify "$label · touch the sensor" 0
	# stdbuf: fprintd prints through stdio, which buffers a pipe until exit.
	while IFS= read -r line; do
		[[ $line =~ ^Enroll\ result:\ ([^[:space:]]+) ]] || continue
		result="${BASH_REMATCH[1]}"
		case "$result" in
		enroll-stage-passed)
			stage=$((stage + 1))
			if ((stages > 0)); then
				_fp_notify "$label · lift and touch again ($stage / $stages)" $((stage * 100 / stages))
			else
				_fp_notify "$label · lift and touch again ($stage)"
			fi
			;;
		enroll-completed) done=true; _fp_notify "$label enrolled" 100 ;;
		enroll-retry-scan) _fp_notify "$label · couldn't read that; touch again" ;;
		enroll-swipe-too-short | enroll-finger-not-centered) _fp_notify "$label · centre your finger and touch again" ;;
		enroll-remove-and-retry) _fp_notify "$label · lift your finger, then touch again" ;;
		enroll-duplicate) done=true; _fp_notify "That finger is already enrolled" ;;
		enroll-data-full) done=true; _fp_notify "The reader's storage is full" ;;
		*) done=true; _fp_notify "Enrollment failed ($result)" ;;
		esac
	done < <(stdbuf -oL fprintd-enroll -f "$finger" "$USER" 2>&1)
	$done || _fp_notify "Enrollment failed or was not authorized"
}

_fp_test() {
	local out
	_fp_busy
	trap _fp_idle RETURN
	_fp_notify "Touch the sensor to test"
	out="$(fprintd-verify "$USER" 2>&1 || true)"
	if grep -q 'verify-match' <<<"$out"; then
		_fp_notify "Match"
	elif grep -q 'verify-no-match' <<<"$out"; then
		_fp_notify "No match"
	else
		_fp_notify "Couldn't read a finger"
	fi
}

_fp_remove() {
	local finger="$1" label
	label="$(_fp_label "$finger")"
	if fprintd-delete "$USER" -f "$finger" >/dev/null 2>&1; then
		_fp_notify "$label removed"
	else
		_fp_notify "Couldn't remove $label (not authorized?)"
	fi
}

_fp_rofi() {
	local prompt="$1" lines="$2"
	rofi -dmenu -i -p "$prompt" -format i \
		-theme "$HOME/.config/i3/rofi/powerprofiles.rasi" \
		-theme-str "window { width: 440px; } listview { lines: $lines; }"
}

# Ten fingers, enrolled ones marked; picking a free one enrolls it.
_fp_add_menu() {
	local -a rows enrolled
	local f choice
	mapfile -t enrolled < <(_fp_enrolled)
	for f in "${FP_FINGERS[@]}"; do
		if grep -qxF "$f" <<<"$(printf '%s\n' "${enrolled[@]}")"; then
			rows+=("$FP_ICON  $(_fp_label "$f")  · enrolled")
		else
			rows+=("$FP_ICON_ADD  $(_fp_label "$f")")
		fi
	done
	choice="$(printf '%s\n' "${rows[@]}" | _fp_rofi "Add a finger" 10)" || return 0
	[[ $choice =~ ^[0-9]+$ ]] || return 0
	f="${FP_FINGERS[$choice]}"
	if grep -qxF "$f" <<<"$(printf '%s\n' "${enrolled[@]}")"; then
		_fp_notify "$(_fp_label "$f") is already enrolled"
	else
		_fp_enroll "$f"
	fi
}

# Picking an enrolled finger asks before removing it.
_fp_remove_menu() {
	local finger="$1" choice label
	label="$(_fp_label "$finger")"
	choice="$(printf '%s\n' "$FP_ICON_BIN  Remove ${label,}" "Cancel" | _fp_rofi "$label" 2)" || return 0
	[[ $choice == 0 ]] && _fp_remove "$finger"
	return 0
}

_fp_menu() {
	require rofi
	_fp_has_reader || die "No fingerprint reader found"
	[[ -e $FP_BUSY ]] && die "Fingerprint reader is busy"

	local -a rows actions enrolled
	local f choice
	mapfile -t enrolled < <(_fp_enrolled)
	for f in "${enrolled[@]}"; do
		rows+=("$FP_ICON  $(_fp_label "$f")")
		actions+=("remove $f")
	done
	if ((${#enrolled[@]} > 0)); then
		rows+=("$FP_ICON_TEST  Test fingerprint")
		actions+=("test")
	fi
	rows+=("$FP_ICON_ADD  Add a finger…")
	actions+=("add")

	choice="$(printf '%s\n' "${rows[@]}" | _fp_rofi "Fingerprints" "${#rows[@]}")" || return 0
	[[ $choice =~ ^[0-9]+$ ]] || return 0
	case "${actions[$choice]}" in
	test) _fp_test ;;
	add) _fp_add_menu ;;
	remove*) _fp_remove_menu "${actions[$choice]#remove }" ;;
	esac
}

_fp_status() {
	if ! _fp_has_reader; then
		echo none
	elif [[ -e $FP_BUSY ]]; then
		echo busy
	else
		echo idle
	fi
}

# Loop fprintd-verify until a finger matches (exit 0). For i3ctl lock, which
# runs it beside i3lock and sends TERM if the password unlocks first; the trap
# stops the running fprintd-verify too, so the reader is free again for sudo.
# Exits 1 straight away without a reader or enrolled finger.
_fp_watch() {
	[[ -n $(_fp_enrolled) ]] || return 1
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

fingerprint_cmd() {
	require fprintd-list
	case "${1:-}" in
	menu) _fp_menu ;;
	status) _fp_status ;;
	watch) _fp_watch ;;
	*) die "Usage: i3ctl fingerprint {menu|status|watch}" ;;
	esac
}
