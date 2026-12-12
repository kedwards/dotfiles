export PROFILE_CACHE_DIR="${PROFILE_CACHE_DIR:-$HOME/.cache}"
export PYTHON_VENV_DIR="${PYTHON_VENV_DIR:-$HOME/.venv}"
command -v mise >/dev/null && eval "$(mise activate bash)"
# 1Password's SSH agent when the desktop app is running, for tools that ignore
# IdentityAgent in ~/.ssh/config (ssh-copy-id, git signing). ssh-add exits 2 only
# when it can't reach the agent, so a stale socket left by a quit app is skipped.
# Without the app, keep the session agent (gcr) and stop `op` from waiting on the
# app; load keys with `opssh` (90-aliases.sh).
if [ -S "$HOME/.1password/agent.sock" ] &&
	{ SSH_AUTH_SOCK="$HOME/.1password/agent.sock" ssh-add -l >/dev/null 2>&1; [ $? -ne 2 ]; }; then
	export SSH_AUTH_SOCK="$HOME/.1password/agent.sock"
else
	export OP_BIOMETRIC_UNLOCK_ENABLED=false
fi
