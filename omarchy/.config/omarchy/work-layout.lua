-- One row per workspace, in key order 1..9,0. Within a row, left to right.
local undocked = {
  {"Terminal"}, {"Chromium"}, {"Brave"}, {"Emacs"}, {"Slack"},
  {"Mail"}, {"Spotify"}, {"Terminal"}, {"Terminal"}, {"Terminal"},
}
local docked = {
  {"Terminal", "Terminal", "Terminal"},
  {"Chromium", "Brave"},
  {"Emacs", "Emacs"},
  {"Spotify", "Mail"},
  {"Telegram"},
}
local laptop_output = "eDP-1"
local pinned = {"Slack"} -- Laptop slot 1 when docked

-- Exact, case-insensitive Hyprland app IDs. Terminal is resolved on each run.
local apps = {
  Chromium = {"chromium"}, Brave = {"brave-browser"},
  Emacs = {"emacs"}, Slack = {"slack", "com.slack.slack"},
  Mail = {"org.mozilla.thunderbird", "thunderbird"},
  Spotify = {"spotify", "com.spotify.client"},
  Telegram = {"org.telegram.desktop", "telegramdesktop"},
}

local function terminal_class()
  local pipe = assert(io.popen("xdg-terminal-exec --print-id", "r"))
  local id = (pipe:read("*l") or ""):lower():match("^([^:]+)%.desktop")
  pipe:close()
  assert(id, "Could not identify the default terminal")
  return id == "footclient" and "foot" or id
end

local function take_window(windows, classes, workspace, repeated)
  local best
  for i, w in ipairs(windows) do
    for _, class in ipairs(classes) do
      if w.class:lower() == class or w.initial_class:lower() == class then
        best = best or i
        if w.workspace.id == workspace then
          if not repeated then return table.remove(windows, i) end
          -- Keep the existing left-to-right order of same-app tiles on a rerun.
          if windows[best].workspace.id ~= workspace or w.at.x < windows[best].at.x then
            best = i
          end
        end
        break
      end
    end
  end
  if best then return table.remove(windows, best) end
end

local function plan()
  local panel, external, is_docked
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name == laptop_output then
      if not monitor.is_mirror then panel = monitor end
    else
      is_docked = true
      if not monitor.is_mirror then external = external or monitor end
    end
  end
  local primary = assert(external or panel, "No usable display for Work Layout")
  local layout = is_docked and docked or undocked
  apps.Terminal = {terminal_class()}

  local remaining = {}
  for _, window in ipairs(hl.get_windows()) do
    if window.mapped and window.workspace then table.insert(remaining, window) end
  end
  -- Prefer the most recently used instance when several can fill the same slot.
  table.sort(remaining, function(a, b)
    return a.focus_history_id < b.focus_history_id
  end)

  local rows = {}
  local function add_row(monitor, slot, names)
    local id = o.workspaces.workspace_id(monitor, slot)
    local row = {id = id, monitor = monitor, slot = slot, windows = {}}
    local counts = {}
    for _, name in ipairs(names) do counts[name] = (counts[name] or 0) + 1 end
    for _, name in ipairs(names) do
      local classes = assert(apps[name], "Unknown app in Work Layout: " .. name)
      local w = take_window(remaining, classes, id, counts[name] > 1)
      if w then table.insert(row.windows, w) end
    end
    table.insert(rows, row)
  end
  assert(#layout >= 1 and #layout <= 10, "Expected 1 to 10 workspaces")
  for slot, names in ipairs(layout) do add_row(primary, slot, names) end
  if is_docked then
    if external and panel then
      add_row(panel, 1, pinned)
    else
      -- Closed lid or mirrored displays: use the next workspace for the laptop row.
      assert(#layout < 10, "No free docked workspace for the laptop row")
      add_row(primary, #layout + 1, pinned)
    end
  end
  return rows, remaining, primary, is_docked and "Docked" or "Undocked"
end

local function dispatch(action)
  local result = hl.dispatch(action)
  assert(result.ok, result.error or "Hyprland refused the layout change")
end

local function place(row)
  if #row.windows == 0 then return end
  o.workspaces.focus(row.slot, row.monitor.name)()
  o.workspace_mode({workspace = row.id, mode = "dwindle"})
  for _, w in ipairs(row.windows) do
    if w.group then
      dispatch(hl.dsp.focus({window = w}))
      dispatch(hl.dsp.group.toggle())
    end
    if w.fullscreen ~= 0 or w.fullscreen_client ~= 0 then
      dispatch(hl.dsp.window.fullscreen_state({window = w, internal = 0, client = 0}))
    end
    if w.pinned then dispatch(hl.dsp.window.pin({window = w})) end
    if w.workspace.id ~= row.id then
      dispatch(hl.dsp.window.move({window = w, workspace = tostring(row.id), follow = false}))
    end
    assert(w.workspace.id == row.id and w.monitor.name == row.monitor.name,
      "Could not place " .. w.class .. " on " .. row.monitor.name)
    if #row.windows > 1 and not w.floating then
      dispatch(hl.dsp.window.float({window = w, action = "on"}))
    end
  end
  -- Reinsert into a native tiling tree, splitting the previous tile to its right.
  o.workspaces.focus(row.slot, row.monitor.name)()
  for i, w in ipairs(row.windows) do
    if i > 1 then
      dispatch(hl.dsp.focus({window = row.windows[i - 1]}))
      dispatch(hl.dsp.layout("preselect r"))
    end
    if w.floating then dispatch(hl.dsp.window.float({window = w, action = "off"})) end
    if i > 1 then
      -- Dwindle expresses the left child's share on a 0..2 scale.
      dispatch(hl.dsp.focus({window = w}))
      dispatch(hl.dsp.layout(("splitratio %.6f exact"):format(2 / (#row.windows - i + 2))))
    end
  end
end

return function(mode)
  local rows, extras, primary, state = plan()
  if mode == "preview" then
    local lines = {state}
    for _, row in ipairs(rows) do
      local names = {}
      for _, w in ipairs(row.windows) do table.insert(names, w.class .. " " .. w.address) end
      table.insert(lines, ("%s [%d]: %s"):format(row.monitor.name, row.slot % 10, table.concat(names, " | ")))
    end
    for _, w in ipairs(extras) do table.insert(lines, "Close: " .. w.class .. " " .. w.address) end
    return table.concat(lines, "\n")
  end
  assert(mode == "apply", "Expected preview or apply")
  local active_splits = hl.get_config("dwindle.use_active_for_splits")
  local preserve_split = hl.get_config("dwindle.preserve_split")
  hl.config({dwindle = {use_active_for_splits = true, preserve_split = true}})
  local ok, err = pcall(function()
    for _, row in ipairs(rows) do place(row) end
  end)
  hl.config({dwindle = {use_active_for_splits = active_splits, preserve_split = preserve_split}})
  assert(ok, err)
  -- Request normal app closes after placement, allowing save/close dialogs.
  for _, w in ipairs(extras) do dispatch(hl.dsp.window.close({window = w})) end
  o.workspaces.focus(1, primary.name)()
end
