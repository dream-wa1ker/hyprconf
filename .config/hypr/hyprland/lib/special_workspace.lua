-- Show/hide named special workspaces without moving or resizing their windows.
local M = {}

local function active()
    local monitor = hl.get_active_monitor()
    if not monitor then return nil, nil end
    return hl.get_active_special_workspace(monitor), monitor
end

function M.show(name)
    local workspace, monitor = active()
    if not monitor then return end
    local selector = "special:" .. name
    if workspace and workspace.addressable_name == selector then return end
    hl.dispatch(hl.dsp.workspace.toggle_special(name))
end

function M.hide(name)
    local workspace, monitor = active()
    if monitor and workspace and workspace.addressable_name == "special:" .. name then
        monitor:set_special_workspace(nil)
    end
end

function M.toggle(name)
    local workspace = active()
    if workspace and workspace.addressable_name == "special:" .. name then
        M.hide(name)
    else
        M.show(name)
    end
end

return M
