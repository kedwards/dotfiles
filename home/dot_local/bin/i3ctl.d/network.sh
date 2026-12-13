#!/usr/bin/env bash
set -Eeuo pipefail

# Networking for i3: a rofi menu for Wi-Fi and VPNs, nmtui in a floating window
# for everything else (wired, editing connections). Built on nmcli.
#
#   i3ctl network menu   Wi-Fi on/off, nearby networks, VPNs, "Network settings…"
#   i3ctl network tui    open/close nmtui

# Nerd Font icons
NET_ICON_WIFI=(
	$'\U000f091f' # wifi strength 1
	$'\U000f0922' # wifi strength 2
	$'\U000f0925' # wifi strength 3
	$'\U000f0928' # wifi strength 4
)
NET_ICON_LOCK=$''
NET_ICON_VPN=$''      # shield
NET_ICON_SETTINGS=$'' # cog
NET_ICON_POWER=$''

# nmtui in Tokyo Night: newt only knows the 16 terminal colours, which the popup's
# Alacritty palette maps to Tokyo Night.
NET_NEWT_COLORS='root=white,black border=blue,black window=white,black shadow=black,black title=blue,black button=black,blue actbutton=black,cyan compactbutton=white,black checkbox=white,black actcheckbox=black,blue entry=white,black disentry=brightblack,black label=white,black listbox=white,black sellistbox=blue,black actlistbox=black,blue actsellistbox=black,blue textbox=white,black acttextbox=black,blue emptyscale=,brightblack fullscale=,blue helpline=white,black roottext=white,black'

_net_notify() {
	log "$1"
	command -v notify-send >/dev/null &&
		notify-send -t 3000 -h string:x-dunst-stack-tag:network "Network" "$1"
	return 0
}

_net_wifi_on() {
	[[ $(nmcli radio wifi) == enabled ]]
}

# Nearby networks, strongest first, one per SSID (bands merged), hidden ones
# skipped: "ssid<TAB>signal<TAB>security (-- if open)<TAB>in-use(yes/no)"
_net_networks() {
	# SSID last, so colons inside it survive the split; -e no keeps it unescaped.
	nmcli -t -e no -f SIGNAL,SECURITY,IN-USE,SSID dev wifi list --rescan auto 2>/dev/null |
		awk -F: '
			{
				ssid = $4
				for (i = 5; i <= NF; i++) ssid = ssid ":" $i
				if (ssid == "") next
				use = ($3 == "*") ? "yes" : "no"
				if (!(ssid in sig) || $1 + 0 > sig[ssid]) { sig[ssid] = $1 + 0; sec[ssid] = $2 }
				if (use == "yes") inuse[ssid] = 1
			}
			END {
				# "--" for open networks: read with a tab IFS would collapse an empty field.
				for (s in sig) printf "%s\t%d\t%s\t%s\n", s, sig[s], (sec[s] == "" ? "--" : sec[s]), (s in inuse) ? "yes" : "no"
			}
		' | sort -t $'\t' -k4,4r -k2,2nr
}

# Saved Wi-Fi profile name for SSID $1, if any.
_net_saved_profile() {
	local name type
	while IFS=: read -r name type; do
		[[ $type == 802-11-wireless ]] || continue
		if [[ $(nmcli -g 802-11-wireless.ssid con show "$name" 2>/dev/null) == "$1" ]]; then
			printf '%s' "$name"
			return 0
		fi
	done < <(nmcli -t -e no -f NAME,TYPE con show)
	return 0
}

_net_password() {
	rofi -dmenu -password -p "Password for $1" \
		-theme "$HOME/.config/i3/rofi/powerprofiles.rasi" \
		-theme-str 'window { width: 440px; } mainbox { children: [ inputbar ]; }' </dev/null
}

# Connect to SSID $1 (security $2), or disconnect if already connected ($3 = yes).
_net_toggle_wifi() {
	local ssid="$1" security="$2" connected="$3" profile password
	if [[ $connected == yes ]]; then
		if nmcli con down id "$ssid" >/dev/null 2>&1 || nmcli dev disconnect "$(_net_wifi_device)" >/dev/null 2>&1; then
			_net_notify "Disconnected from $ssid"
		else
			_net_notify "Could not disconnect from $ssid"
		fi
		return 0
	fi

	profile="$(_net_saved_profile "$ssid")"
	_net_notify "Connecting to $ssid…"
	if [[ -n $profile ]]; then
		if nmcli con up id "$profile" >/dev/null 2>&1; then
			_net_notify "Connected to $ssid"
			return 0
		fi
		# Saved but failing (e.g. the password changed): fall through and ask.
		[[ -n $security ]] || { _net_notify "Could not connect to $ssid"; return 0; }
	fi

	if [[ -n $security ]]; then
		password="$(_net_password "$ssid")" || return 0
		[[ -n $password ]] || return 0
		if nmcli dev wifi connect "$ssid" password "$password" >/dev/null 2>&1; then
			_net_notify "Connected to $ssid"
		else
			_net_notify "Could not connect to $ssid (wrong password?)"
		fi
	elif nmcli dev wifi connect "$ssid" >/dev/null 2>&1; then
		_net_notify "Connected to $ssid"
	else
		_net_notify "Could not connect to $ssid"
	fi
}

_net_wifi_device() {
	nmcli -t -f DEVICE,TYPE dev | awk -F: '$2 == "wifi" { print $1; exit }'
}

# VPN and WireGuard profiles: "name<TAB>active(yes/no)"
_net_vpns() {
	nmcli -t -e no -f NAME,TYPE,ACTIVE con show |
		awk -F: '$2 == "vpn" || $2 == "wireguard" { printf "%s\t%s\n", $1, $3 }'
}

_net_toggle_vpn() {
	local name="$1" active="$2"
	if [[ $active == yes ]]; then
		if nmcli con down id "$name" >/dev/null 2>&1; then
			_net_notify "VPN $name disconnected"
		else
			_net_notify "Could not disconnect VPN $name"
		fi
	elif nmcli con up id "$name" >/dev/null 2>&1; then
		_net_notify "VPN $name connected"
	else
		_net_notify "Could not connect VPN $name"
	fi
}

_net_radio() {
	if nmcli radio wifi "$1" >/dev/null 2>&1; then
		_net_notify "Wi-Fi turned $1"
	else
		_net_notify "Could not turn Wi-Fi $1"
	fi
}

_net_menu() {
	require rofi
	local -a rows actions
	local ssid signal security connected icon level name active choice row

	if _net_wifi_on; then
		while IFS=$'\t' read -r ssid signal security connected; do
			level=$((signal >= 75 ? 3 : signal >= 50 ? 2 : signal >= 25 ? 1 : 0))
			icon="${NET_ICON_WIFI[$level]}"
			row="$icon  $ssid"
			[[ -n $security && $security != "--" ]] && row+="  $NET_ICON_LOCK"
			[[ $connected == yes ]] && row+="  · connected"
			rows+=("$row")
			[[ $security == "--" ]] && security=""
			actions+=("wifi"$'\t'"$ssid"$'\t'"$security"$'\t'"$connected")
		done < <(_net_networks)
	fi
	while IFS=$'\t' read -r name active; do
		row="$NET_ICON_VPN  $name"
		[[ $active == yes ]] && row+="  · connected"
		rows+=("$row")
		actions+=("vpn"$'\t'"$name"$'\t'"$active")
	done < <(_net_vpns)
	rows+=("$NET_ICON_SETTINGS  Network settings…")
	actions+=("tui")
	if _net_wifi_on; then
		rows+=("$NET_ICON_POWER  Turn Wi-Fi off")
		actions+=("off")
	else
		rows+=("$NET_ICON_POWER  Turn Wi-Fi on")
		actions+=("on")
	fi

	choice="$(printf '%s\n' "${rows[@]}" |
		rofi -dmenu -i -p "Network" -format i \
			-theme "$HOME/.config/i3/rofi/powerprofiles.rasi" \
			-theme-str "window { width: 480px; } listview { lines: $((${#rows[@]} > 10 ? 10 : ${#rows[@]})); }")" || return 0
	[[ $choice =~ ^[0-9]+$ ]] || return 0

	case "${actions[$choice]}" in
	on) _net_radio on ;;
	off) _net_radio off ;;
	tui) _net_tui ;;
	wifi*)
		IFS=$'\t' read -r _ ssid security connected <<<"${actions[$choice]}"
		_net_toggle_wifi "$ssid" "$security" "$connected"
		;;
	vpn*)
		IFS=$'\t' read -r _ name active <<<"${actions[$choice]}"
		_net_toggle_vpn "$name" "$active"
		;;
	esac
}

_net_tui() {
	popup_toggle nmtui "Network" env NEWT_COLORS="$NET_NEWT_COLORS" nmtui
}

network_cmd() {
	require nmcli
	case "${1:-}" in
	menu) _net_menu ;;
	tui) _net_tui ;;
	*) die "Usage: i3ctl network {menu|tui}" ;;
	esac
}
