-- Application records, launch commands, and floating rules.
-- Requiring this library has no compositor or filesystem side effects.
local vars = require("hyprland.variables")
local geometry = require("hyprland.lib.geometry")
local lib = require("hyprland.lib")
local M = {}
local fields = {
    command = true,
    terminal = true,
    classes = true,
    geometry = true,
    auto_float = true,
    shared_process = true,
    exec_args = true
}

local function string_list(value, label)
    if type(value) ~= "table" then return nil, label .. " must be a list" end
    local count = 0
    for key, item in pairs(value) do
        if type(key) ~= "number" or key % 1 ~= 0 or key < 1
            or type(item) ~= "string" or item == "" then
            return nil, label .. " must be a dense list of nonempty strings"
        end
        count = count + 1
    end
    for index = 1, count do
        if value[index] == nil then return nil, label .. " cannot contain holes" end
    end
    return true
end

local function validate(app)
    for key in pairs(app) do
        if not fields[key] then return nil, "unknown application field: " .. tostring(key) end
    end
    if app.command ~= nil and (type(app.command) ~= "string" or not app.command:match("%S")) then
        return nil, "command must be a nonempty string"
    end
    for _, key in ipairs({ "terminal", "auto_float", "shared_process" }) do
        if app[key] ~= nil and type(app[key]) ~= "boolean" then return nil, key .. " must be a boolean" end
    end
    for _, key in ipairs({ "classes", "exec_args" }) do
        if app[key] ~= nil then
            local ok, err = string_list(app[key], key)
            if not ok then return nil, err end
        end
    end
    if app.geometry ~= nil then
        local ok, err = geometry.validate_spec(app.geometry)
        if not ok then return nil, err end
    end
    if not app.command and not (app.classes and #app.classes > 0) then
        return nil, "application needs a command or window classes"
    end
    if (app.auto_float or app.shared_process) and not (app.classes and #app.classes > 0) then
        return nil, "auto_float/shared_process requires explicit window classes"
    end
    return true
end

function M.ids()
    local ids = {}
    for id in pairs(vars.apps) do ids[#ids + 1] = id end
    table.sort(ids)
    return ids
end

function M.get(id)
    return assert(vars.apps[id], "Unknown application: " .. tostring(id))
end

-- IDs and commands are exact; window class aliases match case-insensitively.
function M.find(key)
    if type(key) ~= "string" then return nil end
    if vars.apps[key] then return vars.apps[key] end
    local ids = M.ids()
    for _, id in ipairs(ids) do
        if vars.apps[id].command == key then return vars.apps[id] end
    end
    for _, id in ipairs(ids) do
        local app = vars.apps[id]
        for _, class in ipairs(app.classes or {}) do
            if class:lower() == key:lower() then return app end
        end
    end
end

function M.geometry_for(key)
    local app = M.find(key)
    return app and app.geometry or vars.defaultRule
end

local function append_args(command, args)
    local ok, err = string_list(args, "args")
    assert(ok, err)
    for _, arg in ipairs(args) do command = command .. " " .. lib.shell_quote(arg) end
    return command
end

-- Commands are trusted shell fragments; appended positional arguments are quoted.
function M.command(id, args)
    local app = M.get(id)
    local command = assert(app.command, "Application has no launch command: " .. id)
    command = append_args(command, args or {})
    if app.terminal then
        assert(id ~= "terminal", "The terminal application cannot wrap itself")
        local terminal = M.get("terminal")
        local prefix = append_args(assert(terminal.command, "Terminal has no command"), terminal.exec_args or { "-e" })
        command = prefix .. " " .. command
    end
    return command
end

function M.float_rule(key, extra)
    local effects, err = geometry.rule_effects(M.geometry_for(key))
    assert(effects, err)
    for name, value in pairs(extra or {}) do effects[name] = value end
    return effects
end

-- Shared-process apps create windows outside the launcher process tree. Arm a
-- class rule only around this request; existing windows keep their own layout.
local launch_rules, pending_launches = {}, {}
local watching_launches = false
local function clear_launch(id, request)
    if pending_launches[id] ~= request then return end
    request.rule:set_enabled(false)
    pending_launches[id] = nil
end

local function shared_launch(id, command, effects)
    if not watching_launches then
        watching_launches = true
        hl.on("window.open", function(win)
            if not (win and win.mapped) then return end
            for app_id, request in pairs(pending_launches) do
                if not request.consumed and M.find(win.class) == M.get(app_id) then
                    request.consumed = true
                    -- Let the mapping event finish before disabling its static rule.
                    hl.timer(function() clear_launch(app_id, request) end,
                        { timeout = 1, type = "oneshot" })
                end
            end
        end)
    end
    local previous = pending_launches[id]
    if previous then clear_launch(id, previous) end
    if effects then
        local mode = effects.pseudo and "pseudo" or "float"
        local key = id .. "." .. mode
        local rule = launch_rules[key]
        if not rule then
            local spec = {}
            for name, value in pairs(effects) do spec[name] = value end
            spec.name = "launch." .. key
            spec.match = { class = geometry.class_pattern(id, { classes = M.get(id).classes }) }
            spec.enabled = false
            rule = hl.window_rule(spec)
            launch_rules[key] = rule
        end
        local request = { rule = rule }
        pending_launches[id] = request
        rule:set_enabled(true)
        -- Failed launches must not leave a permanent class rule behind.
        hl.timer(function() clear_launch(id, request) end,
            { timeout = 5000, type = "oneshot" })
    end
    return hl.dispatch(hl.dsp.exec_cmd(command, effects))
end

-- Building a binding never launches an application or registers a rule.
function M.launch(id, options)
    options = options or {}
    local effects
    if options.floating or options.pseudo then
        effects = M.float_rule(id, { float = options.floating, pseudo = options.pseudo })
    end
    local command = M.command(id, options.args)
    if M.get(id).shared_process then
        local ok, err = validate(M.get(id))
        assert(ok, id .. ": " .. tostring(err))
        return function() return shared_launch(id, command, effects) end
    end
    return hl.dsp.exec_cmd(command, effects)
end

function M.floating_rule(id)
    local app = M.get(id)
    if not app.auto_float then return nil end
    local ok, err = validate(app)
    assert(ok, id .. ": " .. tostring(err))
    local effects = M.float_rule(id, { float = true })
    effects.name = "float." .. id
    effects.match = { class = geometry.class_pattern(id, { classes = app.classes }) }
    return effects
end

return M
