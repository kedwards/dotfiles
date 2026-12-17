# Dotfiles

## Overview

Dotfiles, managed with [Chezmoi](https://www.chezmoi.io/).

**IMPORTANT:** While many dotfile repositories are designed to be forked, mine are not. These are customized for my personal use and likely contain many things you won't need or want to use. Posting publicly so you can see how I manage my dotfiles and maybe get some ideas for how to manage your own.

The actual dotfiles exist under the [`home`](https://github.com/kedwards/dotfiles/tree/main/home) directory specified in the [`.chezmoiroot`](https://github.com/kedwards/dotfiles/blob/main/.chezmoiroot).
See [.chezmoiroot - chezmoi](https://www.chezmoi.io/reference/special-files-and-directories/chezmoiroot/) more detail on the setting.

## Install

-   [Chezmoi](https://www.chezmoi.io/)

**Ensure required software is installed before proceeding.** There are many ways to install Chezmoi. Check the [official documentation](https://www.chezmoi.io/install/) for the most up-to-date instructions.

## Testing

```bash
docker build -t chezmoi . --build-arg USERNAME="$(whoami)"
docker run -it -v "$(pwd):/home/$(whoami)/.local/share/chezmoi" chezmoi /bin/bash --login
```

### Linting

CI's shell, Lua and TOML checks run from `mise.toml`, which pins the tool versions.

```bash
mise trust && mise install
mise run lint                          # same checks as CI
mise run fmt                           # fix formatting in place
git config core.hooksPath .githooks    # lint before each commit
```

## First Run

To install chezmoi and these dotfiles in a single command run the following:

```bash
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply kedwards
```

### Debian with Hyprland

-   In the Debian installer, leave every desktop environment unticked and keep your user in the `sudo` group (leave the root password empty, or `usermod -aG sudo <user>` as root). The package scripts use `sudo apt-get`.
-   Choose `hyprland` at the **Desktop** prompt. Logging in on tty1 then starts Hyprland. Hyprland and Quickshell only exist in Debian testing (forky), so the system must be on forky; the debian-sysinit ISO installs it.
-   If Wi-Fi was set up during install, it lives in `/etc/network/interfaces` and NetworkManager won't manage it, so the bar's Wi-Fi panel can't connect. Comment out the Wi-Fi stanza (keep `lo`), then reboot: the installer's `wpa_supplicant` (`ifup@<wifi>.service`) keeps holding the card until then, and NetworkManager reports Wi-Fi as unavailable. Reconnect from the panel or `nmtui`.

### Ubuntu Server

-   Install Ubuntu Server with no extras, then `sudo apt update && sudo apt upgrade -y` and run the First Run command above. Ubuntu takes the Debian path; the package scripts enable `universe` and swap in Ubuntu package names.
-   Hyprland needs Ubuntu 26.10 or later. 26.04 is i3 only: its Hyprland (0.53) is older than `hyprland.lua` needs and it has no Quickshell, so the **Desktop** prompt offers `none` or `i3` and a saved `hyprland`/`both` is treated as `i3`.
-   Answer **Work machine** (`work` in the chezmoi data) to include work-only files.

### Login screen

-   Every desktop logs in through greetd, which replaces any other display manager (LightDM, SDDM): the Quickshell greeter, or tuigreet on Ubuntu 26.04 (no Quickshell). With `both`, pick the session under the password field (click it, or press Up/Down).

To change the desktop on an existing machine: `chezmoi init --prompt` (answer the prompts again), `chezmoi apply`, then reboot.

## Daily Usage

After Chezmoi is installed, use the following commands.

```bash
# Initialize chezmoi configuration and apply the dotfiles (first run)
chezmoi init kedwards

# Check for common problems.
chezmoi doctor

# Update dotfiles from the source directory.
chezmoi apply

# Pull the latest changes from your remote repo and runs chezmoi apply.
chezmoi update
```
