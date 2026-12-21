-- Lean Hyprland config (native Lua API, Hyprland 0.56+).
local terminal = "ghostty"
local launcher = "quickshell ipc call launcher toggle"

-- bind(keys, action, opts_or_description): commands describe themselves;
-- dispatchers need a description or hyprctl binds (and SUPER+Z) shows an id.
-- Descriptions are prefixed "[section] " so hypr-keybinds can group them
-- under headings, as i3's keybinding list does with config comments.
local section = "Other"
local function heading(name)
  section = name
end
local function bind(keys, action, opts)
  if type(opts) == "string" then
    opts = { description = opts }
  end
  opts = opts or {}
  if type(action) == "string" then
    opts.description = opts.description or action
    action = hl.dsp.exec_cmd(action)
  end
  opts.description = "[" .. section .. "] " .. (opts.description or "")
  hl.bind(keys, action, opts)
end

-- Proxmox VM display: 1920x1080@60 at 1x scale.
hl.monitor({ output = "Virtual-1", mode = "1920x1080@60", position = "0x0", scale = 1 })

-- Saved monitor layouts (display panel / displayctl), restored on start and
-- whenever monitors change.
dofile(os.getenv("HOME") .. "/.config/hypr/restore-layouts.lua")

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("GDK_BACKEND", "wayland,x11,*")

hl.on("hyprland.start", function()
  hl.exec_cmd("quickshell")
  hl.exec_cmd("dunst")
  hl.exec_cmd("hypridle")
  hl.exec_cmd("lxpolkit")
  hl.exec_cmd("wl-paste --watch cliphist store")
end)

-- Tokyo Night, Omarchy's default theme.
hl.config({
  general = {
    gaps_in = 5,
    gaps_out = 10,
    border_size = 2,
    resize_on_border = true, -- drag borders between tiled windows to resize, as in i3
    extend_border_grab_area = 10, -- px outside the 2px border that still grabs it
    layout = "dwindle",
    col = {
      active_border = "rgb(7aa2f7)",
      inactive_border = "rgba(414868aa)",
    },
  },
  decoration = {
    rounding = 0,
    blur = { enabled = false },
    shadow = { enabled = false },
  },
  dwindle = { preserve_split = true },
  input = {
    kb_layout = "us",
    follow_mouse = 1,
    repeat_rate = 40,
    repeat_delay = 250,
    numlock_by_default = true,
    touchpad = { natural_scroll = true },
  },
  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    background_color = "rgb(1a1b26)",
    focus_on_activate = true,
  },
  cursor = { hide_on_key_press = true },
  binds = { movefocus_cycles_groupfirst = true }, -- focus left/right walks a group's tabs, like i3 tabbed
})

-- Snappy: short animations, no workspace slide.
hl.animation({ leaf = "workspaces", enabled = false })

-- The power panel's About (fastfetch in ghostty) floats centered.
hl.window_rule({ name = "about", match = { class = "^popup\\.about$" }, float = true, center = true })
-- The bar's system icon opens btop the same way, at i3's popup size.
hl.window_rule({ name = "btop", match = { class = "^popup\\.btop$" }, float = true, size = "1280 800", center = true })

-- The mixer opened by SUPER + SHIFT + V, at i3's popup size.
hl.window_rule({
  name = "wiremix",
  match = { class = "^popup\\.wiremix$" },
  float = true,
  size = "960 600",
  center = true,
})

-- Bindings: the i3 keymap (~/.config/i3/conf.d), so both desktops share muscle
-- memory. Where Hyprland has no equivalent the i3 key is left unbound and noted.
local mod = "SUPER"
local popup = "~/.local/bin/hypr-popup "
local panel = "quickshell ipc call panel toggle "

-- Apps (50-apps.conf)
heading("Apps")
bind(mod .. " + RETURN", terminal)
bind(mod .. " + D", launcher)
bind(mod .. " + B", "command -v firefox-esr >/dev/null 2>&1 && exec firefox-esr || exec firefox")
-- herdr (main multiplexer): focus it, or open it attached to the session
bind(mod .. " + SHIFT + RETURN", "~/.local/bin/hypr-herdr")
bind(mod .. " + CTRL + V", "cliphist list | rofi -dmenu -p Clipboard | cliphist decode | wl-copy")

-- Focus and move, vim-style j k l ; plus arrows (30-navigation.conf)
local directions = {
  { "J", "LEFT", "l" },
  { "K", "DOWN", "d" },
  { "L", "UP", "u" },
  { "SEMICOLON", "RIGHT", "r" },
}
heading("Focus and window movement")
for _, d in ipairs(directions) do
  for _, key in ipairs({ d[1], d[2] }) do
    bind(mod .. " + " .. key, hl.dsp.focus({ direction = d[3] }), "focus " .. d[2]:lower())
    bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = d[3] }), "move " .. d[2]:lower())
  end
end

-- Workspaces (40-workspaces.conf). Moving a window doesn't follow it, as in i3.
heading("Workspaces")
for ws = 1, 10 do
  local key = "code:" .. tostring(ws + 9) -- number row, layout independent
  bind(mod .. " + " .. key, hl.dsp.focus({ workspace = tostring(ws) }), "workspace " .. ws)
  bind(
    mod .. " + SHIFT + " .. key,
    hl.dsp.window.move({ workspace = tostring(ws), follow = false }),
    "move to workspace " .. ws
  )
end
bind(mod .. " + TAB", hl.dsp.focus({ workspace = "e+1" }), "workspace next")
bind(mod .. " + SHIFT + TAB", hl.dsp.focus({ workspace = "e-1" }), "workspace prev")
bind(mod .. " + GRAVE", hl.dsp.focus({ workspace = "previous" }), "workspace back and forth")
bind(mod .. " + SHIFT + N", hl.dsp.focus({ workspace = "empty" }), "new workspace (first empty)")

-- Layout and windows (60-modes.conf). Dwindle has no container tree, so
-- split h/v preselect where the next window opens; tabbed is a window group
-- (focus left/right walks its tabs). No equivalent: stacking (mod+s), focus parent (mod+a).
heading("Layout & modes")
bind(mod .. " + H", hl.dsp.layout("preselect r"), "split horizontal (next window right)")
bind(mod .. " + V", hl.dsp.layout("preselect d"), "split vertical (next window below)")
bind(mod .. " + E", hl.dsp.layout("togglesplit"), "toggle split")
bind(mod .. " + W", hl.dsp.group.toggle(), "tabbed (toggle window group)")
bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }), "fullscreen")
bind(mod .. " + M", hl.dsp.window.fullscreen({ mode = "maximized" }), "maximize (keep bar)")
bind(mod .. " + SHIFT + SPACE", hl.dsp.window.float({ action = "toggle" }), "floating toggle")
-- focus mode_toggle: jump between the tiled and floating layers.
bind(mod .. " + SPACE", function()
  local w = hl.get_active_window()
  hl.dispatch(hl.dsp.window.cycle_next(w and w.floating and { tiled = true } or { floating = true }))
end, { description = "focus tiled/floating" })
heading("Scratchpad")
bind(
  mod .. " + SHIFT + MINUS",
  hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }),
  "move to scratchpad"
)
bind(mod .. " + MINUS", hl.dsp.workspace.toggle_special("scratchpad"), "scratchpad show")
heading("Windows")
bind(mod .. " + SHIFT + Q", hl.dsp.window.close(), "kill window")

-- Resize mode, i3's keys and step.
heading("Resize mode")
bind(mod .. " + R", hl.dsp.submap("resize"), "resize mode")
hl.define_submap("resize", function()
  local steps = {
    J = { -10, 0, "shrink width" },
    LEFT = { -10, 0, "shrink width" },
    K = { 0, 10, "grow height" },
    DOWN = { 0, 10, "grow height" },
    L = { 0, -10, "shrink height" },
    UP = { 0, -10, "shrink height" },
    SEMICOLON = { 10, 0, "grow width" },
    RIGHT = { 10, 0, "grow width" },
  }
  for key, s in pairs(steps) do
    hl.bind(
      key,
      hl.dsp.window.resize({ x = s[1], y = s[2], relative = true }),
      { repeating = true, description = "resize: " .. s[3] }
    )
  end
  hl.bind("RETURN", hl.dsp.submap("reset"), { description = "exit resize mode" })
  hl.bind("ESCAPE", hl.dsp.submap("reset"), { description = "exit resize mode" })
  hl.bind(mod .. " + R", hl.dsp.submap("reset"), { description = "exit resize mode" })
end)

-- Session (70-power.conf, 80-binds.conf). i3's in-place restart has no
-- Hyprland equivalent, so mod+shift+r restarts the bar instead.
heading("Session")
bind(mod .. " + SHIFT + E", panel .. "system")
bind(mod .. " + SHIFT + P", panel .. "power")
bind(mod .. " + ESCAPE", "hyprlock")
bind(mod .. " + Z", "~/.local/bin/hypr-keybinds")
bind(mod .. " + SHIFT + C", hl.dsp.reload_config(), "reload config")
bind(mod .. " + SHIFT + R", "pkill -x quickshell; sleep 0.5; exec quickshell")

-- Panels and popups (20-media.conf): the bar's panels stand in for i3ctl's rofi menus.
heading("Panels and popups")
bind(mod .. " + P", panel .. "audio")
bind(mod .. " + SHIFT + W", panel .. "wifi")
bind(mod .. " + SHIFT + B", panel .. "bluetooth")
bind(mod .. " + SHIFT + F", panel .. "fingerprint")
bind(mod .. " + SHIFT + V", popup .. "wiremix 'Volume Control' wiremix")
bind(mod .. " + SHIFT + M", popup .. "btop 'System Monitor' btop")
bind(mod .. " + SHIFT + D", panel .. "monitors", "display panel")
bind("XF86Display", panel .. "monitors", "display panel")

-- Screenshots: to the clipboard (i3 uses flameshot, which is X11-first).
heading("Screenshots")
bind("PRINT", 'grim -g "$(slurp)" - | wl-copy')
bind("SHIFT + PRINT", "grim - | wl-copy")

-- Mouse: mod+drag moves, mod+right-drag resizes (floating_modifier).
heading("Mouse")
bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "drag to move" })
bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "drag to resize" })
-- mod+scroll resizes the window under the pointer (focus follows the mouse); Shift: height.
-- 50px is about i3's 5 ppt step on this screen.
bind(mod .. " + mouse_up", hl.dsp.window.resize({ x = 50, y = 0, relative = true }), "grow width")
bind(mod .. " + mouse_down", hl.dsp.window.resize({ x = -50, y = 0, relative = true }), "shrink width")
bind(mod .. " + SHIFT + mouse_up", hl.dsp.window.resize({ x = 0, y = 50, relative = true }), "grow height")
bind(mod .. " + SHIFT + mouse_down", hl.dsp.window.resize({ x = 0, y = -50, relative = true }), "shrink height")

-- Volume, brightness, media. mod+PageUp/PageDown/End for keyboards without
-- media keys; mod+volume keys step by 1%.
heading("Volume, brightness, media")
local vol = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ "
local mute = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
bind("XF86AudioRaiseVolume", vol .. "5%+", { locked = true, repeating = true })
bind("XF86AudioLowerVolume", vol .. "5%-", { locked = true, repeating = true })
bind(mod .. " + XF86AudioRaiseVolume", vol .. "1%+", { locked = true, repeating = true })
bind(mod .. " + XF86AudioLowerVolume", vol .. "1%-", { locked = true, repeating = true })
bind(mod .. " + PAGE_UP", vol .. "5%+", { locked = true, repeating = true })
bind(mod .. " + PAGE_DOWN", vol .. "5%-", { locked = true, repeating = true })
bind(mod .. " + END", mute, { locked = true })
bind("XF86AudioMute", mute, { locked = true })
bind("XF86AudioMicMute", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", { locked = true })
bind("XF86MonBrightnessUp", "brightnessctl set 5%+", { locked = true, repeating = true })
bind("XF86MonBrightnessDown", "brightnessctl set 5%-", { locked = true, repeating = true })
bind("XF86AudioPlay", "playerctl play-pause", { locked = true })
bind("XF86AudioNext", "playerctl next", { locked = true })
bind("XF86AudioPrev", "playerctl previous", { locked = true })
