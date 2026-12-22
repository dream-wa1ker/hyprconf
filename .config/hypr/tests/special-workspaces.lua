-- Run: lua ~/.config/hypr/tests/special-workspaces.lua [live config path]
local directory = arg[0]:match("^(.*[/])") or "./"
local config = arg[1] or directory .. ".."
package.path = config .. "/?.lua;" .. config .. "/?/init.lua;" .. package.path
local monitors = { { id = 1, name = "eDP-1" }, { id = 2, name = "DP-1" } }
local normal = { [1] = { addressable_name = "1" }, [2] = { addressable_name = "2" } }
local special = { [1] = { special = true, addressable_name = "special:special" },
    [2] = { special = true, addressable_name = "special:music" } }
local windows = { ["1"] = {}, ["2"] = { { floating = true } },
    ["special:special"] = { {} }, ["special:music"] = { {} } }
local events, timers = {}, {}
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
    workspace_rule = function() error("special lifecycle must not override workspace gaps") end,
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
helper.install(); helper.install()
assert(#timers == 1, "installation must be idempotent")
flush()
-- Changes underneath an overlay must not add any workspace rules.
windows["1"] = { {} }
events["window.open"](); events["window.move_to_workspace"]()
assert(#timers == 1, "events should coalesce")
flush()
windows["1"] = {}; events["window.close"](); flush()
normal[1] = { addressable_name = "2" }
events["workspace.active"](); flush()
assert(special[1] ~= nil and special[2] ~= nil)
-- Move an overlay to another monitor, then empty it.
special[2], special[1] = special[1], nil
events["workspace.move_to_monitor"](); flush()
windows["special:special"] = {}; events["window.move_to_workspace"](); flush()
assert(special[2] == nil, "empty overlay must still close")
-- Respect the native close-on-empty switch.
close_empty = false
special[2] = { special = true, addressable_name = "special:special" }
windows["special:special"] = { {} }
events["workspace.special_active"](); flush()
windows["special:special"] = {}; events["window.close"](); flush()
assert(special[2] ~= nil, "disabled close-on-empty must keep the overlay open")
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
print("PASS: no gap overrides, multi-monitor lifecycle, event coalescing and empty-special handling")
