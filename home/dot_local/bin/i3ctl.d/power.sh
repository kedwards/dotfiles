#!/usr/bin/env bash
set -Eeuo pipefail

power_cmd() {
	require rofi
	require systemctl

	case "${1:-}" in
	profile)
		power_profile_menu
		;;
	"")
		power_menu
		;;
	*)
		die "Usage: i3ctl power [profile]"
		;;
	esac
}

# --------------------------------------------------
# Main power menu
# --------------------------------------------------
power_menu() {
	require i3-msg

	local theme="$HOME/.config/i3/rofi/powermenu.rasi"

	local cancel="  Cancel"
	local lock="  Lock"
	local logout="  Logout"
	local reboot="  Reboot"
	local shutdown="  Shutdown"
	local suspend="  Suspend"
	local hibernate="  Hibernate"

	local options
	options=$(
		printf "%s\n" \
			"$cancel" \
			"$lock" \
			"$logout" \
			"$reboot" \
			"$shutdown" \
			"$suspend" \
			"$hibernate"
	)

	local choice
	choice="$(printf "%s" "$options" |
		rofi -dmenu -i -p "Power Menu" -theme "$theme")"

	case "$choice" in
	"$lock")
		# Detach lock from this process tree so i3lock can handle input properly
		setsid "$HOME/.local/bin/i3ctl" lock </dev/null &>/dev/null &
		;;
	"$logout") i3-msg exit ;;
	"$reboot") systemctl reboot ;;
	"$shutdown") systemctl poweroff ;;
	"$suspend") systemctl suspend ;;
	"$hibernate") systemctl hibernate ;;
	*) exit 0 ;;
	esac
}

# --------------------------------------------------
# Power profile menu
# --------------------------------------------------
power_profile_menu() {
	require powerprofilesctl
	require rofi

	local theme="$HOME/.config/i3/rofi/powerprofiles.rasi"
	local current profile icon label row=0 i choice
	local -a profiles rows
	current="$(powerprofilesctl get 2>/dev/null || true)"
	mapfile -t profiles < <(powerprofilesctl list | awk -F: '/^[* ]*[a-zA-Z0-9-]+:$/ {gsub(/[* ]/, "", $1); print $1}')

	[[ ${#profiles[@]} -gt 0 ]] || die "No power profiles available"

	# Same Nerd Font icons as the polybar profile pill; current one preselected.
	for i in "${!profiles[@]}"; do
		profile="${profiles[$i]}"
		case "$profile" in
		performance) icon=$'\uf135' label="Performance" ;; # rocket
		balanced) icon=$'\uf24e' label="Balanced" ;;       # scale
		power-saver) icon=$'\uf06c' label="Power Saver" ;; # leaf
		*) icon=$'\uf0e7' label="$profile" ;;              # bolt
		esac
		rows+=("$icon  $label")
		[[ $profile == "$current" ]] && row=$i
	done

	choice="$(printf '%s\n' "${rows[@]}" |
		rofi -dmenu -i -p "Power Profile" -format i -selected-row "$row" \
			-theme "$theme")" || return 0
	[[ $choice =~ ^[0-9]+$ ]] || return 0

	powerprofilesctl set "${profiles[$choice]}"
	notify_if_available "Power Profile Changed" "New profile: ${profiles[$choice]}"
}

notify_if_available() {
	command -v notify-send >/dev/null 2>&1 || return 0
	notify-send -i dialog-information "$1" "$2"
}
