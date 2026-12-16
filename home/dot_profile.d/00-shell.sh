# Default to emacs editing mode; toggle vi mode on demand with `vimode`.
set -o emacs
bind 'set show-mode-in-prompt off'
# Ctrl+L clears screen in vi keymaps too (not bound there by default).
bind -m vi-insert '"\C-l": clear-screen'
bind -m vi-command '"\C-l": clear-screen'
bind 'set vi-cmd-mode-string "\1\e[31m\2\1\e[0m\2 "'
bind 'set vi-ins-mode-string "\1\e[32m\2\1\e[0m\2 "'

vimode() {
  if [[ -o vi ]]; then
    set -o emacs
    bind 'set show-mode-in-prompt off'
  else
    set -o vi
    bind 'set show-mode-in-prompt on'
  fi
}

export EDITOR=nvim

TTY="$(tty)"
export GPG_TTY="$TTY"

SHELL_TYPE="bash"
export SHELL_TYPE
