__load_docker_tools() {
	source "$HOME/.local/bin/docker-tools"
	unset -f __load_docker_tools
}

alias dpp='__load_docker_tools; pull_push'
alias l='ls -laF'

up() {
	local count="${1:-1}"
	local path=""

	# Validate input is a positive integer
	if ! [[ "$count" =~ ^[0-9]+$ ]] || [ "$count" -lt 1 ]; then
		echo "Usage: up <positive-number>" >&2
		return 1
	fi

	for ((i = 0; i < count; i++)); do
		path+="../"
	done

	cd "$path" || return
}

# Load SSH keys stored in 1Password into the running ssh-agent, for use without
# the 1Password desktop app. Signs in to the op CLI first if needed.
#   opssh             load every "SSH Key" item
#   opssh <title>...  load only the named items
if command -v op &>/dev/null; then
	opssh() {
		local items id vault title want match loaded=0
		op whoami &>/dev/null || eval "$(op signin)" || return
		items="$(op item list --categories "SSH Key" --format json)" || return
		while IFS=$'\t' read -r id vault title; do
			match=$((! $#))
			for want in "$@"; do
				[[ "$title" == "$want" ]] && match=1
			done
			((match)) || continue
			if op read "op://$vault/$id/private key?ssh-format=openssh" | ssh-add -q -; then
				echo "Added: $title"
				((loaded++))
			fi
		done < <(jq -r '.[] | [.id, .vault.id, .title] | @tsv' <<<"$items")
		if ((! loaded)); then
			echo "No SSH keys loaded" >&2
			return 1
		fi
	}
fi

alias awsl='aws --endpoint-url http://localhost:4566 --profile floci'

if command -v docker &>/dev/null; then
	# Container Analysis
	alias dive="docker run -ti --rm -v /var/run/docker.sock:/var/run/docker.sock wagoodman/dive"

	# Container Management
	# Stop All containers
	dsa() {
		local containers
		mapfile -t containers < <(docker ps -a -q 2>/dev/null)
		if ((${#containers[@]})); then docker stop "${containers[@]}"; else echo "No containers to stop"; fi
	}
	# Remove All containers
	dra() {
		local containers
		mapfile -t containers < <(docker ps -a -q 2>/dev/null)
		if ((${#containers[@]})); then docker rm "${containers[@]}"; else echo "No containers to remove"; fi
	}

	# Image Management
	# Remove Dangling images
	drd() {
		local imgs
		mapfile -t imgs < <(docker images -f "dangling=true" -q 2>/dev/null)
		if ((${#imgs[@]})); then docker rmi -f "${imgs[@]}"; else echo "No dangling images to remove"; fi
	}
	# Remove Images
	dri() {
		local imgs
		mapfile -t imgs < <(docker images -q 2>/dev/null)
		if ((${#imgs[@]})); then docker rmi "${imgs[@]}"; else echo "No images to remove"; fi
	}

	# Container Information
	# Docker IP address
	dip() {
		if [[ $# -ne 1 ]]; then
			echo "Usage: dip <container_name_or_id>" >&2
			return 1
		fi
		docker inspect -f "{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}" "$1"
	}
fi

# Nerd Font helpers: inf, rnf, lnf
[ -r "$HOME/.local/bin/fonts" ] && source "$HOME/.local/bin/fonts"

if command -v eza &>/dev/null; then
	alias ls='eza -lh --group-directories-first --icons=auto'
	alias lsa='ls -a'
	alias lt='eza --tree --level=2 --long --icons --git'
	alias lta='lt -a'
fi
