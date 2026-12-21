--!nonstrict
local M = {}
local dir = noctalia.getConfig("notes_dir")
local data = noctalia.pluginDataDir()
local pinPath = data .. "/pins.json"
local pins = noctalia.json.decode(noctalia.readFile(pinPath) or "{}") or {}
local files, query, selected, buffer, baseline = {}, "", nil, "", ""
local editing, dirty, status, revision = false, false, "", 0
local redraw, expand
local function path(name) return dir .. "/" .. name end
local function errorMessage(message)
    status = message
    noctalia.notify("Cards", message)
end
local function refresh()
    local entries, err = noctalia.listDir(dir)
    if not entries then errorMessage("Cannot read cards directory: " .. tostring(err)); return end
    files = {}
    for _, name in ipairs(entries) do
        if name:sub(1,1) ~= "." and name:lower():sub(-3) == ".md" then
            local info = noctalia.fileInfo(path(name))
            if info and not info.isDir then
                local text = noctalia.readFile(path(name))
                if text then table.insert(files, {name=name, text=text, mtime=info.mtime or 0}) end
            end
        end
    end
    table.sort(files, function(a,b)
        if (pins[a.name] == true) ~= (pins[b.name] == true) then return pins[a.name] == true end
        if a.mtime ~= b.mtime then return a.mtime > b.mtime end
        return a.name < b.name
    end)
end
function M.save()
    if not dirty or not selected then return true end
    local disk = noctalia.readFile(path(selected))
    if disk ~= baseline then
        local recovery = data .. "/draft-" .. selected
        noctalia.writeFile(recovery, buffer)
        errorMessage("File changed outside Cards. Draft preserved at " .. recovery)
        return false
    end
    local tmp = path("." .. selected .. ".cards-save")
    local ok, err = noctalia.writeFile(tmp, buffer)
    if ok then ok, err = noctalia.renameFile(tmp, path(selected)) end
    if not ok then errorMessage("Save failed: " .. tostring(err)); return false end
    baseline, dirty, status = buffer, false, "Saved"
    refresh()
    return true
end
local function open(name)
    if not M.save() then return end
    local text, err = noctalia.readFile(path(name))
    if not text then errorMessage("Cannot open card: " .. tostring(err)); return end
    selected, buffer, baseline = name, text, text
    editing, dirty, status = false, false, ""
    revision = revision + 1
    redraw()
end
local function create()
    if not M.save() then return end
    local name, n = "Untitled.md", 1
    while noctalia.fileExists(path(name)) do n=n+1; name="Untitled " .. n .. ".md" end
    local ok, err = noctalia.writeFile(path(name), "# New card\n\n")
    if not ok then errorMessage("Cannot create card: " .. tostring(err)); return end
    refresh(); open(name); editing = true; expand(); redraw()
end
local function rename(value)
    if not selected or not M.save() then return end
    value = noctalia.string.trim(value or "")
    if value == "" or value:find("[/\\%c]") or value:sub(1,1) == "." then
        errorMessage("Use a title without slashes or leading dots."); return
    end
    local name = value:lower():sub(-3) == ".md" and value or value .. ".md"
    if name == selected then return end
    if noctalia.fileExists(path(name)) then errorMessage("A card with that title already exists."); return end
    local ok, err = noctalia.renameFile(path(selected), path(name))
    if not ok then errorMessage("Rename failed: " .. tostring(err)); return end
    if pins[selected] then pins[selected]=nil; pins[name]=true; noctalia.writeFile(pinPath,noctalia.json.encode(pins)) end
    selected, revision = name, revision+1
    refresh(); redraw()
end
local function trash()
    if not selected or not M.save() then return end
    local trashDir = dir .. "/.trash"
    local ok, err = noctalia.mkdirAll(trashDir)
    local target, n = trashDir .. "/" .. selected, 1
    while noctalia.fileExists(target) do n=n+1; target=trashDir .. "/" .. n .. "-" .. selected end
    if ok then ok, err = noctalia.renameFile(path(selected), target) end
    if not ok then errorMessage("Could not move card to trash: " .. tostring(err)); return end
    selected, editing, dirty, status = nil, false, false, "Moved to .trash — recover from the notes folder"
    refresh(); redraw()
end
local function togglePin(name)
    if pins[name] then pins[name] = nil else pins[name] = true end
    local ok = noctalia.writeFile(pinPath, noctalia.json.encode(pins))
    if not ok then errorMessage("Could not save pins.") end
    refresh(); redraw()
end
function M.open(name)
    for _, card in ipairs(files) do
        if card.name == name then open(name); return true end
    end
    return false
end
function M.init(render, onExpand)
    redraw, expand = render, onExpand
    refresh()
end
function M.reloadSettings()
    local directory=noctalia.getConfig("notes_dir")
    if directory~=dir then
        if not M.save() then return false end
        dir=directory;selected=nil;editing=false;dirty=false;status=""
        refresh()
    end
    return true
end
function M.tick()
    if dirty then
        if M.save() then redraw() end
    elseif not editing then
        refresh()
        if selected then
            local text = noctalia.readFile(path(selected))
            if text and text ~= baseline then buffer, baseline = text, text; revision=revision+1 end
        end
        redraw()
    end
end
function M.render(expanded, totalWidth)
    -- Reveal the index progressively as the surface widens, preserving the reader.
    local indexWidth = expanded and math.max(0, math.min(240, totalWidth - 450)) or 0
    local split = expanded and indexWidth > 0
    local rows = {}
    local needle = query:lower()
    for _, card in ipairs(files) do
        local name = card.name
        if needle == "" or (name .. "\n" .. card.text):lower():find(needle,1,true) then
            local title = card.text:match("^#%s+([^\n]+)") or name:sub(1,-4)
            table.insert(rows, ui.column({ key=name, padding=12, gap=8, radius=12,
                fill=selected == name and "secondary_container/0.6" or "surface_container/0.6",
                onClick=function() open(name) end }, {
                ui.row({gap=6,align="center"},{
                    ui.label({text=title,fontWeight="bold",flexGrow=1,maxLines=1}),
                    ui.button({glyph=pins[name] and "pinned-filled" or "pin",variant="ghost",tooltip="Pin card",onClick=function() togglePin(name) end}),
                }),
                ui.label({text=card.text:gsub("[#*`>]", ""):gsub("%s+"," "):sub(1,180), maxLines=3,color="on_surface_variant",fontSize=12}),
                ui.label({text=name,fontSize=10,color="on_surface_variant",maxLines=1}),
            }))
        end
    end
    if #rows == 0 then table.insert(rows,ui.label({text="No cards found",color="on_surface_variant"})) end
    local list = ui.column({key="card-list",gap=12,padding=0,width=split and 240 or nil,flexGrow=split and 0 or 1},{
        ui.row({gap=6},{
            ui.input({key="card-search",value=query,placeholder="Search cards…",flexGrow=1,onChange=function(value) query=value; redraw() end}),
            ui.button({glyph="plus",tooltip="New card",onClick=create}),
            ui.button({glyph="refresh",variant="ghost",tooltip="Refresh",onClick=function() refresh(); redraw() end}),
        }),
        ui.scroll({key="card-scroll",flexGrow=1,gap=10,padding=0},rows),
        ui.label({text=tostring(#files) .. " Markdown cards",fontSize=11,color="on_surface_variant"}),
    })
    if not selected and not split then return list end
    local detail
    if selected then
        local content
        if editing then
            content=ui.input({key="editor-" .. selected .. revision,value=buffer,multiline=true,flexGrow=1,
                placeholder="Write Markdown…",onChange=function(value) buffer=value;dirty=true;status="Unsaved" end,
                onSubmit=function() M.save();redraw() end})
        else
            content=ui.scroll({key="preview",flexGrow=1,padding=0},{ui.markdown({key="markdown",text=buffer,width=math.max(100,totalWidth-72-(split and indexWidth+18 or 0))})})
        end
        detail=ui.column({key="detail",flexGrow=1,gap=12,padding=0},{
            ui.input({key="title-" .. selected,value=selected:sub(1,-4),onSubmit=rename,placeholder="Card filename · Enter to rename"}),
            ui.row({gap=6},{
                ui.button({glyph="arrow-left",variant="ghost",tooltip="All cards",onClick=function()
                    if M.save() then selected=nil; editing=false; redraw() end
                end}),
                ui.button({text=editing and "Preview" or "Edit",glyph=editing and "eye" or "pencil",onClick=function()
                    if M.save() then editing=not editing;revision=revision+1;if editing then expand() end;redraw() end
                end}),
                ui.button({text="Save",onClick=function() M.save();redraw() end}),
                ui.spacer({flexGrow=1}),
                ui.button({glyph="trash",variant="ghost",tooltip="Move to .trash",onClick=trash}),
            }),content,
            ui.label({text=status,fontSize=11,color="on_surface_variant",maxLines=2}),
        })
    else
        detail=ui.column({flexGrow=1,align="center",justify="center",gap=12},{
            ui.glyph({name="cards",size=40,color="primary"}),
            ui.label({text="Choose a card",fontSize=20,fontWeight="bold"}),
            ui.button({text="Create a card",glyph="plus",onClick=create}),
        })
    end
    if not split then return detail end
    return ui.row({key="expanded-workspace",flexGrow=1,gap=18,padding=0,clip=true},{
        detail,
        ui.column({key="index-reveal",width=indexWidth,padding=0,gap=10,clip=true,
            opacity=math.min(1,indexWidth/160)}, {
            ui.label({text="YOUR CARDS",fontSize=11,color="on_surface_variant",fontWeight="bold"}),
            list,
        }),
    })
end
return M
