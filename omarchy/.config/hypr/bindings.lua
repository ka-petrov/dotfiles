-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- Switch English/Russian on all keyboards without replacing a default shortcut.
o.bind("SUPER + ALT + I", "Switch English/Russian layout", "hyprctl switchxkblayout all next")

-- Vim-style window focus and movement, replacing the arrow shortcuts.
-- SUPER+J/K/L previously toggled split, opened keybindings, and cycled layout.
for _, arrow in ipairs({ "LEFT", "DOWN", "UP", "RIGHT" }) do
  hl.unbind("SUPER + " .. arrow)
  hl.unbind("SUPER + SHIFT + " .. arrow)
end

o.rebind("SUPER + H", "Focus on left window", hl.dsp.focus({ direction = "l" }))
o.rebind("SUPER + J", "Focus on below window", hl.dsp.focus({ direction = "d" }))
o.rebind("SUPER + K", "Focus on above window", hl.dsp.focus({ direction = "u" }))
o.rebind("SUPER + L", "Focus on right window", hl.dsp.focus({ direction = "r" }))

o.bind("SUPER + SHIFT + H", "Swap window to the left", hl.dsp.window.swap({ direction = "l" }))
o.bind("SUPER + SHIFT + J", "Swap window down", hl.dsp.window.swap({ direction = "d" }))
o.bind("SUPER + SHIFT + K", "Swap window up", hl.dsp.window.swap({ direction = "u" }))
o.bind("SUPER + SHIFT + L", "Swap window to the right", hl.dsp.window.swap({ direction = "r" }))

-- Preserve split and keybinding help on freed arrows; no forward layout shortcut.
o.bind("SUPER + RIGHT", "Toggle window split", hl.dsp.layout("togglesplit"))
o.bind("SUPER + LEFT", "Keybindings", "omarchy-menu-keybindings")
o.rebind("SUPER + SHIFT + W", "Work Layout", [[msg=$(hyprctl eval 'dofile(os.getenv("HOME") .. "/.config/omarchy/work-layout.lua")("apply")' 2>&1) || notify-send 'Work Layout' "$msg"]])

-- App launch
o.bind("SUPER + B", "New Brave window", { launch = "brave --new-window" })
o.rebind("SUPER + SHIFT + B", "New Chromium window", { launch = "chromium --new-window" })
o.bind("SUPER + E", "New Emacs window", { launch = "emacsclient --create-frame --no-wait --alternate-editor=" })

o.rebind("SUPER + M", "Focus or open Thunderbird", { launch = "thunderbird", focus = "^(org[.]mozilla[.])?thunderbird$" })
o.rebind("SUPER + W", "Focus or open Slack", { launch = "slack", focus = "^slack$" })
o.rebind("SUPER + S", "Focus or open Spotify", { launch = "spotify", focus = "^spotify$" })
o.rebind("SUPER + G", "Focus or open Telegram", { launch = "Telegram", focus = "^(org[.]telegram[.]desktop|TelegramDesktop|Telegram)$" })

-- Replace the default Hey email web app with graphical Emacs.
-- o.rebind("SUPER + SHIFT + E", "Emacs", { launch = "emacs" })
-- o.rebind("SUPER + SHIFT + M", "Mail", { launch = "thunderbird" })
-- o.rebind("SUPER + SHIFT + W", "Slack", { launch = "slack" })
-- o.rebind("SUPER + SHIFT + T", "Telegram", { launch = "Telegram" })

-- External display is the main desktop; laptop is one auxiliary workspace.
require("hypr.docked-workspaces")
