-- Test both choices without launching apps or changing the live primary setting.
local directory = arg[0]:match("^(.*[/])") or "./"
local config = arg[1] or directory .. ".."
package.path = config .. "/?.lua;" .. config .. "/?/init.lua;" .. package.path
local file = assert(io.open(config .. "/hyprland/variables.lua"))
local source = file:read("*a"); file:close()
for _, primary in ipairs({ "kitty", "foot" }) do
    local patched, count = source:gsub('local primaryTerminal = "[^"]+"',
        'local primaryTerminal = "' .. primary .. '"', 1)
    assert(count == 1)
    local vars = assert(load(patched, "@variables.lua"))()
    local secondary = primary == "kitty" and "foot" or "kitty"
    assert(vars.apps.terminal.command == primary)
    assert(vars.apps.secondaryTerminal.command == secondary)
    assert(vars.apps.terminal.classes[1] == primary)
    assert(vars.apps.secondaryTerminal.classes[1] == secondary)
    package.loaded["hyprland.variables"] = vars
    for _, name in ipairs({ "hyprland.lib.apps", "hyprland.functions", "hyprland.keybinds" }) do
        package.loaded[name] = nil
    end
    package.loaded["hyprland.lib.keybinds"] = { register = function(entries) return entries end }
    hl = { on = function() end, dsp = { exec_cmd = function(command, effects)
        return { command = command, effects = effects }
    end } }
    local apps = require("hyprland.lib.apps")
    local records = require("hyprland.keybinds")
    local by_id = {}
    for _, entry in ipairs(records) do by_id[entry.id] = entry end
    assert(by_id.terminal.key == "SUPER + Return")
    assert(by_id.secondaryTerminal.key ~= by_id.terminal.key, "terminals need distinct shortcuts")
    assert(by_id.terminal.build_action().command == primary)
    assert(by_id.secondaryTerminal.build_action().command == secondary)
    assert(apps.command("editor"):match("^" .. primary .. " "))
    assert(apps.command("fileManager") == "luciole")
    assert(apps.find(primary) == vars.apps.terminal)
    assert(apps.find(secondary) == vars.apps.secondaryTerminal)
    assert(by_id.floatingTerminal.build_action().command == primary)
end
print("PASS: Kitty/Foot primary-secondary swap, shortcut commands, class matching and wrapped/floating apps")
