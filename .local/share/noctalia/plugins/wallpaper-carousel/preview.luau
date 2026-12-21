--!nonstrict
-- Keep decoded images mounted beneath the incoming one while it loads.
local history={}
local function render()
    local path=noctalia.state.get("preview_path")
    if not path then return end
    if history[#history]~=path then
        -- Keep the first image as a stable fallback, plus the last two selections.
        if #history>=3 then table.remove(history,2) end
        -- A previously mounted image keeps its native identity when revisited.
        for i=#history,2,-1 do if history[i]==path then table.remove(history,i) end end
        if history[1]~=path or #history>1 then table.insert(history,path) end
    end
    local scale=noctalia.getSetting("accessibility.ui_scale") or 1
    local fill=noctalia.getSetting("wallpaper.fill_mode")
    for _,output in ipairs(noctalia.outputs()) do
        if output.name==layer.outputName() then
            local height=output.height/scale
            local images={}
            for i,image in ipairs(history) do
                table.insert(images,ui.image({key=image..(i==1 and "-base" or "-overlay"),path=image,
                    width=output.width/scale,height=height,translateY=-(i-1)*height,
                    fit=fill=="fit" and "contain" or fill=="stretch" and "stretch" or "cover"}))
            end
            layer.render(ui.column({padding=0,gap=0,clip=true,flexGrow=1},images))
            return
        end
    end
end
noctalia.state.watch("preview_path",render)
function onConfigChanged() render() end
render()
