--!nonstrict
-- Right anchored: increasing width moves only the left edge.
local cards = require("./cards.luau")
local reservation = require("./reservation.luau")
local widths = { closed = 1, compact = 500, expanded = 1000 }
local width = 1
local startWidth = 1
local targetWidth = 1
local elapsed = 0
local duration = 280
local startedAt = 0
local animating = false
local mode = noctalia.state.get("mode") or "compact"

local function availableWidth()
    local output = layer.outputName()
    for _, screen in ipairs(noctalia.outputs()) do
        if screen.name == output then return math.max(1, screen.width - 32) end
    end
    return 640
end

local function barOpacity()
    return noctalia.getSetting("bar.default.background_opacity") or 0.9
end

local cornerCache = {}
local function cornerPath(bottom)
    local dir = noctalia.pluginDataDir()
    local path = dir .. (bottom and "/corner-bottom.svg" or "/corner-top.svg")
    local color = noctalia.getColor("surface") or "#111318"
    local transform = bottom and ' transform="translate(0 24) scale(1 -1)"' or ""
    local signature = color .. tostring(barOpacity())
    if cornerCache[path] == signature then return path end
    cornerCache[path] = signature
    noctalia.writeFile(path, '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path' .. transform .. ' fill="' .. color .. '" fill-opacity="' .. tostring(barOpacity()) .. '" d="M0 0H24V24A24 24 0 0 0 0 0Z"/></svg>')
    return path
end

local function render()
    local expanded = mode == "expanded"
    local uiScale = noctalia.getSetting("accessibility.ui_scale") or 1
    layer.render(ui.row({ gap = 0, padding = 0, flexGrow = 1, clip = true }, {
      ui.column({ width = 24, padding = 0, gap = 0, align = "stretch" }, {
        ui.image({ path = cornerPath(false), width = 24, height = 24 }),
        ui.spacer({ flexGrow = 1 }),
        ui.image({ path = cornerPath(true), width = 24, height = 24 }),
      }),
      ui.column({
        key = "studyhub", fill = "surface/" .. tostring(barOpacity()), radius = 0,
        padding = 20, gap = 0, flexGrow = 1, clip = true, align = "start",
    }, {
      ui.column({key="content",width=math.max(1,width / uiScale-64),flexGrow=1,gap=18,padding=0,clip=true}, {
        ui.row({ align = "center", gap = 10 }, {
            ui.glyph({ name = "cards", size = 24, color = "primary" }),
            ui.label({ text = "Cards", fontSize = 20, fontWeight = "bold", flexGrow = 1 }),
            ui.button({ glyph = expanded and "chevron-right" or "chevron-left",
                variant = "ghost", tooltip = expanded and "Collapse" or "Expand left",
                onClick = "onExpand" }),
            ui.button({ glyph = "x", variant = "ghost", tooltip = "Close", onClick = "onCloseClicked" }),
        }),
        ui.separator({ color = "outline_variant" }),
        cards.render(expanded, math.max(1, width / uiScale)),

      }),
    }),
    }))
end

local function animate(nextMode)
    if nextMode == "closed" and not cards.save() then noctalia.state.set("mode", mode); return end
    mode = nextMode or "compact"
    startWidth = width
    targetWidth = math.min(widths[mode] or widths.compact, availableWidth())
    elapsed = 0
    startedAt = noctalia.nowMs()
    animating = true
    render()
    layer.setNeedsFrameTick(true)
end

function onFrameTick(deltaMs)
    if not animating then return end
    elapsed = math.max(0, math.min(duration, noctalia.nowMs() - startedAt))
    local progress = elapsed / duration
    local eased = 1 - (1 - progress) ^ 3
    width = math.floor(startWidth + (targetWidth - startWidth) * eased + 0.5)
    local surfaceWidth = math.min(widths.expanded, availableWidth())
    noctalia.layer.configure("sidebar", { width = surfaceWidth,
        margins = {top=0,bottom=0,right=width-surfaceWidth},
        exclusiveZone=reservation.zone(noctalia.getConfig("reserve_space")==true,mode,width,surfaceWidth,targetWidth) })
    render()
    if elapsed >= duration then
        animating = false
        layer.setNeedsFrameTick(false)
        if mode == "closed" then noctalia.layer.hide("sidebar") end
    end
end

function onExpand()
    noctalia.state.set("mode", mode == "expanded" and "compact" or "expanded")
end

function onCloseClicked()
    noctalia.state.set("mode", "closed")
end

cards.init(render, function() noctalia.state.set("mode", "expanded") end)
noctalia.setUpdateInterval(1000)
function update() if not animating and mode ~= "closed" then cards.tick() end end
function onExit() cards.save() end
function onConfigChanged()
    if not cards.reloadSettings() then return end
    local surfaceWidth=math.min(widths.expanded,availableWidth())
    noctalia.layer.configure("sidebar",{exclusiveZone=reservation.zone(noctalia.getConfig("reserve_space")==true,mode,width,surfaceWidth,targetWidth)})
    render()
end
function onIpc(event, payload)
    if event == "open" then cards.open(payload) end
end
noctalia.state.watch("mode", animate)
animate(mode)
