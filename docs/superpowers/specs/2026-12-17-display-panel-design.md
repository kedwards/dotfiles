# Display panel (arrange monitors) — design

Date: 2026-12-17
Branch: `display-panel`
Status: awaiting approval

## Intent

Project 2 of 2 (project 1: Quickshell bar under i3, merged). Kevin wants the
display panel Omarchy 4.6.1 added (drag monitors to arrange them, pick mode,
rotation, scale, extend/mirror) in his own Quickshell bar, working the same
under i3 and Hyprland, so arandr and the rofi layout menu are no longer needed.
The trigger was the work desk, where the external monitors came up swapped and
had to be fixed by hand.

## Goals

- One panel (the bar's monitor icon, `$mod+Shift+d`, `XF86Display`) in both
  sessions that draws the connected monitors where they sit.
- Drag a monitor against the side of another to move it there.
- Per monitor: on/off, resolution, refresh rate, rotation; scale (Hyprland only).
- Extend / Mirror toggle.
- Saved layouts, per set of monitors (Kevin's choice): the panel edits the
  current layout and saves it; when the same monitors are connected again, the
  layout comes back by itself. Layouts are listed in the panel to load by hand
  (replaces the `i3ctl display menu` rofi menu).
- Changes apply at once, then a "Keep these settings? 15s" bar; not confirmed →
  revert (Kevin's choice). Keep → save into the current layout.

## Non-goals

- Brightness (laptop keys keep working; DDC/CI for externals is out).
- Per-monitor persistence (Omarchy's model) — rejected for per-layout.
- Scale under i3 (X11 has no real per-monitor scaling; xrandr `--scale` blurs).
- 10-bit colour, VRR, custom modes, HDR.

## Anti-goals

- A monitor left black with no way back: every change goes through the revert.
- Two implementations of the panel: one QML panel, WM differences only in the backend.
- Breaking automatic layout switching on i3 (autorandr on hotplug and
  `i3ctl display auto` at login keep working, with the same profiles).

## Constraints

- chezmoi source root `home/`; autoCommit+autoPush (never `chezmoi add` from the
  worktree). `main` needs linear history and signed commits.
- i3: X11, xrandr, autorandr profiles in `~/.config/autorandr/<name>/`, matched
  by EDID (`settings.ini: match-edid=true`); `postswitch` hook (wallpaper,
  state file `$XDG_RUNTIME_DIR/i3ctl-display`). Existing profiles: home, work,
  ps5 (blocked from auto), laptop. `i3ctl display` (display.sh) has the built-in
  `work` fallback and `save`, `auto`, `menu`, `status`.
- Hyprland ≥0.56 Lua config: `hl.monitor({ output, mode, position, scale,
  transform, mirror, disabled })`, `output = "desc:<description>"` matches by
  hardware; `hl.get_monitors()`; events `monitor.added`, `monitor.removed`,
  `hyprland.start`; `hyprctl eval '<lua>'` runs Lua live; `hyprctl monitors all -j`.
- Quickshell v0.3.2, the `Wm` adapter from project 1. Panels are `PanelPopup`
  (layer-shell window under Hyprland, i3 FloatingWindow under i3).

## Approaches considered

1. **QML panel + one `displayctl` backend CLI (chosen).** The panel only draws
   and sends a full desired state; `displayctl` does list/apply/revert/save/load
   per WM. Testable from a terminal like project 1's checks.
2. Everything in QML (reads monitors, builds xrandr/hyprctl calls). Fewer files,
   WM logic inside UI code, Hyprland restore only while the bar runs. Rejected.
3. Hyprland restores layouts from its own Lua config. Adopted *inside* 1 for the
   Hyprland restore (confirmed: `monitor.added/removed` events exist), so
   layouts come back even before the bar starts.

## Design

### 1. `displayctl` (new, `home/dot_local/bin/executable_displayctl` + `displayctl.d/{i3,hyprland}.sh`)

WM picked like `Wm.qml`: `HYPRLAND_INSTANCE_SIGNATURE` set → hyprland, else i3.
All output JSON on stdout; errors to stderr, non-zero exit.

| Command | Does |
|---|---|
| `displayctl list` | Current state (schema below) |
| `displayctl apply` | Reads a full state JSON on stdin, applies it. Before applying, saves the current state to `$XDG_RUNTIME_DIR/displayctl/previous.json` |
| `displayctl revert` | Applies `previous.json`, deletes it |
| `displayctl save [NAME]` | Saves the current state as layout NAME (default: the current layout). Fails if no name and no current layout |
| `displayctl load NAME` | Applies saved layout NAME (no revert; it was known-good) |
| `displayctl layouts` | JSON list of saved layouts: `[{name, matches}]`, `matches` = its monitors are exactly the connected ones |

State schema (`list`, `apply`):

```json
{
  "wm": "i3",
  "layout": "work",                // current layout name, or null
  "mirror": false,
  "monitors": [{
    "id": "DELL U2719D ABC123",    // hardware identity: Hyprland description; i3 EDID-derived (make model serial)
    "output": "DP-1-1",            // port, today
    "label": "DELL U2719D",        // for display
    "enabled": true,
    "primary": true,               // i3 only; ignored on Hyprland
    "x": 0, "y": 0,                // position, layout pixels
    "mode": { "width": 2560, "height": 1440, "refresh": 59.95 },
    "modes": [{ "width": 2560, "height": 1440, "refresh": 59.95 }, ...],
    "rotation": 0,                 // 0, 90, 180, 270
    "scale": 1.0                   // Hyprland only; i3 always 1
  }]
}
```

- **i3 backend** (`displayctl.d/i3.sh`): `list` from `xrandr --verbose` (modes,
  rotation, EDID → id). `apply` → one `xrandr` call (`--mode --rate --pos
  --rotate --primary`, `--off`; mirror = `--same-as` the primary), then runs
  `~/.config/autorandr/postswitch` with `AUTORANDR_CURRENT_PROFILE` = current
  layout. `save NAME` → `autorandr --save NAME --force` (so autorandr matching
  and hotplug keep working). `load NAME` → `autorandr --load NAME --force`.
  Current layout = `$XDG_RUNTIME_DIR/i3ctl-display` (written by postswitch), else
  `autorandr --detected`.
- **Hyprland backend** (`displayctl.d/hyprland.sh`): `list` from
  `hyprctl monitors all -j` (description → id, availableModes → modes).
  `apply` → `hyprctl eval` with one `hl.monitor({ output = "desc:…", … })` per
  monitor (disabled ones `disabled = true`; mirror → `mirror = "<primary output>"`).
  `save NAME` → writes `~/.config/hypr/layouts/NAME.lua` (a Lua table: list of
  monitor ids + their rules). `load NAME` → applies that file's rules via `hyprctl eval`.
  Current layout = the saved layout whose id set equals the connected set.
- **Hyprland restore** (`hyprland.lua`): on `hyprland.start`, `monitor.added`,
  `monitor.removed`: read every `~/.config/hypr/layouts/*.lua`, pick the one whose
  monitor id set equals the connected descriptions, apply its rules. No match →
  Hyprland's defaults (as today). The Proxmox VM line stays.

### 2. Panel (`home/dot_config/quickshell/widgets/Monitors.qml`, rewritten)

Opens from the bar icon, `quickshell ipc call panel toggle monitors`, and (i3)
`$mod+Shift+d` / `XF86Display`; Hyprland binds the same keys. Contents, top to bottom:

```
 Displays                              work ▾   [Extend|Mirror]
 ┌───────────────────────────────────────────────┐
 │  ┌────────┐┌────────┐                         │
 │  │ DELL 1 ││ DELL 2 │   (drag to rearrange)   │
 │  └────────┘└─┬────┬─┘                         │
 │              │eDP │                           │
 │              └────┘                           │
 └───────────────────────────────────────────────┘
 DELL U2719D (DP-1-1)                [on]
 Resolution [2560×1440 ▾]  Refresh [60 ▾]  Rotation [0° ▾]  Scale [1 ▾]*
 ─────────────────────────────────────────────────
 Keep these settings?  12s        [Keep] [Revert]     (only after a change)
```
*Scale shown under Hyprland only. Clicking a monitor in the canvas selects it
for the controls below. The layout menu (`work ▾`) lists `displayctl layouts`;
picking one runs `load`. Wider than other panels (≈560px).

- **Drag:** canvas shows monitors scaled to fit. Dropping a monitor snaps it
  flush against the nearest edge of the nearest other monitor (left/right/top/
  bottom), aligning its top (or left) edge to that monitor's when within ~10% —
  Omarchy's "drag one against the side of another". Positions are then
  normalised so the smallest x and y are 0, and the state is applied.
- **Apply flow:** every change (drop, mode, rotation, scale, on/off, mirror) →
  `displayctl apply` with the full new state → 15s countdown bar. Keep →
  `displayctl save` (current layout; if none, an inline name field appears, e.g.
  "hotel"). Revert or timeout → `displayctl revert`. Another change during the
  countdown restarts it, still reverting to the state before the *first* change.
  Closing the panel during the countdown = Revert.
- **Guard:** turning off the last enabled monitor is not offered.
- The panel re-reads `displayctl list` when opened and after every apply/revert
  (monitor geometry also changes the bar, which Quickshell follows).

### 3. Retire / keep

- `i3ctl display menu` (rofi) and its keybinds → panel. `i3ctl display auto|save|
  NAME|status` stay (autostart and autorandr hotplug use them).
- Hyprland `Monitors.qml` scale-only popup → replaced by the new panel.

## Decided after review

**Kevin:**
- **Saved layouts and dotfiles:** Keep writes only the live layout
  (`~/.config/autorandr/NAME`, `~/.config/hypr/layouts/NAME.lua`). The panel shows
  "not in dotfiles" for a layout whose live copy differs from (or is missing in)
  the chezmoi source, with an "Add to dotfiles" button that runs
  `chezmoi re-add`/`chezmoi add` on it (which auto-commits and pushes). New
  `displayctl dotfiles-status NAME` / `displayctl dotfiles-add NAME`.
  `~/.config/hypr/layouts/` becomes chezmoi-managed the same way (added on demand).

**Claude's calls:**
- **Current layout** = a saved layout whose monitor id set equals the connected
  set. If several match, the last one applied wins (recorded in
  `$XDG_RUNTIME_DIR/displayctl/current`, written by `apply`/`load`/postswitch);
  else the first matching one that is allowed to be automatic. i3's built-in
  `work` fallback and no-match are `layout: null` → Keep asks for a name. So a
  stale name can never overwrite another desk's profile.
- **Never-automatic layouts:** Hyprland layout files carry `auto = false`
  (the i3 counterpart is autorandr's `block` script, as `ps5`). The
  `hyprland.lua` restore skips them; ties among automatic ones → alphabetical.
  `displayctl layouts` reports `{name, matches, auto}`.
- **Primary (i3):** a "Primary" toggle per monitor in the panel (tray and bar
  placement follow it). Hidden under Hyprland.
- **Mirror:** all enabled monitors copy one source: the laptop panel (`eDP*`)
  if enabled, else the selected monitor. Copies use the source's mode if they
  support it, else the largest mode common to all; positions all 0,0.
- **Revert owned by `displayctl`, not the panel:** `apply` starts a detached
  15s timer (`systemd-run --user --on-active=15 displayctl revert`, unit name
  stored with `previous.json`); new `displayctl keep` cancels it and deletes
  `previous.json`. The panel's countdown mirrors it (Keep → `keep` then `save`);
  if Quickshell dies or hangs, the screen still reverts. A second `apply`
  during the countdown keeps the original `previous.json` and restarts the timer.

## Risks

- **Mode changes on X11 are slow / may move the panel's own window.** The panel
  closes nothing on apply but must re-place itself (i3 FloatingWindow re-run of
  I3Float after screens change).
- **EDID identity on i3** from `xrandr --verbose` hex; must equal what autorandr
  matches (autorandr fingerprints the EDID itself; `displayctl` only uses the id
  for the panel and for "matches").
- **Hyprland `desc:` matching** needs the full description string; monitors with
  identical make/model/serial (two of the same model without serials) collide —
  fall back to port name for those.
- **Testing multi-monitor Hyprland** on `personal` (one screen): use
  `hyprctl output create headless` virtual outputs.

## Verification

- `displayctl` per WM: list matches xrandr/hyprctl; apply→list round-trips;
  revert restores; save then reconnect (i3: `i3ctl display laptop` then `auto`;
  Hyprland: remove/create headless output) restores the saved layout.
- Panel: drag snaps and applies; countdown reverts on timeout; Keep saves; new
  monitor set prompts for a name; layout menu loads; Mirror/Extend; scale hidden on i3.
- Both sessions: no regressions in project-1 checks.

## Left to the builder

- Exact snap thresholds, canvas scale, control widgets (reuse `PanelPill` etc.).
- How the i3 EDID id is derived, as long as it is stable per physical monitor.
- File layout inside `displayctl.d/`.
