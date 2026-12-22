-- Offline full-config construction: no compositor, commands, timers, or window actions run.
-- Run: lua tests/hyprland-config.lua [config-directory] [--snapshot]
local directory = arg[0]:match("^(.*[/])") or "./"
local config = arg[1] or directory .. ".."
package.path = config .. "/?.lua;" .. config .. "/?/init.lua;" .. package.path
local output, errors = print, {}
print = function(message) errors[#errors + 1] = tostring(message) end
local state = { config = {}, env = {}, bindings = {}, gestures = {}, windows = {}, workspaces = {}, layers = {},
    animations = {}, curves = {}, startup = {} }
local function merge(base, patch)
    for k, v in pairs(patch) do
        if type(v) == "table" and type(base[k]) == "table" then merge(base[k], v)
        else base[k] = v end
    end
end
local function encode(value)
    if type(value) == "function" then return '"<callback>"' end
    if type(value) ~= "table" then return string.format("%q", value) end
    local keys, out = {}, {}
    for k in pairs(value) do keys[#keys + 1] = k end
    table.sort(keys, function(a,b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do out[#out + 1] = "[" .. encode(k) .. "]=" .. encode(value[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end
local events, scope = {}, "default"
local function dispatcher(path)
    return setmetatable({}, {
        __index = function(_, key) return dispatcher(path .. "." .. key) end,
        __call = function(_, ...) return { dispatcher = path, args = table.pack(...) } end,
    })
end
hl = {
    dsp = dispatcher("hl.dsp"),
    config = function(spec) merge(state.config, spec) end,
    env = function(k,v) state.env[k] = v end,
    monitor = function() end,
    bind = function(key, action, options)
        local entry = { key = key, scope = scope, action = action, options = options }
        state.bindings[#state.bindings + 1] = entry; return entry
    end,
    define_submap = function(name, fn) local before = scope; scope = name; fn(); scope = before end,
    window_rule = function(spec) state.windows[#state.windows + 1] = spec; return {} end,
    workspace_rule = function(spec)
        local previous = state.workspaces[spec.workspace] or {}
        merge(previous, spec); state.workspaces[spec.workspace] = previous
        return { set_enabled = function() end }
    end,
    layer_rule = function(spec) state.layers[#state.layers + 1] = spec; return {} end,
    curve = function(name, spec) state.curves[name] = spec end,
    animation = function(spec) state.animations[spec.leaf] = spec end,
    gesture = function(spec) state.gestures[#state.gestures + 1] = spec end,
    on = function(name, cb) events[name] = events[name] or {}; table.insert(events[name], cb) end,
    timer = function() return {} end,
    get_monitors = function() return {} end,
    exec_cmd = function(command) state.startup[#state.startup + 1] = command end,
    notification = { create = function(spec) errors[#errors + 1] = spec.text end },
}
-- Old-loader snapshots may inspect existing scaffolding; never create it during a test.
local lib = require("hyprland.lib")
lib.ensure_dir = function() end
lib.write_file_if_missing = function() return false end
assert(loadfile(config .. "/hyprland.lua"))()
for _, command in ipairs(state.startup) do
    assert(command ~= "hyprpm reload", "plugin manager must not run on config reload")
end
for _, callback in ipairs(events["hyprland.start"] or {}) do callback() end
local plugin_loads = 0
for _, command in ipairs(state.startup) do
    if command == "hyprpm reload" then plugin_loads = plugin_loads + 1 end
end
assert(plugin_loads == 1, "enabled plugins must be loaded once at session start")
table.sort(state.startup)
table.sort(state.bindings, function(a,b) return encode(a) < encode(b) end)
assert(#errors == 0, table.concat(errors, "\n"))
assert(#state.bindings == 193, "binding count changed")
assert(#state.gestures == 9, "gesture count changed")
for _, command in ipairs(state.startup) do assert(not command:find(".dotfiles", 1, true), "retired startup dependency") end
for _, bind in ipairs(state.bindings) do assert(not encode(bind):find(".dotfiles", 1, true), "retired binding dependency") end
state.variables = require("hyprland.variables")
assert(state.variables.apps.fileManager.command == "luciole" and not state.variables.apps.fileManager.terminal)
assert(state.variables.apps.spotify.command == "spotify-launcher")
assert(state.config.decoration.blur.size == 6)
assert(#(events["window.open"] or {}) >= 2, "Spotify reveal or special-gap event missing")
if arg[2] == "--snapshot" then
    for _, key in ipairs({ "config", "env", "variables", "bindings", "gestures", "windows", "workspaces", "layers", "animations", "curves", "startup" }) do
        output(key .. "=" .. encode(state[key]))
    end
else
    output("PASS: full config loads; 193 bindings, 9 gestures, merged apps/settings, startup and event handlers")
end
