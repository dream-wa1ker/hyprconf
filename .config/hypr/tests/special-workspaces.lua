-- Run: lua ~/.config/hypr/tests/special-workspaces.lua [live config path]
local directory = arg[0]:match("^(.*[/])") or "./"
local config = arg[1] or directory .. ".."
package.path = config .. "/?.lua;" .. config .. "/?/init.lua;" .. package.path
package.loaded["hyprland.variables"] = {
    specialWorkspaceEmptyLeftGap = 20, specialWorkspaceOccupiedLeftGap = 10,
}
local monitors = { { id = 1, name = "eDP-1" }, { id = 2, name = "DP-1" } }
local normal = { [1] = { addressable_name = "1" }, [2] = { addressable_name = "2" } }
local special = { [1] = { special = true, addressable_name = "special:special" },
    [2] = { special = true, addressable_name = "special:music" } }
local windows = { ["1"] = {}, ["2"] = { { floating = true } },
    ["special:special"] = { {} }, ["special:music"] = { {} } }
local rules, events, timers = {}, {}, {}
local close_empty = true
hl = {
    get_monitors = function() return monitors end,
    get_active_workspace = function(m) return normal[m.id] end,
    get_active_special_workspace = function(m) return special[m.id] end,
    get_windows = function(query)
        assert(query.mapped == true)
        return windows[query.workspace] or {}
    end,
    get_config = function() return close_empty end,
    workspace_rule = function(spec)
        for _, existing in ipairs(rules) do
            if existing.spec.workspace == spec.workspace then return existing end
        end
        local handle = { spec = spec, enabled = spec.enabled, changes = 0 }
        function handle:set_enabled(value) self.enabled = value; self.changes = self.changes + 1 end
        rules[#rules + 1] = handle
        return handle
    end,
    on = function(event, callback) events[event] = callback end,
    timer = function(callback) timers[#timers + 1] = callback; return {} end,
}
for _, m in ipairs(monitors) do
    function m:set_special_workspace(value) special[self.id] = value end
end
local helper = require("hyprland.lib.special_workspaces")
local function flush()
    local callbacks = timers; timers = {}
    for _, cb in ipairs(callbacks) do cb() end
end
local function left(selector)
    local value
    for _, r in ipairs(rules) do
        if r.spec.workspace:find("m[" .. selector .. "]", 1, true) and r.enabled then
            assert(value == nil, "overlapping enabled gap rules")
            value = r.spec.gaps_out.left
            assert(r.spec.gaps_out.top == 10 and r.spec.gaps_out.bottom == 10
                and r.spec.gaps_out.right == 10)
        end
    end
    return value
end
helper.install(); helper.install()
assert(#timers == 1, "installation must be idempotent")
flush()
assert(left("eDP-1") == 20 and left("DP-1") == 10,
    "each monitor must inspect its own underlying workspace; floating windows count")
assert(#rules == 4)
helper.update_gaps()
assert(#rules == 4 and rules[1].changes == 1, "unchanged state must not recreate/toggle rules")
windows["1"] = { {} }
events["window.open"](); events["window.move_to_workspace"]()
assert(#timers == 1, "events should coalesce")
flush(); assert(left("eDP-1") == 10)
windows["1"] = {}; events["window.close"](); flush()
assert(left("eDP-1") == 20)
normal[1] = { addressable_name = "2" }
events["workspace.active"](); flush(); assert(left("eDP-1") == 10)
-- Move the overlay to the other monitor without altering workspace order.
special[2], special[1] = special[1], nil
normal[2] = { addressable_name = "1" }
events["workspace.move_to_monitor"](); flush()
assert(left("DP-1") == 20 and left("eDP-1") == nil)
special[2] = nil; events["workspace.special_active"](); flush()
assert(left("DP-1") == nil and left("eDP-1") == nil)
special[2] = { special = true, addressable_name = "special:special" }
events["workspace.special_active"](); flush()
assert(#rules == 4 and left("DP-1") == 20, "reopening must reuse handles")
windows["special:special"] = {}; events["window.move_to_workspace"](); flush()
assert(special[2] == nil and left("DP-1") == nil, "empty overlay must still close")
close_empty = false
special[2] = { special = true, addressable_name = "special:special" }
events["config.reloaded"](); flush()
assert(special[2] ~= nil and left("DP-1") == 20,
    "gap behavior must remain independent of close_special_on_empty")
-- Manually opened empty overlays survive opening, reload, and unrelated window events.
close_empty = true
special[2] = nil; events["workspace.special_active"](); flush()
special[2] = { special = true, addressable_name = "special:special" }
events["workspace.special_active"](); flush()
assert(special[2] ~= nil, "explicit empty open must survive")
events["window.close"](); events["config.reloaded"](); flush()
assert(special[2] ~= nil, "unrelated events must not dismiss an empty overlay")
windows["special:special"] = { {} }; events["window.open"](); flush()
windows["special:special"] = {}; events["window.close"](); flush()
assert(special[2] == nil, "nonempty-to-empty transition must still close")
print("PASS: conditional gaps, multi-monitor, floating counts, events, rule reuse and empty-special handling")
