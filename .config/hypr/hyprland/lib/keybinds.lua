-- Validate one binding catalog, detect collisions, and register native bindings.
-- No override layers or implicit fallback shortcuts.
local M = {}

local function copy(value)
    if type(value) ~= "table" then return value end
    local out = {}; for key, item in pairs(value) do out[key] = copy(item) end
    return out
end

local match = require("hyprland.lib.bind_match")
local normalize = match.key

local function scope_name(scope)
    if scope == nil or scope == "" or scope == "default" or scope == "reset" then return "default" end
    if type(scope) ~= "string" or not scope:match("%S") then return nil, "submap must be a nonempty string" end
    return scope
end

local booleans = {
    repeating = true,
    locked = true,
    release = true,
    non_consuming = true,
    auto_consuming = true,
    transparent = true,
    ignore_mods = true,
    dont_inhibit = true,
    long_press = true,
    submap_universal = true,
    mouse = true,
    click = true,
    drag = true,
    allow_input_capture = true,
}

local function string_list(list)
    if type(list) ~= "table" then return "must be a list" end
    local count = 0
    for key, value in pairs(list) do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 or type(value) ~= "string" or value == "" then
            return "must be a dense list of nonempty strings"
        end
        count = count + 1
    end
    for index = 1, count do if list[index] == nil then return "cannot contain holes" end end
end

local function validate_options(opts)
    if opts == nil then return nil end
    if type(opts) ~= "table" then return "options must be a table" end
    for key, value in pairs(opts) do
        if booleans[key] then
            if type(value) ~= "boolean" then return "options." .. key .. " must be a boolean" end
        elseif key == "description" or key == "desc" then
            if type(value) ~= "string" then return "options." .. key .. " must be a string" end
        elseif key == "device" then
            if type(value) ~= "table" then return "options.device must be a table" end
            for field, item in pairs(value) do
                if field == "inclusive" then
                    if type(item) ~= "boolean" then return "device.inclusive must be a boolean" end
                elseif field == "list" then
                    local err = string_list(item); if err then return "device.list " .. err end
                else
                    return "unknown device option '" .. tostring(field) .. "'"
                end
            end
        else
            return "unknown binding option '" .. tostring(key) .. "'"
        end
    end
    if opts.click and opts.drag then return "click and drag are exclusive" end
    if opts.repeating and (opts.release or opts.long_press or opts.click or opts.drag) then
        return "repeating conflicts with release/long_press/click/drag"
    end
    if opts.mouse and (opts.repeating or opts.release or opts.locked or opts.click or opts.drag) then
        return "mouse conflicts with repeating/release/locked/click/drag"
    end
end

local public_fields = {
    id = true,
    key = true,
    enabled = true,
    description = true,
    action = true,
    build_action = true,
    options = true,
    submap = true
}
local private_fields = { internal = true, parent = true, suffix = true, prefix = true }

local function validate(entry)
    if type(entry) ~= "table" then return "binding must be a table" end
    for field in pairs(entry) do
        if not public_fields[field] and not private_fields[field] then
            return "unknown binding field '" .. tostring(field) .. "'"
        end
    end
    if entry.id ~= nil and (type(entry.id) ~= "string" or entry.id == "") then return "id must be a nonempty string" end
    local _, key_error = normalize(entry.key); if key_error then return key_error end
    if entry.enabled ~= nil and type(entry.enabled) ~= "boolean" then return "enabled must be a boolean" end
    if entry.description ~= nil and type(entry.description) ~= "string" then return "description must be a string" end
    local _, err = scope_name(entry.submap); if err then return err end
    if entry.action ~= nil and entry.build_action ~= nil then return "use either action or build_action" end
    if entry.build_action ~= nil and type(entry.build_action) ~= "function" then return "build_action must be a function" end
    if entry.action ~= nil then
        local kind = type(entry.action)
        if kind ~= "function" and kind ~= "userdata" and kind ~= "table" then return
            "action must be a dispatcher or callback" end
    end
    if not entry.prefix and entry.action == nil and entry.build_action == nil then
        return "binding needs action or build_action"
    end
    return validate_options(entry.options)
end

local function ordered(list, report, label)
    if type(list) ~= "table" then
        report(label .. " must return a table"); return {}
    end
    local indices, names, out = {}, {}, {}
    for key in pairs(list) do
        if type(key) == "number" and key >= 1 and key % 1 == 0 then
            indices[#indices + 1] = key
        elseif type(key) == "string" and key ~= "" then
            names[#names + 1] = key
        else
            report(label .. ": invalid list index")
        end
    end
    table.sort(indices); table.sort(names)
    for _, index in ipairs(indices) do out[#out + 1] = { value = list[index], label = label .. " #" .. index } end
    for _, name in ipairs(names) do out[#out + 1] = { value = list[name], name = name, label = label ..
        " '" .. name .. "'" } end
    return out
end

function M.register(definitions)
    local result = { registered = 0, problems = {}, handles = {} }
    local function report(message)
        result.problems[#result.problems + 1] = message
        print("[Hyprland config] keybinds: " .. message)
    end
    local entries, ids, prefixes = {}, {}, {}
    for _, item in ipairs(ordered(definitions, report, "bindings")) do
        local entry = type(item.value) == "table" and copy(item.value) or item.value
        if type(entry) == "table" and entry.id == nil then entry.id = item.name end
        local err = validate(entry)
        if not err and not entry.id then err = "binding needs an id" end
        if err then
            report(item.label .. ": " .. err)
        elseif ids[entry.id] then
            report("duplicate binding '" .. entry.id .. "' ignored")
        else
            ids[entry.id] = true
            entries[#entries + 1] = entry
            if entry.prefix then prefixes[entry.id] = entry end
        end
    end
    local plans, protected = {}, {}
    for _, entry in ipairs(entries) do
        if not entry.prefix then
            local parent = entry.parent and prefixes[entry.parent]
            if entry.parent and not parent then
                report("binding '" .. entry.id .. "': workspace prefix unavailable")
            elseif (not parent or parent.enabled ~= false) and (entry.internal or entry.enabled ~= false) then
                if parent then entry.key = parent.key .. " + " .. entry.suffix end
                local plan = { id = entry.id, preferred = entry }
                plans[#plans + 1] = plan
                if entry.internal then protected[#protected + 1] = plan end
            end
        end
    end
    local occupied, cache = {}, {}
    local function try_entry(entry, plan)
        local conflict
        if not entry.internal then
            for _, exit in ipairs(protected) do
                if match.overlap(entry, exit.preferred) then conflict = exit.id; break end
            end
        end
        if not conflict then
            for _, previous in ipairs(occupied) do
                if match.overlap(entry, previous.entry) then conflict = previous.id; break end
            end
        end
        if conflict then
            report("binding '" .. (plan.id or entry.key) .. "': shortcut " .. entry.key
                .. " in submap '" .. scope_name(entry.submap) .. "' conflicts with '" .. conflict .. "'")
            return false, "collision"
        end
        local options = copy(entry.options or {})
        if entry.description ~= nil then options.description = entry.description end
        local action
        if entry.build_action then
            local built = cache[plan]
            if not built then
                built = {}; cache[plan] = built
            end
            local factory = entry.build_action
            if not built[factory] then
                local ok, value = pcall(factory)
                local kind = type(value)
                built[factory] = { ok = ok and (kind == "function" or kind == "userdata" or kind == "table"), value =
                value }
            end
            local constructed = built[factory]
            if not constructed.ok then
                report("binding '" .. (plan.id or entry.key) .. "': builder failed: " .. tostring(constructed.value)); return
                false, "failure"
            end
            action = constructed.value
        else
            action = entry.action
        end
        local ok, handle
        local function bind() ok, handle = pcall(hl.bind, entry.key, action, options) end
        local scope = scope_name(entry.submap)
        if scope == "default" then
            bind()
        else
            local scoped_ok, scoped_err = pcall(hl.define_submap, scope, bind)
            if not scoped_ok then ok, handle = false, scoped_err end
        end
        if not ok or handle == nil or handle == false then
            report("binding '" .. (plan.id or entry.key) .. "': registration failed: " .. tostring(handle)); return false,
                "failure"
        end
        occupied[#occupied + 1] = {
            entry = copy(entry), id = plan.id or entry.id or ("anonymous shortcut " .. entry.key),
        }
        result.registered = result.registered + 1
        if plan.id then result.handles[plan.id] = handle end
        return true
    end
    for _, plan in ipairs(plans) do try_entry(plan.preferred, plan) end
    if #result.problems > 0 then
        pcall(hl.notification.create, {
            text = ("Keybinds: %d problem(s). Run hyprctl rollinglog for details."):format(#result.problems),
            timeout = 8000, icon = "warning",
        })
    end
    return result
end

return M
