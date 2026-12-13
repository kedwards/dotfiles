#!/usr/bin/env bash
set -Eeuo pipefail

# Bluetooth for i3: a rofi menu for everyday use (power, connect, disconnect),
# bluetui in a floating window for scanning and pairing, and a status line for
# the polybar pill. Built on bluetoothctl.
#
#   i3ctl bluetooth menu     power toggle, paired devices, "Pair new device…"
#   i3ctl bluetooth tui      open/close bluetui
#   i3ctl bluetooth status   "none", "off", "on" or "on<TAB>connected names"

# Nerd Font icons
BT_ICON=$''        # bluetooth
BT_ICON_POWER=$''  # power
BT_ICON_PAIR=$''   # plus

# bluetoothctl with a timeout, so a stuck daemon can't hang the bar or menu.
_bt() {
	timeout 5 bluetoothctl "$@" 2>/dev/null
}

_bt_has_adapter() {
	grep -q '^Controller ' <<<"$(_bt show)"
}

_bt_powered() {
	grep -q 'Powered: yes' <<<"$(_bt show)"
}

# Paired devices, one per line: "MAC<TAB>name<TAB>connected(yes/no)<TAB>icon"
_bt_devices() {
	local mac name info connected icon
	while read -r _ mac name; do
		[[ -n $mac ]] || continue
		info="$(_bt info "$mac")"
		connected=no
		grep -q 'Connected: yes' <<<"$info" && connected=yes
		case "$(sed -n 's/^\tIcon: //p' <<<"$info")" in
		audio-headset | audio-headphones) icon=$'' ;; # headphones
		audio-card) icon=$'' ;;                       # speaker
		input-keyboard) icon=$'' ;;                   # keyboard
		input-mouse | input-tablet) icon=$'' ;;       # pointer
		input-gaming) icon=$'' ;;                     # gamepad
		phone) icon=$'' ;;                            # mobile
		computer) icon=$'' ;;                         # laptop
		*) icon="$BT_ICON" ;;
		esac
		printf '%s\t%s\t%s\t%s\n' "$mac" "$name" "$connected" "$icon"
	done < <(_bt devices Paired)
}

_bt_notify() {
	log "$1"
	command -v notify-send >/dev/null &&
		notify-send -t 3000 -h string:x-dunst-stack-tag:bluetooth "Bluetooth" "$1"
	return 0
}

_bt_power() {
	# A soft rfkill block makes "power on" fail; lift it first.
	if [[ $1 == on ]] && command -v rfkill >/dev/null; then
		rfkill unblock bluetooth 2>/dev/null || true
	fi
	if _bt power "$1" >/dev/null; then
		_bt_notify "Turned $1"
	else
		_bt_notify "Could not turn $1"
	fi
}

# Connect if disconnected, disconnect if connected. Args: mac, name, connected
_bt_toggle_device() {
	local mac="$1" name="$2" connected="$3"
	if [[ $connected == yes ]]; then
		if _bt disconnect "$mac" >/dev/null; then
			_bt_notify "Disconnected $name"
		else
			_bt_notify "Could not disconnect $name"
		fi
	else
		_bt_notify "Connecting $name…"
		if grep -q 'Connection successful' <<<"$(timeout 20 bluetoothctl connect "$mac" 2>/dev/null)"; then
			_bt_notify "Connected $name"
		else
			_bt_notify "Could not connect $name"
		fi
	fi
}

_bt_menu() {
	require rofi
	_bt_has_adapter || die "No Bluetooth adapter found"

	local -a rows actions
	local mac name connected icon choice row=0
	if _bt_powered; then
		while IFS=$'\t' read -r mac name connected icon; do
			if [[ $connected == yes ]]; then
				rows+=("$icon  $name  · connected")
			else
				rows+=("$icon  $name")
			fi
			actions+=("device"$'\t'"$mac"$'\t'"$name"$'\t'"$connected")
		done < <(_bt_devices)
		rows+=("$BT_ICON_PAIR  Pair new device…")
		actions+=("pair")
		rows+=("$BT_ICON_POWER  Turn Bluetooth off")
		actions+=("off")
	else
		rows+=("$BT_ICON_POWER  Turn Bluetooth on")
		actions+=("on")
	fi

	choice="$(printf '%s\n' "${rows[@]}" |
		rofi -dmenu -i -p "Bluetooth" -format i -selected-row "$row" \
			-theme "$HOME/.config/i3/rofi/powerprofiles.rasi" \
			-theme-str "window { width: 440px; } listview { lines: ${#rows[@]}; }")" || return 0
	[[ $choice =~ ^[0-9]+$ ]] || return 0

	case "${actions[$choice]}" in
	on) _bt_power on ;;
	off) _bt_power off ;;
	pair) _bt_tui ;;
	device*)
		IFS=$'\t' read -r _ mac name connected <<<"${actions[$choice]}"
		_bt_toggle_device "$mac" "$name" "$connected"
		;;
	esac
}

_bt_tui() {
	popup_toggle bluetui "Bluetooth" bluetui
}

_bt_status() {
	if ! _bt_has_adapter; then
		echo none
	elif ! _bt_powered; then
		echo off
	else
		local names
		names="$(_bt devices Connected | cut -d' ' -f3- | paste -sd',' | sed 's/,/, /g')"
		if [[ -n $names ]]; then
			printf 'on\t%s\n' "$names"
		else
			echo on
		fi
	fi
}

bluetooth_cmd() {
	require bluetoothctl
	case "${1:-}" in
	menu) _bt_menu ;;
	tui) _bt_tui ;;
	status) _bt_status ;;
	*) die "Usage: i3ctl bluetooth {menu|tui|status}" ;;
	esac
}
