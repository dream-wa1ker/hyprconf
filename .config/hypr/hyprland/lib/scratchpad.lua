-- Scratchpad actions shared by keyboard shortcuts and gestures.
-- Functions act only when invoked; requiring this module has no side effects.
local M = {}
local name = "special"
local selector = "special:" .. name

-- Use the same guarded visibility actions as music and other named overlays.
local special = require("hyprland.lib.special_workspace")
function M.show() special.show(name) end
function M.hide() special.hide(name) end
function M.toggle() special.toggle(name) end

function M.send()
    local win = hl.get_active_window()
    if not (win and win.mapped and win.workspace) then return end
    if win.workspace.addressable_name == selector then return end
    hl.dispatch(hl.dsp.window.move({
        window = "address:" .. win.address, workspace = selector, follow = false,
    }))
end

function M.restore()
    local win = hl.get_active_window()
    if not (win and win.mapped and win.workspace and win.monitor) then return end
    if win.workspace.addressable_name ~= selector then return end
    local normal = hl.get_active_workspace(win.monitor)
    if not (normal and normal.addressable_name and not normal.special) then return end
    -- Keep the scratchpad open when it still contains other windows.
    hl.dispatch(hl.dsp.window.move({
        window = "address:" .. win.address, workspace = normal.addressable_name, follow = false,
    }))
end

return M
