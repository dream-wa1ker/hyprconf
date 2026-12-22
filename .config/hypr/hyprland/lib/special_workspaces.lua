-- Work around Hyprland 0.57.2 leaving special workspaces open after silent moves.
-- The native misc.close_special_on_empty option remains the global control.
local M = {}
local installed, pending = false, nil
local occupied = {}

-- An explicitly opened empty overlay is valid. Close only a nonempty -> empty
-- transition, not every empty overlay encountered during unrelated events.
function M.close_empty()
    local visible = {}
    local close_on_empty = hl.get_config("misc.close_special_on_empty") == true
    for _, monitor in ipairs(hl.get_monitors()) do
        local workspace = hl.get_active_special_workspace(monitor)
        if workspace and workspace.special and workspace.addressable_name then
            local selector = workspace.addressable_name
            visible[selector] = true
            local has_windows = #hl.get_windows({ workspace = selector, mapped = true }) > 0
            if not has_windows and occupied[selector] and close_on_empty then
                monitor:set_special_workspace(nil)
            end
            occupied[selector] = has_windows
        end
    end
    -- Hiding an overlay ends its tracked occupancy; reopening empty is intentional.
    for selector in pairs(occupied) do
        if not visible[selector] then occupied[selector] = nil end
    end
end

function M.install()
    if installed then return end
    installed = true
    local function schedule()
        -- Move/close events can arrive before the last window leaves its workspace.
        -- Remember that occupancy now, then decide whether to close after bookkeeping.
        for _, monitor in ipairs(hl.get_monitors()) do
            local workspace = hl.get_active_special_workspace(monitor)
            if workspace and workspace.special and workspace.addressable_name
                and #hl.get_windows({ workspace = workspace.addressable_name, mapped = true }) > 0 then
                occupied[workspace.addressable_name] = true
            end
        end
        if pending then return end
        -- Events can precede the final workspace bookkeeping. Check next loop.
        pending = hl.timer(function()
            pending = nil
            M.close_empty()
        end, { timeout = 1, type = "oneshot" })
    end
    for _, event in ipairs({
        "window.open", "window.close", "window.move_to_workspace",
        "workspace.active", "workspace.special_active", "workspace.move_to_monitor",
        "monitor.added", "monitor.removed", "monitor.layout_changed", "config.reloaded",
    }) do
        hl.on(event, schedule)
    end
    schedule()
end

return M
