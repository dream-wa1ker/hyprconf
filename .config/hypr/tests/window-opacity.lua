-- Offline opacity behavior tests: no compositor IPC, apps, or commands.
local directory = arg[0]:match("^(.*[/])") or "./"
local config = arg[1] or directory .. ".."
package.path = config .. "/?.lua;" .. config .. "/?/init.lua;" .. package.path
local a = { address = "a", mapped = true, tags = {}, fullscreen = 0 }
local b = { address = "b", mapped = true, tags = {}, fullscreen = 0 }
local current, rules, calls = a, {}, 0
hl = {
    on = function() end,
    get_active_window = function() return current end,
    get_config = function(key) return key == "decoration.fullscreen_opacity" and 1 or .83 end,
    window_rule = function(spec)
        assert(not rules[spec.name], "a percentage rule must be shared/reused")
        rules[spec.name] = spec
        return {}
    end,
    dsp = { window = { tag = function(spec) return spec end } },
    dispatch = function(spec)
        assert(spec.window == "address:" .. current.address)
        calls = calls + 1
        local operation, tag = spec.tag:sub(1,1), spec.tag:sub(2)
        if operation == "+" then table.insert(current.tags, tag)
        else
            for i = #current.tags, 1, -1 do if current.tags[i] == tag then table.remove(current.tags, i) end end
        end
    end,
}
local fn = require("hyprland.functions")
local function level(win)
    for _, tag in ipairs(win.tags) do
        local n = tag:match("^manual_opacity_(%d+)$")
        if n then return tonumber(n) end
    end
end
fn.adjust_window_opacity(-.05)
assert(level(a) == 78, "first step must start at the current configured opacity")
fn.adjust_window_opacity(-.05); assert(level(a) == 73)
assert(rules["manual-opacity.73"].opacity == "0.73 override 0.73 override 0.73 override")
current = b; fn.adjust_window_opacity(-.05)
assert(level(b) == 78 and level(a) == 73, "windows must have independent opacity")
for _=1,40 do fn.adjust_window_opacity(-.05) end
assert(level(b) == 20)
local at_limit = calls
fn.adjust_window_opacity(-.05); assert(calls == at_limit, "clamped repeats should do no work")
for _=1,40 do fn.adjust_window_opacity(.05) end
assert(level(b) == 100)
b.tags[#b.tags + 1] = "unrelated"
fn.reset_window_opacity()
assert(not level(b) and #b.tags == 1 and b.tags[1] == "unrelated", "reset must preserve other tags")
assert(level(a) == 73, "resetting one window must not alter another")
current = a; fn.reset_window_opacity()
a.tags = { "opaque_app" }; fn.adjust_window_opacity(-.05)
assert(level(a) == 95, "opaque app starts at 100%")
fn.reset_window_opacity(); a.tags = {}; a.fullscreen = 2
fn.adjust_window_opacity(-.05); assert(level(a) == 95, "fullscreen starts at configured fullscreen opacity")
fn.reset_window_opacity(); a.fullscreen = 0
-- Native tags may arrive in a string instead of a list.
a.tags = "unrelated,manual_opacity_63"
local original_dispatch = hl.dispatch
hl.dispatch = function(spec)
    local tags = {}
    for tag in a.tags:gmatch("[^,%s]+") do tags[#tags+1] = tag end
    a.tags = tags; hl.dispatch = original_dispatch; original_dispatch(spec)
end
fn.reset_window_opacity(); assert(#a.tags == 1 and a.tags[1] == "unrelated")
current = nil; at_limit = calls
fn.adjust_window_opacity(-.05); fn.reset_window_opacity(); assert(calls == at_limit)
current = { mapped = false, address = "c" }
fn.adjust_window_opacity(-.05); fn.reset_window_opacity(); assert(calls == at_limit)
print("PASS: independent opacity, 5-point steps, clamps, reset, shared rules, opaque/fullscreen defaults and missing windows")
