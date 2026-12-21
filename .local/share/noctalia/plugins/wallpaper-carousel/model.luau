--!nonstrict
local M={}
local data=noctalia.pluginDataDir()
local favorites=noctalia.json.decode(noctalia.readFile(data.."/favorites.json") or "{}") or {}
local all,filtered={},{}
local query,onlyFavorites,selected,collection="",false,1,"All"
local loading,message=false,""
local redraw
local scope="focused"
local slideStarted,slideDirection,slideActive=0,0,false
local previewSerial=0
local previewPending=false
local paletteOptions={}
local paletteOpen,paletteQuery=false,""
local function requestPreview(action,item)
    previewSerial=previewSerial+1
    noctalia.state.set("preview",{action=action,path=item and item.path,scope=scope,output=layer.outputName(),serial=previewSerial})
end
local function appliedPath()
    local output=layer.outputName() or noctalia.focusedOutputName()
    return output and noctalia.wallpaperPath(output) or nil
end
local function current() return filtered[selected] end
local function filter()
    local old=current();local path=old and old.path
    filtered={}
    for _,item in ipairs(all) do
        if (not onlyFavorites or favorites[item.path]) and (collection=="All" or item.collection==collection) and (item.name.." "..item.filename):lower():find(query:lower(),1,true) then table.insert(filtered,item) end
    end
    selected=math.min(math.max(1,selected),math.max(1,#filtered))
    for i,item in ipairs(filtered) do if item.path==path then selected=i end end
end
function M.scan()
    if loading then return end
    loading=true;message="Building your filmstrip…"
    local directory=noctalia.getConfig("wallpaper_dir")
    if not directory or directory=="" then directory=noctalia.wallpaperDirectory() end
    if not directory then loading=false;message="Choose a wallpaper folder in plugin settings.";return end
    local accepted=noctalia.runAsync({"python3",noctalia.pluginDir().."/scan.py",noctalia.expandPath(directory),data.."/thumbnails"},function(result)
        loading=false
        local parsed=noctalia.json.decode(result.stdout)
        if result.exitCode~=0 or not parsed then message="Could not read wallpaper folder.";redraw();return end
        all=parsed.items or {};filter()
        local applied=appliedPath()
        for i,item in ipairs(filtered) do if item.path==applied then selected=i end end
        message=#(parsed.errors or {})>0 and (tostring(#parsed.errors).." unreadable images skipped") or ""
        redraw()
    end,60000)
    if not accepted then loading=false;message="Could not start thumbnail scan." end
end
function M.navigate(step)
    if #filtered==0 then return end
    if step>#filtered/2 then step=step-#filtered elseif step< -#filtered/2 then step=step+#filtered end
    local oldT=math.max(0,math.min(1,(noctalia.nowMs()-slideStarted)/220))
    local oldOffset=slideActive and slideDirection*(1-oldT)^3 or 0
    selected=((selected-1+step)%#filtered)+1
    slideStarted=noctalia.nowMs();slideDirection=oldOffset+step;slideActive=true
    layer.setNeedsFrameTick(true)
    previewPending=noctalia.getConfig("preview_on_choose")==true
    redraw()
end
function M.frame()
    if not slideActive then return false end
    if noctalia.nowMs()-slideStarted>=220 then
        slideActive=false
        if previewPending then previewPending=false;requestPreview("show",current()) end
    end
    redraw()
    return slideActive
end
function M.apply()
    local item=current();if not item then return end
    requestPreview("commit",item)
    if scope=="all" then noctalia.setWallpaper(item.path) else noctalia.setWallpaper(layer.outputName() or noctalia.focusedOutputName(),item.path) end
    message="Applied · "..item.name
    redraw()
end
function M.toggleFavorite()
    local item=current();if not item then return end
    if favorites[item.path] then favorites[item.path]=nil else favorites[item.path]=true end
    local ok=noctalia.writeFile(data.."/favorites.json",noctalia.json.encode(favorites))
    if not ok then message="Could not save favorites." end
    filter();redraw()
end
local function loadPalettes()
    paletteOptions={}
    local function add(source,name,label)
        table.insert(paletteOptions,{source=source,name=name,label=label or (source.." · "..name)})
    end
    for _,entry in ipairs({{"m3-content","Content"},{"m3-tonal-spot","Tonal spot"},{"m3-fruit-salad","Fruit salad"},{"m3-rainbow","Rainbow"},{"m3-monochrome","Monochrome"},{"vibrant","Vibrant"},{"faithful","Faithful"},{"soft","Soft"},{"muted","Muted"}}) do add("wallpaper",entry[1],"Wallpaper · "..entry[2]) end
    local builtin=noctalia.getSetting("theme.builtin") or "Noctalia"
    add("builtin","Noctalia");if builtin~="Noctalia" then add("builtin",builtin) end
    if builtin~="Nord" then add("builtin","Nord") end
    local home=noctalia.getenv("HOME") or "/home/rev"
    local state=noctalia.getenv("XDG_STATE_HOME") or (home.."/.local/state")
    for _,file in ipairs(noctalia.listDir(state.."/noctalia/community-palettes") or {}) do
        if file:sub(-5)==".json" then
            local name=file:sub(1,-6):gsub("%%(%x%x)",function(hex) return string.char(tonumber(hex,16)) end)
            add("community",name)
        end
    end
    local config=noctalia.getenv("XDG_CONFIG_HOME") or (home.."/.config")
    for _,file in ipairs(noctalia.listDir(config.."/noctalia/palettes") or {}) do if file:sub(-5)==".json" and file~="__wallpaper_carousel_preview.json" then add("custom",file:sub(1,-6)) end end
end
function M.init(render) redraw=render;loadPalettes();M.scan() end
function M.togglePalettes()
    paletteOpen=not paletteOpen
    if paletteOpen then paletteQuery="" end
    redraw()
end
function M.onIpc(event)
    if event=="next" then M.navigate(1) elseif event=="previous" then M.navigate(-1) elseif event=="apply" then M.apply() elseif event=="favorite" then M.toggleFavorite() elseif event=="refresh" then M.scan() elseif event=="palettes" then M.togglePalettes() end
end
function M.render(available)
    local t=math.max(0,math.min(1,(noctalia.nowMs()-slideStarted)/220))
    local shift=slideActive and slideDirection*48*(1-t)^3 or 0
    local item=current()
    local mainWidth=math.max(140,math.min(420,available*.30))
    local viewport=available-100
    local heroHeight=mainWidth*9/16
    local sideWidth=math.max(90,math.min(mainWidth*.74,(available-mainWidth-100)/3.1))
    local slides={}
    if item then
        local radius=math.min(3,math.floor((#filtered-1)/2))
        for offset=-radius,radius do
            local index=((selected-1+offset)%#filtered)+1
            local image=filtered[index]
            local position=offset+(slideActive and slideDirection*(1-t)^3 or 0)
            local distance=math.abs(position)
            local tileWidth
            if distance<=1 then tileWidth=mainWidth+(sideWidth-mainWidth)*distance
            else tileWidth=sideWidth*(1-.36*math.min(1,distance-1)) end
            local height=tileWidth*9/16
            local first=(mainWidth+sideWidth)/2+18
            local nextStep=sideWidth*.82+18
            local center=viewport/2+(position<0 and -1 or 1)*(distance<=1 and first*distance or first+(distance-1)*nextStep)
            local opacity=distance<=1 and (1-.08*distance) or .92*math.max(0,1-(distance-1)/2)^1.6
            table.insert(slides,ui.column({key=image.path,width=1,minWidth=1,flexGrow=0,height=heroHeight+34,gap=0,padding=0},{
                ui.column({width=tileWidth,gap=8,padding=0,align="center",opacity=opacity,translateX=center-tileWidth/2,translateY=(heroHeight-height)/2,onClick=function() M.navigate(index-selected) end},{
                    ui.image({key="image",path=image.thumbnail,width=tileWidth,height=height,fit="cover",radius=16,border=offset==0 and "primary" or nil,borderWidth=offset==0 and 2 or 0,onClick=function() M.navigate(index-selected) end}),
                    ui.label({text=image.name,fontSize=offset==0 and 15 or 11,fontWeight=offset==0 and "bold" or "normal",color="on_surface",textAlign="center",maxLines=1,maxWidth=tileWidth}),
                }),
            }))
        end
    end
    if #slides==0 then table.insert(slides,ui.label({text=loading and "Loading your wallpapers…" or "No wallpapers match this view.",fontSize=20,color="on_surface_variant"})) end
    local palette={}
    for _,color in ipairs(item and item.palette or {}) do table.insert(palette,ui.box({fill=color,width=17,height=17,radius=8,tooltip=color,onClick=function() noctalia.copyToClipboard(color);message="Copied "..color;redraw() end})) end
    if noctalia.getConfig("minimal")==true then
        -- Keep this tree free of controls and metadata, rather than merely hiding them.
        return ui.column({key="minimal-carousel",gap=14,padding=0,flexGrow=1},{
            ui.spacer({flexGrow=1}),
            ui.row({key="minimal-images",padding=0,gap=0,justify="center",align="center"},{
                ui.row({key="filmstrip",width=viewport,height=heroHeight+38,gap=0,padding=0,align="start",clip=true},slides),
            }),
            ui.row({key="minimal-palette",gap=6,padding=0,justify="center"},palette),
            ui.spacer({flexGrow=1}),
        })
    end
    local collections={"All"}
    local seen={}
    for _,image in ipairs(all) do if not seen[image.collection] then seen[image.collection]=true;table.insert(collections,image.collection) end end
    local collectionButtons={}
    if #collections>2 then
        for i,name in ipairs(collections) do if i>6 then break end;table.insert(collectionButtons,ui.button({text=name=="." and "Root" or name,variant=collection==name and "primary" or "ghost",controlSize="sm",onClick=function() collection=name;filter();redraw() end})) end
    end
    local applied=item and item.path==appliedPath()
    local labels={}
    local baseline=noctalia.state.get("scheme_baseline")
    local source=baseline and baseline.source or noctalia.getSetting("theme.source")
    local name=source=="wallpaper" and noctalia.getSetting("theme.wallpaper_scheme") or source=="builtin" and noctalia.getSetting("theme.builtin") or source=="community" and noctalia.getSetting("theme.community_palette") or noctalia.getSetting("theme.custom_palette")
    if baseline then name=baseline.name end
    local paletteIndex=0
    for i,option in ipairs(paletteOptions) do labels[i]=option.label;if option.source==source and option.name==name then paletteIndex=i-1 end end
    local paletteRows={}
    for i,option in ipairs(paletteOptions) do
        if option.label:lower():find(paletteQuery:lower(),1,true) then
            table.insert(paletteRows,ui.button({key=option.source..":"..option.name,text=option.label,
                glyph=i-1==paletteIndex and "check" or "palette",variant=i-1==paletteIndex and "secondary" or "ghost",
                contentAlign="start",controlSize="sm",onClick=function()
                    previewSerial=previewSerial+1
                    noctalia.state.set("palette_choice",{source=option.source,name=option.name,serial=previewSerial})
                    paletteOpen=false;redraw()
                end}))
        end
    end
    if #paletteRows==0 then table.insert(paletteRows,ui.label({text="No matching palettes",color="on_surface_variant"})) end
    return ui.column({gap=14,padding=0,flexGrow=1},{
        ui.row({gap=14,align="center",padding=0},{

            ui.input({key="search",value=query,placeholder="Search the collection…",width=220,onSubmit=M.apply,onChange=function(value) query=value;filter();redraw() end}),
            ui.button({glyph=onlyFavorites and "heart-filled" or "heart",text="Favorites",variant=onlyFavorites and "primary" or "ghost",onClick=function() onlyFavorites=not onlyFavorites;filter();redraw() end}),
            ui.spacer({flexGrow=1}),
            ui.button({key="palette",text=labels[paletteIndex+1] or "Choose palette",glyph=paletteOpen and "chevron-up" or "chevron-down",width=300,contentAlign="start",variant=paletteOpen and "secondary" or "outline",onClick=M.togglePalettes}),
            ui.button({glyph=noctalia.isDarkMode() and "moon" or "sun",text=noctalia.isDarkMode() and "Dark" or "Light",variant="ghost",onClick=function() noctalia.runAsync({"noctalia","msg","theme-mode-toggle"}) end}),
            ui.button({glyph="settings",variant="ghost",tooltip="Carousel settings · Preview on choose",onClick=function() noctalia.state.set("open",false);noctalia.openSettings() end}),
            ui.button({glyph="refresh",variant="ghost",tooltip="Refresh library",enabled=not loading,onClick=M.scan}),
            ui.button({glyph="folder",variant="ghost",tooltip="Open wallpaper folder",onClick=function() noctalia.openPath(noctalia.getConfig("wallpaper_dir")) end}),
            ui.button({glyph="x",variant="ghost",tooltip="Close",onClick=function() noctalia.state.set("open",false) end}),
        }),
        ui.row({gap=6,padding=0,visible=#collectionButtons>0},collectionButtons),
        ui.row({key="carousel-stage",width=available,gap=0,padding=0,flexGrow=1,clip=true},{
            ui.row({key="carousel-images",width=available,visible=true,gap=18,align="center",justify="center",padding=0,clip=true},{
                ui.button({glyph="chevron-left",variant="ghost",tooltip="Previous",enabled=#filtered>1,onClick=function() M.navigate(-1) end}),
                ui.row({key="filmstrip",width=viewport,height=heroHeight+38,gap=0,padding=0,align="start",clip=true},slides),
                ui.button({glyph="chevron-right",variant="ghost",tooltip="Next",enabled=#filtered>1,onClick=function() M.navigate(1) end}),
            }),
            -- A paint overlay: occupies one pixel in layout, so opening never moves images.
            ui.column({key="palette-dropdown",visible=paletteOpen,width=1,minWidth=1,flexGrow=0,padding=0,gap=0,align="start"},{
                ui.column({width=300,height=heroHeight+38,translateX=-546,padding=10,gap=8,radius=14,fill="surface_container",border="outline_variant",borderWidth=1,clip=true},{
                    ui.input({key="palette-search",value=paletteQuery,placeholder="Search palettes…",onChange=function(value) paletteQuery=value;redraw() end}),
                    ui.scroll({key="palette-options",padding=0,gap=3,flexGrow=1},paletteRows),
                }),
            }),
        }),
        ui.row({gap=12,align="center",padding=0},{
            ui.column({gap=4,padding=0},{
                ui.label({text=item and (tostring(item.width).." × "..tostring(item.height).."  ·  "..string.format("%.1f MB",item.bytes/1048576).."  ·  "..selected.." / "..#filtered) or tostring(#all).." wallpapers",fontSize=11,color="on_surface_variant"}),
                ui.label({text=(noctalia.state.get("scheme_status") or "")~="" and noctalia.state.get("scheme_status") or message,visible=message~="" or (noctalia.state.get("scheme_status") or "")~="",fontSize=11,color="on_surface_variant",maxLines=1}),
            }),
            ui.spacer({flexGrow=1}),
            ui.row({gap=5,padding=0},palette),
            ui.button({glyph=item and favorites[item.path] and "heart-filled" or "heart",variant="ghost",enabled=item~=nil,tooltip="Favorite selected wallpaper",onClick=M.toggleFavorite}),
            ui.button({text=scope=="all" and "All displays" or "This display",glyph="device-desktop",variant="ghost",onClick=function() scope=scope=="all" and "focused" or "all";redraw() end}),
            ui.button({glyph="shuffle",variant="ghost",enabled=#filtered>1,tooltip="Surprise me",onClick=function() M.navigate(math.random(1,math.max(1,#filtered-1))) end}),
            ui.button({text=applied and "Applied" or "Apply wallpaper",glyph=applied and "check" or "photo",variant="primary",enabled=item~=nil,onClick=M.apply}),
        }),
    })
end
return M
