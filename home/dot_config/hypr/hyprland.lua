-- Lean Hyprland config (native Lua API, Hyprland 0.56+).
local terminal = "alacritty"
local launcher = "quickshell ipc call launcher toggle"

local function bind(keys, action, opts)
  if type(action) == "string" then
    opts = opts or {}
    opts.description = opts.description or action -- hyprctl binds only shows Lua dispatchers by id
    action = hl.dsp.exec_cmd(action)
  end
  hl.bind(keys, action, opts)
end

-- Proxmox VM display: 1920x1080@60 at 1x scale.
hl.monitor({ output = "Virtual-1", mode = "1920x1080@60", position = "0x0", scale = 1 })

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
})

-- Snappy: short animations, no workspace slide.
hl.animation({ leaf = "workspaces", enabled = false })

-- The system menu's About (fastfetch in alacritty) floats centered, like Omarchy's.
hl.window_rule({ name = "about", match = { class = "^about$" }, float = true, center = true })
-- The bar's system icon opens btop the same way, at i3's popup size.
hl.window_rule({ name = "btop", match = { class = "^btop$" }, float = true, size = "1280 800", center = true })

-- Omarchy-style bindings.
bind("ALT + RETURN", terminal)
bind("ALT + SPACE", launcher)
bind("ALT + W", hl.dsp.window.close())
bind("ALT + T", hl.dsp.window.float({ action = "toggle" }))
bind("ALT + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
bind("ALT + J", hl.dsp.layout("togglesplit"))
bind("ALT + ESCAPE", "hyprlock")
bind("ALT + CTRL + V", "cliphist list | rofi -dmenu -p Clipboard | cliphist decode | wl-copy")
bind("PRINT", 'grim -g "$(slurp)" - | wl-copy')
bind("SHIFT + PRINT", "grim - | wl-copy")

bind("ALT + LEFT", hl.dsp.focus({ direction = "l" }))
bind("ALT + RIGHT", hl.dsp.focus({ direction = "r" }))
bind("ALT + UP", hl.dsp.focus({ direction = "u" }))
bind("ALT + DOWN", hl.dsp.focus({ direction = "d" }))

for ws = 1, 10 do
  local key = "code:" .. tostring(ws + 9) -- number row, layout independent
  bind("ALT + " .. key, hl.dsp.focus({ workspace = tostring(ws) }))
  bind("ALT + SHIFT + " .. key, hl.dsp.window.move({ workspace = tostring(ws) }))
end
bind("ALT + TAB", hl.dsp.focus({ workspace = "m+1" }))
bind("ALT + SHIFT + TAB", hl.dsp.focus({ workspace = "m-1" }))
bind("ALT + S", hl.dsp.workspace.toggle_special("scratchpad"))
bind("ALT + SHIFT + S", hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))

bind("ALT + mouse:272", hl.dsp.window.drag(), { mouse = true })
bind("ALT + mouse:273", hl.dsp.window.resize(), { mouse = true })

bind("XF86AudioRaiseVolume", "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+", { locked = true, repeating = true })
bind("XF86AudioLowerVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", { locked = true, repeating = true })
bind("XF86AudioMute", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", { locked = true })
bind("XF86AudioMicMute", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", { locked = true })
bind("XF86MonBrightnessUp", "brightnessctl set 5%+", { locked = true, repeating = true })
bind("XF86MonBrightnessDown", "brightnessctl set 5%-", { locked = true, repeating = true })
bind("XF86AudioPlay", "playerctl play-pause", { locked = true })
bind("XF86AudioNext", "playerctl next", { locked = true })
bind("XF86AudioPrev", "playerctl previous", { locked = true })

bind("ALT + SHIFT + Q", "command -v firefox-esr >/dev/null 2>&1 && exec firefox-esr || exec firefox")
bind("ALT + K", "~/.local/bin/hypr-keybinds")
