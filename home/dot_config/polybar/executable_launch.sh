#!/usr/bin/env bash
# Start one polybar per connected monitor; the primary monitor's bar holds the tray.
# Run by i3 (exec_always) and by `i3ctl display` after a layout change.
set -u

run="${XDG_RUNTIME_DIR:-/tmp}"

# Serialise: i3 startup and `i3ctl display auto` can both call this at login.
exec 9>"$run/polybar-launch.lock"
flock 9

pkill -x polybar
while pgrep -x polybar >/dev/null; do sleep 0.1; done

# Hardware names the modules need, so the config holds no machine-specific values.
for p in /sys/class/power_supply/*; do
	case "$(cat "$p/type" 2>/dev/null)" in
	Battery) : "${BATTERY:=${p##*/}}" ;;
	Mains) : "${ADAPTER:=${p##*/}}" ;;
	esac
done
for b in /sys/class/backlight/*; do
	[ -e "$b" ] && : "${BACKLIGHT:=${b##*/}}"
done
export BATTERY ADAPTER BACKLIGHT

mapfile -t monitors < <(polybar --list-monitors)
primary="$(printf '%s\n' "${monitors[@]}" | awk -F: '/primary/ {print $1; exit}')"
[ -n "$primary" ] || primary="${monitors[0]%%:*}"

for line in "${monitors[@]}"; do
	m="${line%%:*}"
	bar=secondary
	[ "$m" = "$primary" ] && bar=main
	# 9>&- so the bars don't hold the lock.
	MONITOR="$m" setsid polybar --reload "$bar" </dev/null >"$run/polybar-$m.log" 2>&1 9>&- &
done
