export PROFILE_CACHE_DIR="${PROFILE_CACHE_DIR:-$HOME/.cache}"
export PYTHON_VENV_DIR="${PYTHON_VENV_DIR:-$HOME/.venv}"
command -v mise >/dev/null && eval "$(mise activate bash)"

# Sign in to `op` directly instead of through the 1Password desktop app
export OP_BIOMETRIC_UNLOCK_ENABLED=false

# Fall back to the session's SSH agent (gcr) when none is set or its socket is
# gone; load keys with `opssh` (90-aliases.sh)
if [ ! -S "${SSH_AUTH_SOCK:-}" ]; then
	gcr_sock="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/gcr/ssh"
	if [ -S "$gcr_sock" ]; then export SSH_AUTH_SOCK="$gcr_sock"; else unset SSH_AUTH_SOCK; fi
	unset gcr_sock
fi
