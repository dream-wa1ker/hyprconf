-- Offline shared-action regression tests. No compositor IPC or application launches.
local directory = arg[0]:match("^(.*[/])") or "./"
local config = arg[1] or directory .. ".."
package.path = config .. "/?.lua;" .. config .. "/?/init.lua;" .. package.path
local monitors = { { name = "eDP-1", id = 1 }, { name = "DP-1", id = 2 } }
local normal = {
    { addressable_name = "1", special = false },
    { addressable_name = "4", special = false },
}
local overlays, windows, calls, timers, events = {}, {}, {}, {}, {}
local focused, active_monitor = nil, monitors[1]
local scratch = { addressable_name = "special:special", special = true }
local music = { addressable_name = "special:music", special = true }
local scopes = { ["1"] = normal[1], ["4"] = normal[2],
    [scratch.addressable_name] = scratch, [music.addressable_name] = music,
    ["special:sysmon"] = { addressable_name = "special:sysmon", special = true } }
for _, monitor in ipairs(monitors) do
    function monitor:set_special_workspace(value) overlays[self.id] = value end
end
local function fire(event)
    for _, cb in ipairs(events[event] or {}) do cb() end
end
local function flush()
    local pending = timers; timers = {}
    for _, cb in ipairs(pending) do cb() end
end
hl = {
    config = function() end,
    on = function(event, cb) events[event] = events[event] or {}; table.insert(events[event], cb) end,
    timer = function(cb) timers[#timers + 1] = cb; return {} end,
    get_config = function() return true end,
    get_monitors = function() return monitors end,
    get_active_monitor = function() return active_monitor end,
    get_active_window = function() return focused end,
    get_active_workspace = function(m) return normal[(m or active_monitor).id] end,
    get_active_special_workspace = function(m) return overlays[(m or active_monitor).id] end,
    get_windows = function(query)
        local out = {}
        for _, win in ipairs(windows) do
            if win.mapped and win.workspace.addressable_name == query.workspace then out[#out + 1] = win end
        end
        return out
    end,
    workspace_rule = function() return { set_enabled = function() end } end,
    dsp = {
        workspace = { toggle_special = function(name) return { toggle = name } end },
        window = { move = function(spec) return spec end },
    },
    dispatch = function(spec)
        calls[#calls + 1] = spec
        if spec.toggle then
            local target = "special:" .. spec.toggle
            local current = overlays[active_monitor.id]
            if current and current.addressable_name == target then overlays[active_monitor.id] = nil
            else overlays[active_monitor.id] = scopes[target] end
        else
            assert(spec.follow == false, "scratchpad moves must not follow")
            assert(spec.window == "address:" .. focused.address, "move must target the captured window")
            -- Simulate events arriving before final workspace bookkeeping.
            fire("window.move_to_workspace")
            focused.workspace = assert(scopes[spec.workspace])
        end
    end,
}
local scratchpad = require("hyprland.lib.scratchpad")
local visibility = require("hyprland.lib.special_workspace")
local lifecycle = require("hyprland.lib.special_workspaces")
lifecycle.install(); flush()
scratchpad.show(); fire("workspace.special_active"); flush()
assert(overlays[1] == scratch, "explicit show must keep an empty scratchpad open")
fire("window.close"); flush()
assert(overlays[1] == scratch, "unrelated close must not dismiss an intentionally empty overlay")
scratchpad.toggle(); fire("workspace.special_active"); flush()
assert(overlays[1] == nil, "empty overlays must still toggle closed")
visibility.show("music"); fire("workspace.special_active"); flush()
assert(overlays[1] == music, "empty music workspace must also be allowed")
visibility.hide("music"); fire("workspace.special_active"); flush()
local a = { address = "a", mapped = true, workspace = normal[1], monitor = monitors[1] }
local b = { address = "b", mapped = true, workspace = scratch, monitor = monitors[1] }
windows = { a }; focused = a
scratchpad.send()
assert(a.workspace == scratch and calls[#calls].follow == false)
assert(overlays[1] == nil, "sending a window must not reveal the scratchpad")
flush()
scratchpad.show(); assert(overlays[1] == scratch)
local count = #calls
scratchpad.show(); assert(#calls == count, "show must be idempotent")
scratchpad.send(); assert(#calls == count, "already parked windows must not move again")
overlays[1] = music
scratchpad.hide(); assert(overlays[1] == music, "hide must not close a different overlay")
scratchpad.show(); assert(overlays[1] == scratch)
windows = { a, b }
scratchpad.restore()
assert(a.workspace == normal[1] and overlays[1] == scratch)
flush(); assert(overlays[1] == scratch, "remaining scratchpad windows must keep the overlay open")
focused = b
scratchpad.restore()
assert(b.workspace == normal[1])
flush(); assert(overlays[1] == nil, "last-window return must close the empty overlay")
count = #calls
scratchpad.restore(); assert(#calls == count, "return on a normal workspace must do nothing")
b.workspace = music
scratchpad.restore(); assert(#calls == count, "scratchpad return must not hijack music windows")
-- Return to the normal workspace on the window's monitor, not whichever monitor has focus.
b.workspace = scratch; b.monitor = monitors[2]; overlays[2] = scratch
scratchpad.restore()
assert(b.workspace == normal[2], "return destination must belong to the window's monitor")
flush(); assert(overlays[2] == nil)
focused = nil
scratchpad.send(); scratchpad.restore()
a.mapped = false; focused = a
count = #calls
scratchpad.send(); scratchpad.restore(); assert(#calls == count)
-- Verify the real keyboard and gesture catalogs reference exactly the same actions.
package.loaded["hyprland.lib.keybinds"] = { register = function(records) return records end }
local bindings = require("hyprland.keybinds")
local by_id = {}
for _, entry in ipairs(bindings) do by_id[entry.id] = entry end
assert(by_id.moveWindowToSpecialWorkspace.action == scratchpad.send)
assert(by_id.moveWindowOutOfSpecialWorkspace.action == scratchpad.restore)
assert(by_id.specialWorkspace.action == scratchpad.toggle)
local gestures = {}
hl.gesture = function(spec) gestures[spec.fingers .. (spec.mods or "") .. spec.direction] = spec end
require("hyprland.gestures")
assert(gestures["3SHIFTdown"].action == by_id.moveWindowToSpecialWorkspace.action)
assert(gestures["3SHIFTup"].action == by_id.moveWindowOutOfSpecialWorkspace.action)
assert(gestures["3up"].action == scratchpad.show and gestures["3down"].action == scratchpad.hide)
count = #calls
by_id.sysmonWorkspace.action()
assert(by_id.communicationWorkspace == nil and by_id.leftBarToggle.key == "SUPER + D")
assert(#calls == count + 1 and overlays[1].addressable_name == "special:sysmon",
    "other empty overlays must also open")
fire("workspace.special_active"); flush()
assert(overlays[1].addressable_name == "special:sysmon")
print("PASS: keyboard/gesture parity, intentional empty overlays, silent sends, explicit returns, remaining/last windows and per-monitor routing")
