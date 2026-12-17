export PROFILE_CACHE_DIR="${PROFILE_CACHE_DIR:-$HOME/.cache}"
export PYTHON_VENV_DIR="${PYTHON_VENV_DIR:-$HOME/.venv}"
command -v mise >/dev/null && eval "$(mise activate bash)"
# 1Password's SSH agent when the desktop app is running, for tools that ignore
# IdentityAgent in ~/.ssh/config (ssh-copy-id, git signing). ssh-add exits 2 only
# when it can't reach the agent, so a stale socket left by a quit app is skipped.
# Without the app, use the session agent (gcr) and stop `op` from waiting on the
# app; load keys with `opssh` (90-aliases.sh). The 1Password path is replaced even
# when inherited, since a session started while the app ran passes it to every shell.
op_agent_rc=2
if [ -S "$HOME/.1password/agent.sock" ]; then
	SSH_AUTH_SOCK="$HOME/.1password/agent.sock" ssh-add -l >/dev/null 2>&1
	op_agent_rc=$?
fi
if [ "$op_agent_rc" -ne 2 ]; then
	export SSH_AUTH_SOCK="$HOME/.1password/agent.sock"
else
	export OP_BIOMETRIC_UNLOCK_ENABLED=false
	if [ "${SSH_AUTH_SOCK:-}" = "$HOME/.1password/agent.sock" ] || [ ! -S "${SSH_AUTH_SOCK:-}" ]; then
		gcr_sock="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/gcr/ssh"
		if [ -S "$gcr_sock" ]; then export SSH_AUTH_SOCK="$gcr_sock"; else unset SSH_AUTH_SOCK; fi
		unset gcr_sock
	fi
fi
unset op_agent_rc
