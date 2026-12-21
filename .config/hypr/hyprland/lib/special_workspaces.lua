-- Work around Hyprland 0.57.2 leaving special workspaces open after silent moves.
-- The native misc.close_special_on_empty option remains the global control.
local M = {}
local vars = require("hyprland.variables")
local installed, pending = false, nil
local gap_rules = {}
local occupied = {}

local function gap(value, fallback)
    if type(value) == "number" and value == value and value >= 0
        and value < math.huge and value % 1 == 0 then return value end
    return fallback
end

-- Rules are retained and toggled: never append a rule on every window event.
-- Register lazily after the static workspace rules so these conditional gaps win.
function M.update_gaps()
    local visible = {}
    for _, monitor in ipairs(hl.get_monitors()) do
        local special = hl.get_active_special_workspace(monitor)
        local normal = hl.get_active_workspace(monitor)
        if special and special.addressable_name and normal and not normal.special then
            local selector = monitor.name
            visible[selector] = true
            local rules = gap_rules[selector]
            if not rules then
                local function rule(match, left)
                    return hl.workspace_rule({
                        workspace = match, enabled = false,
                        gaps_out = { top = 10, right = 10, bottom = 10, left = left },
                    })
                end
                rules = {
                    -- Distinct equivalent selectors: Hyprland reuses identical selectors.
                    empty = rule("s[true]m[" .. selector .. "]",
                        gap(vars.specialWorkspaceEmptyLeftGap, 20)),
                    occupied = rule("m[" .. selector .. "]s[true]",
                        gap(vars.specialWorkspaceOccupiedLeftGap, 10)),
                }
                gap_rules[selector] = rules
            end
            -- Query the normal workspace explicitly; focus may be in the overlay.
            local empty = #hl.get_windows({ workspace = normal.addressable_name, mapped = true }) == 0
            if rules.empty_active ~= empty then
                rules.empty:set_enabled(empty)
                rules.occupied:set_enabled(not empty)
                rules.empty_active = empty
            end
        end
    end
    -- An overlay may move to another monitor or close between checks.
    for selector, rules in pairs(gap_rules) do
        if not visible[selector] and rules.empty_active ~= nil then
            rules.empty:set_enabled(false)
            rules.occupied:set_enabled(false)
            rules.empty_active = nil
        end
    end
end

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
            M.update_gaps()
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
