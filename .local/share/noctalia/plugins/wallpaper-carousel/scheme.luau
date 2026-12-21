--!nonstrict
-- Serialize palette changes and reject results from superseded preview selections.
local M={}
local generation,busy,pending,baseline,restoring=0,false,nil,nil,false
local paletteName="__wallpaper_carousel_preview"
local pump
local function compatiblePalette(colors)
    local mapping={mPrimary="primary",mOnPrimary="on_primary",mSecondary="secondary",mOnSecondary="on_secondary",
        mTertiary="tertiary",mOnTertiary="on_tertiary",mError="error",mOnError="on_error",mSurface="surface",
        mOnSurface="on_surface",mSurfaceVariant="surface_container",mOnSurfaceVariant="on_surface_variant",
        mOutline="outline_variant",mShadow="shadow",mHover="hover",mOnHover="on_hover"}
    local result={}
    for _,mode in ipairs({"dark","light"}) do
        local input=colors[mode];if not input then return nil end
        local variant={}
        for key,role in pairs(mapping) do
            local color=input[role]
            if type(color)~="string" or not color:match("^#%x%x%x%x%x%x$") then return nil end
            variant[key]=color
        end
        local terminal={normal={},bright={}}
        for key,role in pairs({foreground="foreground",background="background",selectionFg="selection_fg",selectionBg="selection_bg",cursor="cursor",cursorText="cursor_text"}) do terminal[key]=input["terminal_"..role] end
        for _,intensity in ipairs({"normal","bright"}) do
            for _,name in ipairs({"black","red","green","yellow","blue","magenta","cyan","white"}) do terminal[intensity][name]=input["terminal_"..intensity.."_"..name] end
        end
        variant.terminal=terminal;result[mode]=variant
    end
    return result
end
local function report(text) noctalia.state.set("scheme_status",text or "") end
local function argv(source,name) return {"noctalia","msg","color-scheme-set",source,name} end
local function capture()
    if baseline then return end
    local source=noctalia.getSetting("theme.source") or "wallpaper"
    local key=({wallpaper="wallpaper_scheme",builtin="builtin",community="community_palette",custom="custom_palette"})[source]
    baseline={source=source,name=noctalia.getSetting("theme."..key),custom=noctalia.getSetting("theme.custom_palette")}
    noctalia.state.set("scheme_baseline",baseline)
end
local function done()
    busy=false
    pump()
end
pump=function()
    if busy then return end
    if restoring then
        restoring=false
        if not baseline then return end
        local original=baseline
        baseline=nil
        busy=true
        noctalia.runAsync(argv(original.source,original.name),function(result)
            local function finish()
                noctalia.state.set("scheme_baseline",nil)
                if result.exitCode~=0 then report("Could not restore the previous palette.") else report("") end
                done()
            end
            if original.custom then
                noctalia.runAsync({"noctalia","msg","config-set","theme.custom_palette",noctalia.json.encode(original.custom)},finish)
            else finish() end
        end)
        return
    end
    if not pending then return end
    local path=pending;pending=nil
    capture()
    local token=generation
    local scheme=noctalia.getSetting("theme.wallpaper_scheme") or "m3-content"
    busy=true;report("Previewing wallpaper colors…")
    local accepted=noctalia.runAsync({"noctalia","theme",path,"--both","--scheme",scheme},function(result)
        if token~=generation then done();return end
        if result.exitCode~=0 then report("Could not generate preview colors.");done();return end
        local colors=noctalia.json.decode(result.stdout)
        if not colors or not colors.dark or not colors.light then report("Invalid preview palette.");done();return end
        colors=compatiblePalette(colors)
        if not colors then report("Generated palette is missing required colors.");done();return end
        local home=noctalia.getenv("HOME") or "/home/rev"
        local config=noctalia.getenv("XDG_CONFIG_HOME") or (home.."/.config")
        local directory=config.."/noctalia/palettes"
        local ok=noctalia.mkdirAll(directory)
        local filename=directory.."/"..paletteName..".json"
        if ok then ok=noctalia.writeFile(filename..".tmp",noctalia.json.encode(colors)) end
        if ok then ok=noctalia.renameFile(filename..".tmp",filename) end
        if not ok then report("Could not save preview colors.");done();return end
        noctalia.runAsync(argv("custom",paletteName),function(applied)
            if token==generation then report(applied.exitCode==0 and "Wallpaper colors previewed" or "Could not apply preview colors.") end
            done()
        end)
    end,15000)
    if not accepted then report("Could not start palette generation.");done() end
end
function M.preview(path)
    generation=generation+1
    pending=path
    pump()
end
function M.finish()
    generation=generation+1
    pending=nil
    restoring=true
    pump()
end
function M.choose(source,name)
    -- An explicit choice becomes the restore target, not a disposable preview.
    if baseline then
        baseline.source=source;baseline.name=name
        if source=="custom" then baseline.custom=name end
        noctalia.state.set("scheme_baseline",baseline)
        M.finish()
    else
        noctalia.runAsync(argv(source,name),function(result)
            report(result.exitCode==0 and "" or "Could not apply palette.")
        end)
    end
end
function M.exit()
    generation=generation+1;pending=nil
    if baseline then
        noctalia.runAsync(argv(baseline.source,baseline.name))
        if baseline.custom then noctalia.runAsync({"noctalia","msg","config-set","theme.custom_palette",noctalia.json.encode(baseline.custom)}) end
    end
end
return M
