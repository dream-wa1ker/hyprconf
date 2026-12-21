--!nonstrict
-- The controller survives closing the surface; revision data can live here later.
noctalia.state.set("mode", "closed")
noctalia.state.set("notes_dir", noctalia.getConfig("notes_dir"))

local function command(action)
    local mode = noctalia.state.get("mode") or "closed"
    if action == "toggle" then
        action = mode == "closed" and "open" or "close"
    end
    if action == "open" or action == "expand" or action == "collapse" then
        local nextMode = action == "expand" and "expanded" or "compact"
        noctalia.state.set("mode", nextMode)
        if mode == "closed" then
            local surfaceWidth = 1000
            for _, screen in ipairs(noctalia.outputs()) do
                if screen.name == noctalia.focusedOutputName() then surfaceWidth=math.min(1000,screen.width-32) end
            end
            noctalia.layer.configure("sidebar", { width = surfaceWidth, exclusiveZone=0,
                margins = {top=0,bottom=0,right=1-surfaceWidth} })
            noctalia.layer.show("sidebar")
        end
    elseif action == "close" then
        noctalia.state.set("mode", "closed")
    end
end

noctalia.state.watch("command", function(request)
    if request then command(request.action) end
end)

function onIpc(event, payload)
    command(event)
end

function onConfigChanged() noctalia.state.set("notes_dir",noctalia.getConfig("notes_dir")) end
