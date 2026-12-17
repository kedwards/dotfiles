-- Restore saved monitor layouts (~/.config/hypr/layouts/NAME.lua, written by
-- `displayctl save` from the display panel) when Hyprland starts and whenever a
-- monitor is plugged in or removed: the layout whose monitors are exactly the
-- connected ones is applied. Hyprland's twin of autorandr on i3.
--
-- Which layout: the last one applied (displayctl's `current`) if it still
-- matches; otherwise the first automatic one (auto ~= false) by name. No match:
-- Hyprland's own placement, as before.
-- Loaded by hyprland.lua with dofile.

local home = os.getenv("HOME") or ""
local layouts_dir = (os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")) .. "/hypr/layouts"
local current_file = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/displayctl/current"

-- Monitor ids as displayctl makes them: the description, or "<description> @<port>"
-- when it is empty or shared by two connected monitors.
local function connected_ids()
  local mons = hl.get_monitors({ all = true })
  local count = {}
  for _, m in ipairs(mons) do
    count[m.description] = (count[m.description] or 0) + 1
  end
  local ids = {}
  for _, m in ipairs(mons) do
    local id = m.description
    if id == "" or count[id] > 1 then
      id = (id ~= "" and id .. " " or "") .. "@" .. m.name
    end
    ids[#ids + 1] = id
  end
  table.sort(ids)
  return table.concat(ids, "\n")
end

local function layout_ids(layout)
  local ids = {}
  for _, m in ipairs(layout.monitors or {}) do
    ids[#ids + 1] = m.id
  end
  table.sort(ids)
  return table.concat(ids, "\n")
end

local function read_layouts()
  local names = {}
  local p = io.popen("ls '" .. layouts_dir .. "' 2>/dev/null")
  if p then
    for f in p:lines() do
      local name = f:match("^(.+)%.lua$")
      if name then
        names[#names + 1] = name
      end
    end
    p:close()
  end
  table.sort(names)
  local out = {}
  for _, name in ipairs(names) do
    local ok, layout = pcall(dofile, layouts_dir .. "/" .. name .. ".lua")
    if ok and type(layout) == "table" then
      out[#out + 1] = { name = name, layout = layout }
    end
  end
  return out
end

local function read_current()
  local f = io.open(current_file, "r")
  if not f then
    return nil
  end
  local name = f:read("l")
  f:close()
  return name
end

local function restore_layout()
  local want = connected_ids()
  local layouts = read_layouts()
  local current = read_current()
  local pick
  for _, l in ipairs(layouts) do
    if l.name == current and layout_ids(l.layout) == want then
      pick = l
    end
  end
  if not pick then
    for _, l in ipairs(layouts) do
      if l.layout.auto ~= false and layout_ids(l.layout) == want then
        pick = l
        break
      end
    end
  end
  if not pick then
    return
  end
  for _, m in ipairs(pick.layout.monitors) do
    hl.monitor(m.rule)
  end
end

hl.on("hyprland.start", restore_layout)
hl.on("monitor.added", restore_layout)
hl.on("monitor.removed", restore_layout)
-- A config reload drops runtime monitor rules; put the layout back.
hl.on("config.reloaded", restore_layout)
