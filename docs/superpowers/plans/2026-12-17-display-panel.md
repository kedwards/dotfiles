# Display panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Quickshell display panel (drag-arrange, mode/refresh/rotation/scale/primary, extend/mirror, saved layouts, apply-with-revert) working the same under i3 and Hyprland.

**Architecture:** The QML panel draws and edits a state object and hands it to a `displayctl` CLI, which has an i3 backend (xrandr + autorandr) and a Hyprland backend (hyprctl eval + Lua layout files restored by `hyprland.lua`). `displayctl` owns the 15s revert timer (systemd user timer), so a dead panel still reverts.

**Tech Stack:** bash + jq (displayctl), xrandr/autorandr, Hyprland ≥0.56 Lua, Quickshell 0.3.2 QML, a plain JS library for layout geometry (tested with node).

**Spec:** `docs/superpowers/specs/2026-12-17-display-panel-design.md`

## Global Constraints

- chezmoi source root `home/`. Work only in this worktree (`WT=/home/kedwards/.local/share/opencode/worktree/b0020d/display-panel`, branch `display-panel`). Never `chezmoi add/re-add/edit` from it (autoCommit+autoPush to main). Try live with `chezmoi --source "$WT" apply <target>`.
- `main` requires linear history + signed commits: finish with a fast-forward, never a merge commit.
- Restart GUI processes on `personal` only inside Hyprland: `hyprctl dispatch 'hl.dsp.exec_cmd("quickshell")'`, never setsid over SSH.
- Revert timeout: 15s. Revert timer: `systemd-run --user --on-active=15 --unit=displayctl-revert-<random>`.
- State JSON schema exactly as spec §1 (`wm, layout, mirror, monitors[{id, output, label, enabled, primary, x, y, mode{width,height,refresh}, modes[], rotation, scale}]`).
- Runtime dir: `$XDG_RUNTIME_DIR/displayctl/` holds `previous.json`, `timer` (unit name), `current` (layout name).
- Hyprland layouts: `~/.config/hypr/layouts/NAME.lua`. i3 layouts: autorandr profiles.
- Scale UI only under Hyprland; Primary UI only under i3.
- Shell: shellcheck + `shfmt -d` (tabs, per .editorconfig) clean on every new/edited script.
- Tests live in `.superpowers/sdd/2026-12-17-display-panel/tests/` (git-ignored scratch), as in project 1. Live-screen tests on this i3 machine only change positions/primary or toggle back within the test; never leave a different layout applied.

## Review Focus

1. **Stale "current layout" overwriting another desk's profile** (i3 `work` fallback, hotel desk): `layout` must be null unless a saved profile's monitors equal the connected ones. Pinned in Task 3.
2. **Quickshell dead or panel closed mid-countdown**: screen still reverts at 15s. Pinned in Task 2 (no panel involved) and Task 7.
3. **Two changes inside one countdown**: revert returns to the state before the *first* change. Pinned in Task 2 and Task 4.
4. **Monitors with identical description/serial on Hyprland**: ids must stay unique (fallback to port). Pinned in Task 4.
5. **Turning off the last enabled monitor / mirror with mismatched modes**: refused / common mode chosen. Pinned in Task 2 (backend refuses zero enabled) and Task 6 (mode pick).

---

## File Structure

| File | Responsibility |
|---|---|
| `home/dot_local/bin/executable_displayctl` (new) | CLI entry: WM detection, runtime dir, revert timer, keep, dispatch to backend |
| `home/dot_local/bin/displayctl.d/i3.sh` (new) | i3 backend: list, apply_state, save, load, layouts, dotfiles helpers |
| `home/dot_local/bin/displayctl.d/hyprland.sh` (new) | Hyprland backend: same functions |
| `home/dot_local/bin/displayctl.d/common.sh` (new) | shared: die, json helpers, `layout_matches` |
| `home/dot_config/hypr/hyprland.lua` | restore saved layouts on start/added/removed; binds `SUPER+SHIFT+D`, `XF86Display` |
| `home/dot_config/hypr/layouts/` (new, empty `.keep`) | Hyprland saved layouts (live; added to dotfiles on demand) |
| `home/dot_config/quickshell/widgets/DisplayLayout.js` (new) | pure geometry: fit to canvas, snap on drop, normalise, mirror mode pick |
| `home/dot_config/quickshell/widgets/Monitors.qml` (rewrite) | the panel |
| `home/dot_config/i3/conf.d/20-media.conf` | `$mod+Shift+d` / `XF86Display` → panel |
| `home/dot_local/bin/i3ctl.d/display.sh` | drop `menu` (+ rofi), keep auto/save/NAME/status |

---

### Task 1: `displayctl` skeleton and i3 `list`

**Files:** Create `executable_displayctl`, `displayctl.d/common.sh`, `displayctl.d/i3.sh`, `displayctl.d/hyprland.sh` (stub that dies "not implemented").

**Interfaces:**
- Produces: `displayctl list` → state JSON (schema in Global Constraints). Backend function contract (each backend defines): `be_list`, `be_apply_state <file>`, `be_save <name>`, `be_load <name>`, `be_layouts`, `be_layout_files <name>` (paths for dotfiles helpers). i3 id = `<make> <model> <serial>` from EDID (bytes 8-17 + descriptor 0xFF serial), falling back to output name if no EDID.

- [ ] **Step 1: Test** `t1-list.sh`: `displayctl list | jq` asserts `.wm=="i3"`; set of enabled `.monitors[].output` equals `xrandr --listmonitors` names; each enabled monitor's `x,y,mode.width,mode.height` equal xrandr geometry; exactly one `primary`; every `modes` non-empty and contains `mode`; ids unique and non-empty; ids stable across two calls.
- [ ] **Step 2: Run — FAIL** (command not found).
- [ ] **Step 3: Implement** skeleton (`set -Eeuo pipefail`, source `$BASE/displayctl.d/{common,$wm}.sh` where `BASE=$(dirname "$(readlink -f "$0")")`) and i3 `be_list` parsing `xrandr --verbose` (connected outputs, current mode `*`, refresh of current mode, `--rotate` from the `(normal left inverted right…)` token before it, primary flag, EDID hex block → id). `layout` filled by Task 3 (null for now). `mirror` = true if ≥2 enabled outputs share x,y and mode.
- [ ] **Step 4: Run — PASS.** Also shellcheck/shfmt.
- [ ] **Step 5: Commit** `feat(displayctl): CLI skeleton and i3 monitor listing`

### Task 2: i3 `apply`, revert timer, `keep`, `revert`

**Interfaces:**
- Produces: `displayctl apply` (stdin state) → applies, writes `previous.json` only if none exists, (re)starts revert timer; `displayctl keep` → stops timer, removes `previous.json`; `displayctl revert` → applies `previous.json` (no new timer), removes it and the timer. `be_apply_state` refuses (exit 2, "no enabled monitor") when zero enabled. i3 apply: one xrandr call; mirror → every enabled non-source `--same-as <source> --mode <source mode or largest common>`; then postswitch with `AUTORANDR_CURRENT_PROFILE=$(cat current 2>/dev/null)`.

- [ ] **Step 1: Test** `t2-apply.sh` (live, restores itself): (a) `list | apply` (no change) → `list` equals before (ignoring `layout`); `keep`. (b) swap `primary` to another monitor, `apply`, `list` shows new primary; second apply moving nothing; `revert` → primary back to original (first-change rule); `previous.json` gone. (c) apply change, then **no keep**; wait 17s → primary back (timer), `systemctl --user list-units 'displayctl-revert-*'` empty. (d) apply with all `enabled:false` → exit 2, screens unchanged.
- [ ] **Step 2: FAIL.** **Step 3: Implement.** **Step 4: PASS** + lint.
- [ ] **Step 5: Commit** `feat(displayctl): apply with automatic 15s revert (i3)`

### Task 3: i3 layouts — current, save, load, layouts, dotfiles

**Interfaces:**
- Produces: `layout` in `list` = name from `current` if that profile matches the connected EDID set, else the first matching autorandr profile without a `block` script, else null. `displayctl layouts` → `[{name, matches, auto}]` (`auto` = no executable `block`). `displayctl save [NAME]` → `autorandr --save NAME --force`, writes `current`; no NAME and `layout` null → exit 2 "name required". `displayctl load NAME` → `autorandr --load NAME --force`, writes `current`. `displayctl dotfiles-status NAME` → `{"managed": bool, "differs": bool}` via `chezmoi source-path`/`chezmoi diff` on `be_layout_files NAME`; `dotfiles-add NAME` → `chezmoi add` those files. postswitch also writes `$XDG_RUNTIME_DIR/displayctl/current`.
- Tests use a temp `XDG_CONFIG_HOME` holding copies of the real autorandr profiles so real profiles are never written.

- [ ] **Step 1: Test** `t3-layouts.sh`: (a) with copies of home/work/ps5/laptop: `layouts` marks exactly the profiles matching the connected set; `ps5` has `auto:false`. (b) **Review focus 1:** write `current=work` while connected set ≠ work's → `list.layout` is not `work`. (c) `save` with no name and null layout → exit 2. (d) `save hotel` → profile dir exists in temp config, `current=hotel`, `list.layout=="hotel"`. (e) `dotfiles-status hotel` → `managed:false`; `dotfiles-status home` → `managed:true`. (`dotfiles-add` not run in tests: it pushes.)
- [ ] **Step 2: FAIL. Step 3: Implement. Step 4: PASS + lint. Step 5: Commit** `feat(displayctl): i3 saved layouts and dotfiles status`

### Task 4: Hyprland backend — list, apply, keep, revert

**Interfaces:**
- Produces: same CLI under Hyprland. id = `description`; if two connected monitors share a description, both use `"<description> @<output>"`. `apply` → one `hyprctl eval` with `hl.monitor{ output = "desc:<description>" (or port on collision), mode = "WxH@R", position = "XxY", scale = S, transform = 0..3 , mirror = "<source output>" }` / `disabled = true`. Rotation ↔ transform: 0↔0, 90↔1, 180↔2, 270↔3.
- Tested on `personal` over SSH with Hyprland env (`XDG_RUNTIME_DIR`, `HYPRLAND_INSTANCE_SIGNATURE`, `WAYLAND_DISPLAY`) and two headless outputs (`hyprctl output create headless DPTEST-1`, removed at end).

- [ ] **Step 1: Test** `t4-hypr.sh` (copies displayctl to `personal:/tmp/displayctl-test/`): list matches `hyprctl monitors all -j`; apply round-trip; move headless monitor x → list shows it; second change then `revert` → original (focus 3); timer revert after 17s; **focus 4:** create two headless outputs (same description) → ids unique; zero enabled refused.
- [ ] **Step 2: FAIL. Step 3: Implement. Step 4: PASS + lint. Step 5: Commit** `feat(displayctl): Hyprland backend`

### Task 5: Hyprland layouts — save/load/layouts + restore in hyprland.lua

**Interfaces:**
- Layout file `~/.config/hypr/layouts/NAME.lua`: `return { auto = true, monitors = { { id = "...", rule = { output = "desc:...", mode = ..., position = ..., scale = ..., transform = ... } }, ... } }`.
- `hyprland.lua`: `local function restore_layout()` reads all layout files (`io.popen('ls ...')` or `hl` fs helper if present), picks auto layout whose id set == connected (`hl.get_monitors()` descriptions), ties alphabetical, applies `hl.monitor(rule)` each. Registered on `hyprland.start`, `monitor.added`, `monitor.removed`.
- `current`, `layouts`, `save`, `load`, `dotfiles-*` behave as Task 3.

- [ ] **Step 1: Test** `t5-hypr-layouts.sh` on `personal` (temp `XDG_CONFIG_HOME` for displayctl save/load; restore test uses the real `~/.config/hypr/layouts/` with a uniquely named `zz-test-*.lua`, deleted at end): save → file valid (`hyprctl eval 'dofile(...)'` returns table); `layouts`/`layout` as Task 3; restore: move headless monitor, remove + recreate the headless output → position back to saved; `auto=false` layout not restored.
- [ ] **Step 2: FAIL. Step 3: Implement. Step 4: PASS** (+ `stylua --check`/`selene` if present for the Lua). **Step 5: Commit** `feat(hypr): restore saved monitor layouts`

### Task 6: `DisplayLayout.js` geometry

**Interfaces:**
- Produces (`.pragma library`): `fit(monitors, w, h) → {scale, ox, oy}`; `snap(monitors, idx, x, y) → [{...monitor, x, y}]` (drop point in layout px; snaps dragged monitor flush to nearest edge of nearest other enabled monitor, aligns top/left when within 10% of the other's size, then normalises min x/y to 0); `logicalSize(m) → {w, h}` (rotation swaps, Hyprland divides by scale); `mirrorMode(monitors, sourceIdx) → mode` (source mode if all support it, else largest common mode by area).
- Tested with node (`node --test`), loading the file with the `.pragma` line stripped.

- [ ] **Step 1: Tests** `t6-geometry.test.mjs`: snap right-of / left-of / below; aligns top within threshold, not beyond; normalises negatives; rotated 90 monitor uses swapped size; scale 2 halves size; mirrorMode picks source mode or the largest common one (focus 5).
- [ ] **Step 2: FAIL. Step 3: Implement. Step 4: PASS. Step 5: Commit** `feat(quickshell): display layout geometry`

### Task 7: The panel (`Monitors.qml`)

**Interfaces:**
- Consumes: `displayctl list|apply|keep|revert|save [NAME]|load NAME|layouts|dotfiles-status NAME|dotfiles-add NAME`, `DisplayLayout.js`, `PanelPopup`, `PanelPill`, `PanelSwitch`, `Wm.isHyprland`.
- Produces: panel toggled by `panel toggle monitors`; `IpcHandler target "display"`: `state(): string` (panel's view: selected, countdown seconds, pending name prompt) for checks.
- Behaviour per spec §2 + "Decided after review": canvas with draggable monitor rects (MouseArea drag, drop → `snap` → apply); selection → controls (on/off, resolution, refresh, rotation, scale [Hyprland], primary [i3]); Extend|Mirror; layout menu; countdown bar (Keep → `keep` then `save` (name field if `layout` null) / Revert → `revert`; panel closed during countdown → `revert`); "not in dotfiles · Add" row when `dotfiles-status` says so; off for the last enabled monitor not offered. Panel width 560.

- [ ] **Step 1: Test** `t7-panel.sh` (i3, live, self-restoring): open panel via IPC; `display.state` lists monitors; drive a change by XTest drag of a monitor rect (coordinates from `display.state`) → `displayctl list` changes, countdown > 0; press Revert (XTest click) → restored; change again, close panel (Esc) → restored (focus 2); change, Keep → `list.layout` saved (temp layout name via prompt when null).
- [ ] **Step 2: FAIL. Step 3: Implement. Step 4: PASS**, plus screenshot review. **Step 5: Commit** `feat(quickshell): display panel`

### Task 8: Wiring and retirement

- i3 `20-media.conf`: `$mod+Shift+d` and `XF86Display` → `quickshell ipc call panel toggle monitors`.
- `hyprland.lua`: same two binds (replace the "not ported yet" note).
- `i3ctl.d/display.sh`: remove `menu` and its rofi code; keep auto/save/NAME/status; `Monitors.qml` no longer calls it.
- postswitch writes `$XDG_RUNTIME_DIR/displayctl/current`.
- `doctor.sh`: check `displayctl`.
- [ ] **Step 1: Test** `t8-wiring.sh`: binds (both configs) point at the panel; `i3ctl display menu` → usage error; all project-1 checks still pass; CI dry-run four desktops.
- [ ] **Steps 2–5:** FAIL, implement, PASS, commit `feat: display panel keybinds, retire rofi display menu`

### Task 9: Hyprland end-to-end on `personal`

- [ ] Apply branch config there (worktree on `personal`, `chezmoi --source … apply ~/.config/quickshell ~/.config/hypr ~/.local/bin/displayctl ~/.local/bin/displayctl.d`), restart Quickshell **inside Hyprland**, reload Hyprland config, run `t4`/`t5` again plus panel open/screenshot via `grim`, headless output drag via IPC-driven apply. Fix regressions; commit.
