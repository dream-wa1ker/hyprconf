--!nonstrict
local scheme=require("./scheme.luau")
noctalia.state.set("open",false)
local keyboard=false
local previewOutput=nil
local function releaseKeyboard()
    if keyboard then noctalia.runAsync({'hyprctl','dispatch','hl.dsp.submap("reset")'});keyboard=false end
end
local function restore()
    -- A preview never mutates the real wallpaper or theme settings.
    scheme.finish()
    noctalia.layer.hide("preview")
    previewOutput=nil
    noctalia.state.set("preview_path",nil)
end
noctalia.state.watch("palette_choice",function(choice)
    if choice then scheme.choose(choice.source,choice.name) end
end)
noctalia.state.watch("preview",function(request)
    if not request then return end
    if request.action=="commit" then
        restore()
    elseif request.action=="show" and noctalia.state.get("open") then
        noctalia.state.set("preview_path",request.path)
        if noctalia.getConfig("preview_scheme")==true then scheme.preview(request.path) end
        local output=request.scope=="all" and "all" or (request.output or noctalia.focusedOutputName())
        -- configure() rebuilds layer surfaces, even when the output is unchanged.
        if output~=previewOutput then
            previewOutput=output
            noctalia.layer.configure("preview",{output=output})
            noctalia.layer.show("preview")
        end
    end
end)
noctalia.state.watch("open",function(value)
    if not value then releaseKeyboard();restore() end
end)
local function setOpen(value)
    if value==noctalia.state.get("open") then
        if value then noctalia.runAsync({'hyprctl','dispatch','hl.dsp.submap("wallpaper-carousel")'});keyboard=true;noctalia.layer.show("drawer") end
        return
    end
    noctalia.state.set("open",value)
    if value then
        noctalia.runAsync({'hyprctl','dispatch','hl.dsp.submap("wallpaper-carousel")'});keyboard=true
        local height=520
        for _,s in ipairs(noctalia.outputs()) do if s.name==noctalia.focusedOutputName() then height=math.min(520,s.height-80) end end
        noctalia.layer.configure("drawer",{height=height,margins={left=0,right=0,bottom=1-height}})
        noctalia.layer.show("drawer")
    end
end
noctalia.state.watch("request",function(value) if value then setOpen(value.open) end end)
function onIpc(event)
    if event=="toggle" then setOpen(not noctalia.state.get("open"))
    elseif event=="open" then setOpen(true)
    elseif event=="close" then setOpen(false) end
end

function onConfigChanged() end
function onExit() releaseKeyboard();noctalia.layer.hide("preview");scheme.exit() end
