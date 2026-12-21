--!nonstrict
local model=require("./model.luau")
local surfaceHeight=520
local outputWidth=1920
for _,s in ipairs(noctalia.outputs()) do if s.name==layer.outputName() then surfaceHeight=math.min(520,s.height-80);outputWidth=s.width end end
local visibleHeight,from,target=1,1,surfaceHeight
local startedAt=noctalia.nowMs()
local active=true
local cornerCache={}
local function corner(right)
    local data=noctalia.pluginDataDir()
    local color=noctalia.getColor("surface") or "#111318"
    local alpha=noctalia.getSetting("bar.default.background_opacity") or .9
    local path=data..(right and "/corner-right.svg" or "/corner-left.svg")
    local signature=color..tostring(alpha)
    if cornerCache[path]~=signature then
        local transform=right and ' transform="translate(24 0) scale(-1 1)"' or ""
        noctalia.writeFile(path,'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path'..transform..' fill="'..color..'" fill-opacity="'..alpha..'" d="M0 0V24H24A24 24 0 0 1 0 0Z"/></svg>')
        cornerCache[path]=signature
    end
    return path
end
local function render()
    local scale=noctalia.getSetting("accessibility.ui_scale") or 1
    local opacity=noctalia.getSetting("bar.default.background_opacity") or .9
    layer.render(ui.column({gap=0,padding=0,flexGrow=1,clip=true},{
        ui.row({gap=0,padding=0,height=24},{
            ui.image({path=corner(false),width=24,height=24}),ui.spacer({flexGrow=1}),ui.image({path=corner(true),width=24,height=24}),
        }),
        ui.column({gap=0,paddingH=28,paddingV=18,flexGrow=1,fill="surface/"..opacity,clip=true},{
            model.render(math.max(100,outputWidth/scale-56)),
        }),
    }))
end
local function animate(open)
    from=visibleHeight;target=open and surfaceHeight or 1;startedAt=noctalia.nowMs();active=true;layer.setNeedsFrameTick(true)
end
function onFrameTick()
    local sliding=model.frame()
    if not active then
        if not sliding then layer.setNeedsFrameTick(false) end
        return
    end
    local t=math.max(0,math.min(1,(noctalia.nowMs()-startedAt)/280))
    visibleHeight=math.floor(from+(target-from)*(1-(1-t)^3)+.5)
    noctalia.layer.configure("drawer",{height=surfaceHeight,margins={left=0,right=0,bottom=visibleHeight-surfaceHeight}})
    if t>=1 then active=false;if not sliding then layer.setNeedsFrameTick(false) end;if target==1 then noctalia.layer.hide("drawer") end end
end
function onIpc(event) model.onIpc(event) end
function onConfigChanged() render() end
noctalia.setUpdateInterval(1000)
function update() if not active then render() end end
noctalia.state.watch("open",animate)
model.init(render)
render()
animate(noctalia.state.get("open")~=false)
