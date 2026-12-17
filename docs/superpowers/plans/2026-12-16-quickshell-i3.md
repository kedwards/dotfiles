# Quickshell bar under i3 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Run the existing Quickshell bar, panels and launcher under i3 (replacing polybar and the `i3ctl` rofi menus) while Hyprland keeps working, with per-monitor workspaces in both.

**Architecture:** A `Wm.qml` singleton detects Hyprland or i3 at startup and gives widgets one interface (workspaces, focus, mode, focus-grab). Widgets stop importing `Quickshell.Hyprland` directly. Quickshell is installed from the distro package, or built from source on Ubuntu 26.04 by a chezmoi script.

**Tech Stack:** Quickshell v0.3.x (QML, Qt6), `Quickshell.I3` / `Quickshell.Hyprland`, chezmoi templates, bash, i3 config.

**Spec:** `docs/superpowers/specs/2026-12-16-quickshell-i3-design.md`

## Global Constraints

- chezmoi source root is `home/` (`.chezmoiroot`). Work only in this worktree:
  `/home/kedwards/.local/share/opencode/worktree/b0020d/quickshell-i3`.
- **Never run `chezmoi add`/`chezmoi edit`** — autoCommit+autoPush would push to `main`.
  To try changes live: `chezmoi --source "$WT" apply <target>` (`WT` = worktree path).
  Commit with plain `git` in the worktree.
- i3 machines are Debian-family only (`is_debian and has_i3`); no Arch i3 path exists, so no Arch package change.
- Quickshell pin: `v0.3.2` (verify it is the latest stable tag at build time; if Qt on Ubuntu 26.04 is too old, use the newest tag that builds and note it in the script).
- Build failure on Ubuntu 26.04 must exit non-zero (abort apply). No polybar fallback.
- No compositor under i3: nothing may rely on window transparency.
- Hyprland behaviour unchanged except: per-monitor workspaces, no fixed empty slots 1..3, mode indicator (only visible during a submap).
- CI must stay green: `shellcheck`, `shfmt -d .`, and `chezmoi apply --dry-run` for desktop = none / i3 / hyprland / both (`.github/workflows/validate.yml`).

## Review Focus

1. **Monitor hotplug / layout switch under i3** (`i3ctl display work|home|laptop`): exactly one bar per screen afterwards, workspaces listed on the right bar. Pinned in Task 3 step 6 and Task 6 step 4.
2. **Popup open while switching workspace or clicking another app**: popup must close, never stay stuck on top with no way to dismiss. Pinned in Task 4 step 5.
3. **Keyboard input in Wi-Fi password field and launcher search under i3** (no click first). Pinned in Task 2 and Task 4 step 5.
4. **Named / non-numeric i3 workspaces** (`number` = -1): must still render (by name) and be clickable. Pinned in Task 3 step 6.
5. **Re-running `chezmoi apply` on Ubuntu 26.04** when the pinned Quickshell is installed: no rebuild. Pinned in Task 1 step 5.

---

## File Structure

| File | Responsibility |
|---|---|
| `home/.chezmoiscripts/run_onchange_before_install-quickshell.sh.tmpl` (new) | Build+install pinned Quickshell on Ubuntu 26.04 i3 machines |
| `home/.chezmoiscripts/run_onchange_before_install-desktop-packages.sh.tmpl` | i3 apt list: add `quickshell` where packaged, remove `polybar` |
| `home/.chezmoiignore` | Deploy `.config/quickshell` (and `hypr-popup`) when `has_i3 or has_hyprland` |
| `home/dot_config/quickshell/Wm.qml` (new) | WM adapter singleton |
| `home/dot_config/quickshell/qmldir` (new or existing) | Registers `singleton Wm 1.0 Wm.qml` |
| `home/dot_config/quickshell/FocusGrab.qml` (new) | Click-outside/focus-loss close, per WM |
| `home/dot_config/quickshell/widgets/Workspaces.qml` | Per-monitor workspaces via `Wm` |
| `home/dot_config/quickshell/widgets/Mode.qml` (new) | Binding mode / submap indicator |
| `home/dot_config/quickshell/widgets/PanelPopup.qml`, `Launcher.qml` | Use `FocusGrab`, X11 focus per spike |
| `home/dot_config/quickshell/shell.qml`, `Bar.qml` | WM-conditional pieces |
| `widgets/PowerPanel.qml`, `SystemMonitor.qml`, `Monitors.qml` | Per-WM actions |
| `home/dot_config/i3/conf.d/90-bar.conf`, `50-apps.conf`, `20-media.conf`, `70-power.conf` etc. | Start Quickshell, rebind keys, float rules |
| `home/dot_config/autorandr/executable_postswitch` | Drop polybar restart |
| `home/dot_config/polybar/` | Deleted |
| `home/dot_local/bin/i3ctl.d/*.sh` | Drop unused rofi `menu` paths |

---

### Task 1: Install Quickshell on i3 machines

**Files:**
- Create: `home/.chezmoiscripts/run_onchange_before_install-quickshell.sh.tmpl`
- Modify: `home/.chezmoiscripts/run_onchange_before_install-desktop-packages.sh.tmpl`
- Modify: `home/.chezmoiignore` (the `{{ if not .has_hyprland }}` block)

**Interfaces:**
- Produces: `quickshell` (and `qs`) on PATH with `Quickshell.I3` importable; `~/.config/quickshell` deployed on i3 machines.

- [ ] **Step 1: Write the check script** `$SCRATCH/qs-i3-check/shell.qml` (scratchpad, not committed):

```qml
import Quickshell
import Quickshell.I3
ShellRoot { Component.onCompleted: { console.log("I3 socket:", I3.socketPath); Qt.quit() } }
```

- [ ] **Step 2: Run it, expect failure**
Run: `quickshell -p $SCRATCH/qs-i3-check`
Expected: `command not found`.

- [ ] **Step 3: Write the install script.** Template guard: `{{ if and .has_i3 .is_ubuntu (not .hyprland_supported) -}}`. Contents:
  - `set -euo pipefail`; `QS_TAG=v0.3.2`.
  - Skip if `quickshell --version` output contains `${QS_TAG#v}`.
  - `apt-get install -y` build deps: `cmake ninja-build pkg-config git build-essential qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-declarative-private-dev qt6-shadertools-dev qt6-svg-dev qt6-wayland-dev libjemalloc-dev libcli11-dev libpipewire-0.3-dev libpam0g-dev libpolkit-agent-1-dev libpolkit-gobject-1-dev libxcb1-dev libdrm-dev libgbm-dev spirv-tools wayland-protocols libwayland-dev` plus runtime `qml6-module-qtquick-layouts qml6-module-qtquick-controls qml6-module-qt5compat-graphicaleffects` (adjust names to what 26.04 ships; a missing package is a build-time fix, not a design change).
  - Clone `https://git.outfoxxed.me/quickshell/quickshell` at `$QS_TAG` into `${XDG_CACHE_HOME:-$HOME/.cache}/quickshell-src` (fresh clone each run).
  - `cmake -GNinja -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=/usr/local -DDISTRIBUTOR="chezmoi (source build)" -DI3=ON -DX11=ON -DCRASH_REPORTER=OFF` (Hyprland module left on: `Wm.qml` imports it in both sessions)`; `cmake --build build`; `sudo cmake --install build`.
  - Comment at top: why (no package on Ubuntu 26.04; run_onchange so bumping `QS_TAG` rebuilds).
- [ ] **Step 4: Add `quickshell` to the i3 apt list** in `run_onchange_before_install-desktop-packages.sh.tmpl`, only when `.hyprland_supported` (Debian / Ubuntu 26.10+). Change `.chezmoiignore` so `.config/quickshell`, `.config/quickshell/**` and `.local/bin/hypr-popup` are ignored only when `not (or .has_i3 .has_hyprland)` (move those lines into a new block).
- [ ] **Step 5: Run and verify**
Run: `chezmoi --source "$WT" apply` (runs the script), then `quickshell --version` and `quickshell -p $SCRATCH/qs-i3-check`.
Expected: version shows `0.3.2`; check prints `I3 socket: /run/user/1000/i3/ipc-socket...`. Run `chezmoi --source "$WT" apply` again: no rebuild (script exits on the version check).
- [ ] **Step 6: CI checks**
Run: `shellcheck` and `shfmt -d` on the rendered script (`chezmoi --source "$WT" execute-template < home/.chezmoiscripts/run_onchange_before_install-quickshell.sh.tmpl > $SCRATCH/qs.sh`), and `chezmoi apply --dry-run --source "$WT"` with desktop none/i3/hyprland/both in a `debian:testing` container (mirror `validate.yml`).
Expected: clean.
- [ ] **Step 7: Commit** `feat(quickshell): install on i3 machines, build from source on Ubuntu 26.04`

---

### Task 2: Spike — popup keyboard focus and dismissal on X11 (throwaway)

**Files:**
- Create (scratch only): `$SCRATCH/qs-popup-spike/shell.qml`
- Modify: `docs/superpowers/specs/2026-12-16-quickshell-i3-design.md` (record the outcome in section 3)

**Interfaces:**
- Produces: the decision used by Task 4 — which window type the popup/launcher use under i3 and how dismissal is detected.

- [ ] **Step 1:** Spike file with a bar `PanelWindow` (top anchored) and a second window containing a `TextInput` and an Esc `Shortcut`. Try, in order:
  1. `PanelWindow` popup; after `visible = true`, check whether typing reaches the `TextInput` without clicking; check `activeChanged`/`Window.active` fires `false` when clicking another window.
  2. `FloatingWindow` with an i3 rule `for_window [class="^quickshell$" title="^qs-popup$"] floating enable, border none, sticky enable` (applied with `i3-msg` live), positioned via i3 `move position`; same checks.
- [ ] **Step 2:** Run `quickshell -p $SCRATCH/qs-popup-spike` under i3, test each option: typing without click, Esc closes, click on another window closes, workspace switch closes.
- [ ] **Step 3:** Write the chosen option and the exact dismissal signal into spec section 3 ("Outcome: …"). If neither option gives typing without a click, stop and report to Kevin before Task 4.
- [ ] **Step 4: Commit** `docs: record X11 popup spike outcome`

---

### Task 3: `Wm` adapter, per-monitor workspaces, mode indicator

**Files:**
- Create: `home/dot_config/quickshell/Wm.qml`, `home/dot_config/quickshell/widgets/Mode.qml`
- Create/modify: `home/dot_config/quickshell/qmldir` (`singleton Wm 1.0 Wm.qml`) — check how `Theme` is registered and follow that.
- Modify: `widgets/Workspaces.qml`, `shell.qml`, `Bar.qml`

**Interfaces:**
- Produces (`Wm`, `pragma Singleton`):
  - `readonly property string name` — `"hyprland"` if env `HYPRLAND_INSTANCE_SIGNATURE` is non-empty, else `"i3"`.
  - `readonly property var workspaces` — array of `{ key: string, label: string, urgent: bool, focused: bool, monitorName: string }`, sorted by number then name. Hyprland: from `Hyprland.workspaces.values` (skip id < 0), `key = String(id)`, `label = String(id)`, `focused = Hyprland.focusedWorkspace?.id === id`, `monitorName = ws.monitor?.name`. i3: from `I3.workspaces.values`, `key = ws.name`, `label = ws.number >= 0 ? String(ws.number) : ws.name`, `focused = ws.focused`, `monitorName = ws.monitor?.name`.
  - `readonly property string focusedMonitorName`
  - `readonly property string mode` — `""` normally; i3 `mode` event `change` (`"default"` → `""`), Hyprland `submap` raw event data (empty → `""`).
  - `function goToWorkspace(key: string): void` — Hyprland: `Hyprland.dispatch(\`hl.dsp.focus({ workspace = "${key}" })\`)`; i3: `I3.dispatch(\`workspace "${key}"\`)`.
  - `IpcHandler { target: "wm"; function state(): string }` → `JSON.stringify({ name, focusedMonitorName, mode, workspaces })` (verification hook).
- `Quickshell.Hyprland` / `Quickshell.I3` imports live only in `Wm.qml` (and Task 4's `FocusGrab.qml`, Task 5's `Monitors.qml`). Under i3 the Hyprland backend must not be touched; use `Loader`/`LazyLoader` or guarded bindings so no Hyprland IPC connect is attempted. Same for I3 under Hyprland.
- `Workspaces.qml` gets `required property var bar`; shows `Wm.workspaces.filter(w => w.monitorName === bar.screen.name)`; no fixed slots; colour: urgent → `Theme.urgent`, focused → `Theme.accent`, else `Theme.fg`. Click → `Wm.goToWorkspace(key)`; wheel steps through this monitor's list, wrapping.
- `Mode.qml`: `BarText`, `visible: Wm.mode !== ""`, text `Wm.mode`, colour `Theme.urgent` (closest to polybar's `colors.warn`; use a `Theme.warn` if one exists). Placed in `Bar.qml` left row after `Workspaces`.
- `shell.qml` `panel.toggle` uses `Wm.focusedMonitorName`.

- [ ] **Step 1: Write the check** `$SCRATCH/wm-check.sh`: runs `quickshell ipc call wm state | jq` and asserts with `jq -e`: `.name == "i3"`, `.workspaces | length >= 1`, every entry has non-empty `monitorName`, exactly one `focused == true`.
- [ ] **Step 2: Run it, expect failure** (no `wm` target). Run under i3 with Quickshell started via `quickshell -p "$WT/home/dot_config/quickshell" -d`.
- [ ] **Step 3: Implement `Wm.qml` + qmldir.**
- [ ] **Step 4: Implement `Workspaces.qml`, `Mode.qml`, `Bar.qml`, `shell.qml` changes.**
- [ ] **Step 5: Run check, expect PASS.** Also: `i3-msg mode resize` → `wm state` shows `"mode":"resize"`, bar shows it; `i3-msg mode default` → `""`, hidden.
- [ ] **Step 6: Review-focus checks** (extend `wm-check.sh`):
  - `i3-msg 'workspace "scratch-x"'` → entry with `label == "scratch-x"`; clicking it in the bar focuses it.
  - With 2+ monitors: each bar lists only its own workspaces (compare `monitorName` vs `i3-msg -t get_workspaces | jq '.[]|{name,output}'`).
  - `i3ctl display laptop` then `i3ctl display work`: one bar per screen (`xprop -root _NET_CLIENT_LIST` / `xdotool search --class quickshell` count equals screen count), check still passes.
- [ ] **Step 7: Commit** `feat(quickshell): WM adapter with i3 backend, per-monitor workspaces, mode indicator`

---

### Task 4: Popups and launcher under i3

**Files:**
- Create: `home/dot_config/quickshell/FocusGrab.qml`
- Modify: `widgets/PanelPopup.qml`, `Launcher.qml`

**Interfaces:**
- Consumes: Task 2 outcome; `Wm.name`.
- Produces: `FocusGrab { active: bool; windows: list; signal cleared() }` — Hyprland: wraps `HyprlandFocusGrab` with the same properties; i3: emits `cleared()` per the spike's dismissal signal (focus loss of the popup window, and on `Wm` focused-workspace change).
- `PanelPopup` and `Launcher` replace `HyprlandFocusGrab` with `FocusGrab`. `WlrLayershell.*` stays (no-op on X11) unless the spike chose `FloatingWindow`; then the window type is chosen per `Wm.name` inside these two files, keeping one file each.

- [ ] **Step 1:** Write a manual test checklist in the commit message body (the steps of Step 5).
- [ ] **Step 2:** Implement `FocusGrab.qml`.
- [ ] **Step 3:** Switch `PanelPopup.qml` and `Launcher.qml` to it; apply spike window/focus choice.
- [ ] **Step 4:** Restart Quickshell under i3.
- [ ] **Step 5: Verify under i3** (each must hold):
  - `quickshell ipc call panel toggle wifi` → panel under its bar icon; type into a network's password field without clicking.
  - `quickshell ipc call launcher toggle` → typing filters immediately; Enter launches; Esc closes.
  - Open audio panel, click a terminal window → panel closes. Open it, `$mod+2` → closes.
  - Open bluetooth panel, click the wifi icon → wifi opens, bluetooth closes.
  - Fingerprint panel: start enroll that raises a polkit prompt (lxpolkit) → panel stays open (`pinned`), prompt usable.
- [ ] **Step 6: Commit** `feat(quickshell): popups and launcher dismiss and take focus under i3`

---

### Task 5: WM-specific actions in widgets and shell

**Files:**
- Modify: `shell.qml`, `Bar.qml`, `widgets/PowerPanel.qml`, `widgets/SystemMonitor.qml`, `widgets/Monitors.qml`, `home/dot_config/i3/conf.d/20-media.conf`

**Interfaces:**
- Consumes: `Wm.name`.
- `shell.qml`: `Wallpaper` `Variants` and `Screensaver` wrapped so they are created only when `Wm.name === "hyprland"`.
- `Bar.qml` left button right-click: `i3ctl keys` under i3, `hypr-keybinds` under Hyprland.
- `PowerPanel.actions`: Lock → `["i3ctl", "lock"]` under i3 (Hyprland `["hyprlock"]`); Screensaver entry omitted under i3. Logout's `loginctl terminate-session "$XDG_SESSION_ID"` kept for both (verify `XDG_SESSION_ID` is set in the i3 session; if not, use `i3-msg exit` under i3).
- `SystemMonitor` click: `["i3ctl", "system", "monitor"]` under i3.
- `Monitors.qml`: under i3, `onClicked` runs `["i3ctl", "display", "menu"]` and no popup is created; Hyprland branch unchanged. `Quickshell.Hyprland` use stays inside this file, guarded so it is not touched under i3.
- `20-media.conf`: add `for_window [class="^about$"] floating enable, move position center` (fastfetch About).

- [ ] **Step 1:** Implement the above.
- [ ] **Step 2: Verify under i3:** no `Wallpaper`/`Screensaver` windows (`xdotool search --class quickshell` count == bar count); feh wallpaper still visible; Power panel lists Lock (locks via i3ctl), no Screensaver; About opens floating; System monitor icon opens btop floating; Monitors icon opens the rofi display menu; right-click launcher button opens `i3ctl keys`. Quickshell log (`quickshell log` or stderr) has no `ReferenceError`/`TypeError`.
- [ ] **Step 3: Commit** `feat(quickshell): per-WM lock, screensaver, popups and display button`

---

### Task 6: i3 starts Quickshell and binds panels

**Files:**
- Modify: `home/dot_config/i3/conf.d/90-bar.conf`, `50-apps.conf`, and whichever `conf.d` files hold the binds below (grep `bindsym .*i3ctl .* menu`), `home/dot_config/autorandr/executable_postswitch`, `home/dot_local/bin/executable_start-i3` (only if Qt scaling needs it)

**Interfaces:**
- Consumes: IPC targets `launcher.toggle`, `panel.toggle(name)` from `shell.qml`; panel names from `Bar.togglePanel`: `monitors bluetooth wifi audio power system fingerprint`.

- [ ] **Step 1:** `90-bar.conf`: replace the polybar line (and update the comment) with `exec --no-startup-id quickshell -d` (Quickshell hot-reloads config and follows screens, so no `exec_always`).
- [ ] **Step 2:** Rebind (`exec --no-startup-id quickshell ipc call …`):

| Key | Command |
|---|---|
| `$mod+d` | `launcher toggle` |
| `$mod+p` | `panel toggle audio` |
| `$mod+Shift+w` | `panel toggle wifi` |
| `$mod+Shift+b` | `panel toggle bluetooth` |
| `$mod+Shift+f` | `panel toggle fingerprint` |
| `$mod+Shift+e` | `panel toggle system` |
| `$mod+Shift+p` | `panel toggle power` |

Cross-check each against the Hyprland binds in `home/dot_config/hypr/hyprland.lua` (`local panel = …`); if Hyprland binds a key to a different panel, report it rather than diverge.
- [ ] **Step 3:** `postswitch`: delete the polybar block and its comment; keep feh and notify.
- [ ] **Step 4: Verify** in a fresh i3 login (log out / in): one bar per screen, windows tile below the bar (strut works), each key above opens its panel on the focused monitor, `i3ctl display laptop` / `work` keeps one bar per screen. On the laptop panel the bar height matches the external monitors' (no 1.5x); if it is scaled, export `QT_SCALE_FACTOR=1` and `QT_AUTO_SCREEN_SCALE_FACTOR=0` in `start-i3` next to `WINIT_X11_SCALE_FACTOR` and re-verify.
- [ ] **Step 5: Tray check:** list tray apps running under i3 (1Password, Slack, Discord, lxpolkit, any others in `10-autostart.conf`). Each must show in the Quickshell tray. Any missing (XEmbed-only) → stop and report to Kevin with options before Task 7.
- [ ] **Step 6: Commit** `feat(i3): start Quickshell instead of polybar, keybinds open Quickshell panels`

---

### Task 7: Remove polybar and dead rofi menus

**Files:**
- Delete: `home/dot_config/polybar/`
- Modify: `run_onchange_before_install-desktop-packages.sh.tmpl` (drop `polybar`; fix the "polybar scroll" comment), `home/.chezmoiignore` (drop polybar lines), `home/dot_local/bin/i3ctl.d/{audio,network,bluetooth,fingerprint,power,doctor}.sh`, `home/dot_local/bin/executable_i3ctl` (usage text)

**Interfaces:**
- Keep every `i3ctl` subcommand that a keybind, `postswitch`, or a QML file calls. Before deleting, run `grep -rn "i3ctl" home/dot_config home/dot_local/bin` and keep anything listed.

- [ ] **Step 1:** Grep as above; list removable functions: audio `menu`, network `menu`, bluetooth `menu`, fingerprint `menu`, power menu and power `profile` (only if no remaining caller).
- [ ] **Step 2:** Delete them and their dispatch/usage lines; update `doctor.sh` to check `quickshell` instead of `polybar`.
- [ ] **Step 3: Verify:** `i3ctl` with no args prints usage without removed commands; `i3ctl doctor` passes; `shellcheck`/`shfmt -d .` clean; `chezmoi apply --dry-run` for all four desktops clean; i3 reload (`$mod+Shift+r`) shows no config errors (`i3-msg -t get_config` / `i3 -C`).
- [ ] **Step 4: Commit** `refactor(i3): remove polybar and rofi menus replaced by Quickshell`

---

### Task 8: Hyprland regression check (on the Arch/Hyprland machine)

**Files:** none unless a regression is found.

- [ ] **Step 1:** On the Hyprland machine, `chezmoi --source <worktree checkout> apply ~/.config/quickshell` (or check out the branch there).
- [ ] **Step 2: Verify:** `quickshell ipc call wm state` → `"name":"hyprland"`; each bar lists only its monitor's workspaces; every panel, launcher, wallpaper, screensaver, lock work as on `main`; entering a submap shows it in the bar.
- [ ] **Step 3:** Fix any regression in the owning file, commit `fix(quickshell): …`.
