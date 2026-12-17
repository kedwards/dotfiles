# Quickshell bar under i3 (replace polybar) — design

Date: 2026-12-16
Branch: `quickshell-i3`
Status: approved 2026-12-16

## Intent

Kevin runs two desktops from these dotfiles: Hyprland (Quickshell bar, panels,
launcher) and i3 (polybar plus `i3ctl` rofi menus). The two look and behave
differently, and every bar feature has to be built twice. The goal is **the
same setup on both, as much as possible**: one Quickshell config that runs
under Hyprland and i3.

This is project 1 of 2. Project 2 (a separate design) is an Omarchy-4.6.1-style
display panel (drag to arrange monitors, mode/refresh/rotation/scale, mirror),
built once on top of this. Doing project 1 first means project 2 is built once,
not for Quickshell and polybar separately.

## Goals

- Quickshell is the bar under i3, one bar per monitor, replacing polybar.
- Same widgets, panels and launcher under both window managers.
- i3 keybinds that open rofi menus open the matching Quickshell panel instead
  ("full switch"), mirroring how `hyprland.lua` binds `quickshell ipc call panel toggle <name>`.
- `$mod+d` under i3 opens the Quickshell launcher.
- Quickshell installs on every i3 machine, including Ubuntu 26.04 where no
  package exists (built from source by a chezmoi script).

## Non-goals

- The display arrangement panel (project 2). Until then, the Monitors icon and
  `$mod+Shift+d` / `XF86Display` under i3 keep opening `i3ctl display menu` (rofi).
- Wallpaper and screensaver/lock under i3. They stay as today: feh (set from
  `autorandr/postswitch`) and `i3ctl lock`. `Wallpaper.qml` and
  `Screensaver.qml` are only instantiated under Hyprland.
- Replacing rofi where Quickshell has no equivalent: greenclip clipboard
  (`$mod+Ctrl+v`), `i3ctl keys`, `i3ctl workspace`, display menu.
- Non-menu `i3ctl` subcommands (volume/brightness keys, lock, herdr, display
  layouts, power actions invoked by panels) stay.
- Any visual redesign of the bar.

## Anti-goals

- Two copies of a widget, one per WM. Any WM difference goes through one adapter.
- Hyprland behaviour regressing. The Hyprland session must look and act
  exactly as before.
- A half-switch where some i3 keys open rofi and others Quickshell for the same
  feature.

## Constraints

- chezmoi source root is `home/`. Data flags in `home/.chezmoi.toml.tmpl`:
  `has_i3`, `has_hyprland`, `hyprland_supported` (false on Ubuntu < 26.10),
  `is_debian`, `is_ubuntu`, `is_arch`.
- `home/.chezmoiignore` currently skips `.config/quickshell` unless
  `has_hyprland`. It must be deployed when `has_i3 or has_hyprland`.
- Quickshell packages: Arch (pacman), Debian and Ubuntu 26.10+ (apt
  `quickshell`, already in `run_onchange_before_install-hyprland-packages.sh.tmpl`).
  Ubuntu 26.04 has none.
- i3 is X11. Quickshell on X11: `PanelWindow` becomes an X panel window with
  `_NET_WM_STRUT_PARTIAL`; `Quickshell.I3` gives i3 IPC (workspaces, monitors,
  dispatch). `WlrLayershell.*` and `HyprlandFocusGrab` do nothing / do not exist.
- chezmoi has autoCommit + autoPush on. Work happens in the worktree; `chezmoi
  add` must not be used from it.

## Approaches considered

1. **One WM adapter singleton (chosen).** `Wm.qml` picks Hyprland or i3 at
   startup and exposes one interface. Widgets read `Wm.*`. ~7 files change,
   future widgets are WM-neutral by default.
2. Per-WM copies of affected widgets via `Loader`. Simpler files, but every
   change made twice; drifts apart. Rejected: violates the anti-goal.
3. Separate i3 and Hyprland shells sharing only theme and plain widgets.
   Rejected: recreates the two-bar problem.

Install approach (Kevin's choice): **build from source in a chezmoi script** on
Ubuntu 26.04. Elsewhere use the distro package (builder's/Claude's call:
building from source where a package exists adds cost for no gain).

## Design

### 1. Install

- New `home/.chezmoiscripts/run_onchange_before_install-quickshell.sh.tmpl`,
  rendered only when `has_i3 and is_ubuntu and not hyprland_supported`.
  (`run_onchange` rather than `run_once` so bumping the pinned tag rebuilds;
  this is the "run-once" script Kevin asked for, re-run only when the pin changes.)
- Pins a Quickshell release tag (latest stable at build time) in the script.
- Installs build deps with apt (Qt6 base/declarative/wayland/svg/shadertools
  dev packages, cmake, ninja, pkg-config, jemalloc, cli11, pipewire/pam/polkit
  dev headers as the chosen features need), clones the tag to a cache dir,
  builds with `-DI3=ON -DX11=ON` and the services the bar uses (Pipewire,
  UPower, Bluetooth, SystemTray, Notifications, Polkit, Pam not needed),
  installs to `/usr/local`.
- Skips the build when `quickshell --version` already reports the pinned tag.
- Runtime QML modules needed but not pulled by the build (e.g.
  `qml6-module-qtquick-layouts`, as the greeter script installs) go in the same apt line.
- On Debian / Ubuntu 26.10+ i3-only machines, add `quickshell` to the i3/desktop
  apt package list (`run_onchange_before_install-desktop-packages.sh.tmpl`).

### 2. WM adapter: `home/dot_config/quickshell/Wm.qml`

`pragma Singleton`. Detects the WM once: `HYPRLAND_INSTANCE_SIGNATURE` set →
Hyprland, else `I3SOCK` set (or i3 socket reachable) → i3. Exposes:

| Member | Hyprland | i3 |
|---|---|---|
| `name` | `"hyprland"` | `"i3"` |
| `workspaces` (list of `{id, name, urgent, monitorName}`) | `Hyprland.workspaces` | `I3.workspaces` (id = workspace `num`) |
| `focusedWorkspaceId` | `Hyprland.focusedWorkspace?.id` | `I3.focusedWorkspace?.number` |
| `focusedMonitorName` | `Hyprland.focusedMonitor?.name` | `I3.focusedMonitor?.name` |
| `goToWorkspace(id)` | `hl.dsp.focus({ workspace = id })` | `I3.dispatch("workspace number " + id)` |

Widgets that change to use it: `Workspaces.qml`, `shell.qml` (focused monitor
for `panel toggle`). `Monitors.qml` stays Hyprland-only in its current form; under
i3 its button runs `i3ctl display menu` instead of opening the scale popup
(replaced in project 2).

Both `Quickshell.Hyprland` and `Quickshell.I3` are imported only inside
`Wm.qml` (and `Monitors.qml`'s Hyprland branch), so a missing/unused backend
cannot break the other session.

### 3. Popups and launcher on X11

`PanelPopup.qml` and `Launcher.qml` are layer-shell `PanelWindow`s that rely on:

- keyboard focus while open (Esc, Wi-Fi password, launcher search), via
  `WlrLayershell.keyboardFocus`;
- click-outside-to-close, via `HyprlandFocusGrab`.

Under i3 these need an X11 equivalent. **First task of the build is a spike** to
find what works on X11, in this order of preference:

1. `PanelWindow` still works if it can take input focus (e.g. i3 focuses it when
   shown). Click-outside-close implemented by a fullscreen transparent
   catcher window behind the popup, or by closing on focus loss.
2. Fallback: a plain floating `FloatingWindow` (normal X window) with an i3
   `for_window [class="^quickshell$"] floating enable, border none` rule,
   positioned under the button, closed on focus loss.

**Spike outcome (2026-12-16, i3 4.25.1, Quickshell 0.3.2):**

- Option 1 fails: an X11 `PanelWindow` is a dock window; i3 never gives it
  keyboard focus, so typing goes to the previously focused app.
- Option 2 works: a `FloatingWindow` is focused by i3 when mapped; typing
  reaches a `TextInput` with no click, and a window `Shortcut` gets Esc.
- Dismissal signal: the attached `Window.active` of any item inside the window
  goes `false` when another window is focused (click elsewhere) and when the
  workspace is switched. `QsWindow` has no `active` property of its own.
- The window has no WM_CLASS; match it in i3 by title. Rule used:
  `for_window [title="^qs-popup$"] floating enable, border none`; placement
  with `i3-msg '[title="^qs-popup$"] move absolute position X Y'` (absolute
  root coordinates: bar screen x + offset). Size comes from the window's
  implicit size when the rule floats it at map time.
- Decision for Task 4: under i3, `PanelPopup` and `Launcher` are
  `FloatingWindow`s titled `qs-popup` / `qs-launcher`; `FocusGrab` emits
  `cleared()` when `Window.active` turns false (unless pinned).

`HyprlandFocusGrab` moves behind the adapter (`Wm.focusGrab` or a small
`FocusGrab.qml` that is `HyprlandFocusGrab` under Hyprland and the chosen X11
mechanism under i3), so the Hyprland path is unchanged.

### 4. Shell composition

- `shell.qml`: `Wallpaper` and `Screensaver` only when `Wm.name === "hyprland"`
  (a `Loader`/`LazyLoader` with `active:`).
- Bar left button: right-click runs `hypr-keybinds` under Hyprland, `i3ctl keys`
  under i3.
- Terminal pop-ups opened from widgets (btop from `SystemMonitor`, fastfetch
  "about" from `PowerPanel`): under i3 they must float. btop already has an i3
  `for_window` rule; add one for `about` in `20-media.conf` if missing. Any
  Hyprland-only launcher script (`hypr-popup`) used by a widget gets an i3 path
  (`i3ctl`'s `popup_toggle` already does this).

### 5. i3 config changes

- `90-bar.conf`: replace `exec_always polybar/launch.sh` with
  `exec_always --no-startup-id pkill -x quickshell; quickshell -d` (or `qs -d`;
  one instance, restarted on i3 reload).
- `autorandr/postswitch`: drop the polybar restart (Quickshell follows
  screens itself). Keep feh.
- Keybinds (full switch), all `exec --no-startup-id quickshell ipc call panel toggle <name>`:

| Key | Was | Now (panel) |
|---|---|---|
| `$mod+d` | rofi drun | `quickshell ipc call launcher toggle` |
| `$mod+p` | `i3ctl audio menu` | `audio` |
| `$mod+Shift+w` | `i3ctl network menu` | `wifi` |
| `$mod+Shift+b` | `i3ctl bluetooth menu` | `bluetooth` |
| `$mod+Shift+f` | `i3ctl fingerprint menu` | `fingerprint` |
| `$mod+Shift+e` | `i3ctl power` | `system` |
| `$mod+Shift+p` | `i3ctl power profile` | `power` |

  Unchanged: `$mod+Shift+d`/`XF86Display` (display menu), `$mod+Shift+m`
  (btop), `$mod+Shift+v` (mixer), `$mod+Shift+n`, `$mod+z`, `$mod+Ctrl+v`,
  volume/brightness keys.
- Builder to confirm each panel name against `Bar.togglePanel` and the Hyprland
  binds so both sessions bind the same keys to the same panels.

### 6. Removal

After the Quickshell bar works under i3:

- Delete `home/dot_config/polybar/` and polybar from package lists.
- Delete the rofi `menu` code paths in `i3ctl.d/*` that no keybind or panel
  calls any more (audio/network/bluetooth/fingerprint menus, power menu and
  power-profile menu) — but keep any subcommand a Quickshell panel shells out
  to. Grep panels for `i3ctl` before deleting.
- Update `i3ctl doctor` and `.chezmoiignore` accordingly.

## Decided after review (Kevin)

- **Workspaces are per monitor in both sessions.** Each bar lists only the
  workspaces on its own output, under i3 and Hyprland (a deliberate exception
  to "Hyprland unchanged"). `Wm.workspaces` entries carry `monitorName`;
  `Workspaces.qml` filters by `bar.screen.name`. Scroll steps through that
  monitor's workspaces only.
  - i3-default style (Kevin left the format open; Claude's call): each bar
    shows only workspaces that exist on its monitor. The always-shown empty
    slots 1..3 are dropped in both sessions. Omarchy-style per-monitor blocks
    were rejected: they need workspaces pinned to output names, and port
    names change with dock/cable (autorandr matches by EDID for that reason).

## Calls made after review (Claude's, Kevin to check)

- **Polybar features with no Quickshell widget.** Wired status is already in
  `WifiPanel`. The backlight % module is dropped from the bar; brightness keys
  keep working via `i3ctl brightness`. The i3 binding-mode indicator (e.g.
  "resize") is added to the shared bar via `Wm.mode`, visible only while a
  mode is active (Hyprland submap under Hyprland), so the normal Hyprland bar
  is unchanged.
- **No compositor.** The i3 session has none and none is added. Popup/launcher
  X11 mechanisms must not depend on transparency (rules out a transparent
  fullscreen click catcher); prefer close-on-focus-loss.
- **Power panel under i3.** Lock runs `i3ctl lock`; the Screensaver entry is
  hidden (no Quickshell screensaver under i3). Implemented as a per-WM action
  in `PowerPanel.qml` through `Wm.name`.
- **Arch i3 machines.** Add `quickshell` to
  `run_onchange_install-arch-packages.sh.tmpl` when `has_i3` (Arch's package
  includes the i3 module; builder verifies `Quickshell.I3` imports).
- **Build failure on Ubuntu 26.04.** The install script fails loudly (non-zero,
  aborting the apply) rather than silently leaving a machine without a bar. No
  polybar fallback is kept.

## Later sprints (out of scope here)

- Backlight/brightness widget on the shared bar.
- picom compositor for i3 (transparency, shadows, rounded corners), as its own
  small change. Project 1 must work without it.
- Project 2: display arrangement panel.

## Risks

- **X11 keyboard focus / click-outside** (section 3). Spike first; it decides
  popup structure.
- **System tray.** Quickshell's tray is StatusNotifierItem only; polybar also
  shows XEmbed icons. Builder lists tray apps running under i3 (1Password,
  Slack, Discord, nm-applet, blueman…) and checks each shows. Report any
  that do not, with options, before removing polybar.
- **Build on Ubuntu 26.04.** Qt6 version may be older than Quickshell's
  minimum. If so, pin the newest tag that builds and note it.
- **HiDPI.** i3 runs panel at 1920x1200 with `WINIT_X11_SCALE_FACTOR=1`; check
  Qt scale (`QT_SCALE_FACTOR`/`QT_AUTO_SCREEN_SCALE_FACTOR`) so the bar is not
  drawn 1.5x on the laptop panel.

## Verification

- Hyprland session: bar, panels, launcher, keybinds behave as on `main`.
- i3 session, each monitor layout (home, work, laptop): one bar per screen,
  space reserved (tiled windows below bar), workspaces correct and clickable,
  scroll switches workspace, every panel opens from icon and keybind, Esc and
  click-outside close it, Wi-Fi password field takes typing, launcher search
  takes typing, tray icons visible.
- Fresh-ish apply on Ubuntu 26.04: install script builds and is skipped on re-apply.

## Left to the builder

- Exact Quickshell tag and build-dep package names.
- The X11 popup mechanism (section 3), from the spike.
- Whether `Wm` exposes model objects or plain arrays, as long as widgets stay WM-neutral.
- Commit granularity.
