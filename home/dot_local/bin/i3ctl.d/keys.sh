#!/usr/bin/env bash
set -Eeuo pipefail

# Searchable list of i3 keybindings, read from the config so it can't go stale.
# Each binding is listed under the nearest "# Heading" comment above it; bindings
# inside modes (resize) are left out.
keys_list() {
	awk '
		/^[[:space:]]*#/ {
			if (depth == 0) {
				h = $0
				sub(/^[[:space:]]*#+[[:space:]]*/, "", h)
				# Skip commented-out config lines; keep real headings.
				if (h != "" && h !~ /^(bindsym|bindcode|exec|for_window|set) /) heading = h
			}
			next
		}
		/\{[[:space:]]*$/ { depth++; next }
		/^[[:space:]]*\}/ { depth--; next }
		depth == 0 && $1 == "bindsym" {
			# Skip bindsym flags (--whole-window, --release, ...) to reach the key.
			i = 2
			while ($i ~ /^--/) i++
			key = $i
			for (j = 1; j <= i; j++) $j = ""
			cmd = $0
			sub(/^[[:space:]]+/, "", cmd)
			gsub(/--no-startup-id /, "", cmd)
			sub(/^exec /, "", cmd)
			gsub(/number \$ws/, "", cmd)
			gsub(/\$mod/, "Mod", key)
			gsub(/Return/, "Enter", key)
			gsub(/semicolon/, ";", key)
			gsub(/grave/, "`", key)
			gsub(/button4/, "ScrollUp", key)
			gsub(/button5/, "ScrollDown", key)
			if (heading != shown) {
				printf "── %s ──\n", heading
				shown = heading
			}
			printf "  %-30s %s\n", key, cmd
		}
	' "$@"
}

keys_cmd() {
	require rofi

	local dir="$HOME/.config/i3/conf.d"
	local -a files=("$dir"/*.conf)
	[[ -e ${files[0]} ]] || die "No i3 config found in $dir"

	keys_list "${files[@]}" |
		rofi \
			-dmenu \
			-i \
			-p "Keybindings" \
			-theme "$HOME/.config/i3/rofi/showkeys.rasi" >/dev/null || true
}
