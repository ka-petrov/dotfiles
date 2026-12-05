-- Docked workflow: external workspace navigation, one fixed laptop workspace.
-- Keep Omarchy's monitor identity and unplug/replug recovery implementation.
local M = {}
o.docked = M

local function laptop()
  return hl.get_monitor("eDP-1")
end

local function external()
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name ~= "eDP-1" and not monitor.disabled
      and (not monitor.mirror_of or monitor.mirror_of == "none") then
      return monitor
    end
  end
end

local function primary()
  return external() or laptop() or hl.get_active_monitor()
end

local function place(id, monitor)
  local workspace = hl.get_workspace(id)
  if workspace and workspace.monitor and workspace.monitor.name ~= monitor.name then
    hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = monitor.name }))
  end
end

-- Register expressions so Omarchy's keybinding menu can replay these actions.
local function action(fn, expression)
  o.bind_expressions[fn] = expression
  return fn
end

function M.focus(slot)
  return action(function()
    local monitor = primary()
    if monitor then
      o.workspaces.focus(slot, monitor.name)()
    end
  end, "o.docked.focus(" .. slot .. ")")
end

function M.move(slot, follow)
  return action(function()
    local window = hl.get_active_window()
    local monitor = primary()
    if not window or not monitor then return end
    local id = o.workspaces.workspace_id(monitor, slot)
    hl.dispatch(hl.dsp.window.move({
      workspace = tostring(id), follow = follow ~= false,
      window = "address:" .. window.address,
    }))
    place(id, monitor)
    if follow ~= false then o.workspaces.focus(slot, monitor.name)() end
  end, "o.docked.move(" .. slot .. ", " .. tostring(follow ~= false) .. ")")
end

function M.focus_laptop()
  local monitor = laptop()
  if not monitor then return end
  if external() then
    o.workspaces.focus(1, monitor.name)()
  else
    hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
  end
end

function M.focus_primary()
  local monitor = primary()
  if monitor then hl.dispatch(hl.dsp.focus({ monitor = monitor.name })) end
end

function M.move_laptop()
  local monitor = laptop()
  local window = hl.get_active_window()
  if not monitor or not window then return end
  local id = o.workspaces.workspace_id(monitor, 1)
  hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = true,
    window = "address:" .. window.address }))
  place(id, monitor)
  M.focus_laptop()
end

function M.send_primary()
  local monitor = primary()
  local workspace = monitor and monitor.active_workspace
  if not workspace then return end
  local first = o.workspaces.workspace_id(monitor, 1)
  M.move(workspace.id - first + 1)()
end

function M.cycle(selector)
  return action(function()
    M.focus_primary()
    hl.dispatch(hl.dsp.focus({ workspace = selector }))
  end, "o.docked.cycle(" .. string.format("%q", selector) .. ")")
end

-- Consolidate any other laptop workspaces onto matching external slots.
-- Slot 1 is deliberately left alone: it is the fixed auxiliary desktop.
local function arrange(focus_primary)
  local panel, main = laptop(), external()
  if not panel or not main then return end
  local first = o.workspaces.workspace_id(panel, 1)
  for _, workspace in ipairs(hl.get_workspaces()) do
    if workspace.monitor and workspace.monitor.name == panel.name
      and workspace.id > first and workspace.id < first + 10 then
      local target = o.workspaces.workspace_id(main, workspace.id - first + 1)
      for _, window in ipairs(hl.get_windows()) do
        if window.workspace and window.workspace.id == workspace.id then
          hl.dispatch(hl.dsp.window.move({
            workspace = tostring(target), follow = false,
            window = "address:" .. window.address,
          }))
        end
      end
      place(target, main)
    end
  end
  -- A silent move to a new workspace can create it on the currently focused
  -- monitor; put all external slots on their intended output explicitly.
  local main_first = o.workspaces.workspace_id(main, 1)
  for _, workspace in ipairs(hl.get_workspaces()) do
    if workspace.id >= main_first and workspace.id < main_first + 10 then
      place(workspace.id, main)
    end
  end
  -- set_workspace does not steal keyboard focus from the primary display.
  panel:set_workspace({ workspace = tostring(first) })
  if focus_primary then M.focus_primary() end
end

-- Omarchy reconciles outputs first. Defer our arrangement until it has finished.
local function schedule(focus_primary)
  hl.timer(function() arrange(focus_primary) end,
    { type = "oneshot", timeout = 100 })
end

hl.on("hyprland.start", function() schedule(true) end)
hl.on("config.reloaded", function() schedule(false) end)
hl.on("monitor.added", function() schedule(true) end)
hl.on("workspace.active", function()
  local panel = laptop()
  if not panel or not external() then return end
  local workspace = panel.active_workspace
  local fixed = o.workspaces.workspace_id(panel, 1)
  if workspace and not workspace.special and workspace.id ~= fixed then
    schedule(false)
  end
end)

for slot = 1, 10 do
  local key = "code:" .. tostring(slot + 9)
  o.rebind("SUPER + " .. key, "Primary workspace " .. slot, M.focus(slot))
  o.rebind("SUPER + SHIFT + " .. key, "Move window to primary workspace " .. slot, M.move(slot))
  o.rebind("SUPER + SHIFT + ALT + " .. key, "Move silently to primary workspace " .. slot, M.move(slot, false))
end

o.rebind("SUPER + TAB", "Next primary workspace", M.cycle("m+1"))
o.rebind("SUPER + SHIFT + TAB", "Previous primary workspace", M.cycle("m-1"))
o.rebind("SUPER + CTRL + TAB", "Former primary workspace", M.cycle("previous_per_monitor"))
o.rebind("SUPER + mouse_down", "Next primary workspace", M.cycle("m+1"))
o.rebind("SUPER + mouse_up", "Previous primary workspace", M.cycle("m-1"))
o.bind("SUPER + DOWN", "Focus fixed laptop workspace",
  action(M.focus_laptop, "o.docked.focus_laptop"))
o.bind("SUPER + UP", "Focus primary display",
  action(M.focus_primary, "o.docked.focus_primary"))
o.bind("SUPER + SHIFT + DOWN", "Move window to fixed laptop workspace",
  action(M.move_laptop, "o.docked.move_laptop"))
o.bind("SUPER + SHIFT + UP", "Move window to primary display",
  action(M.send_primary, "o.docked.send_primary"))
