#!/bin/bash

# Install the Warp Agent CLI (links ~/.local/bin/warp; self-updates afterwards)
[[ -x "$HOME/.warp/tui/current/warp-tui-stable" ]] && exit 0

curl -fsSL https://app.warp.dev/download/agent-cli | bash
