export PROFILE_CACHE_DIR="${PROFILE_CACHE_DIR:-$HOME/.cache}"
export PYTHON_VENV_DIR="${PYTHON_VENV_DIR:-$HOME/.venv}"
command -v mise >/dev/null && eval "$(mise activate bash)"
# 1Password's SSH agent, for tools that ignore IdentityAgent in ~/.ssh/config (ssh-copy-id, git signing).
[ -S "$HOME/.1password/agent.sock" ] && export SSH_AUTH_SOCK="$HOME/.1password/agent.sock"
