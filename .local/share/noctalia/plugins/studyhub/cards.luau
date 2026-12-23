--!nonstrict
local M = {}
local dir = noctalia.getConfig("notes_dir")
local data = noctalia.pluginDataDir()
local pinPath = data .. "/pins.json"
local pins = noctalia.json.decode(noctalia.readFile(pinPath) or "{}") or {}
local files, query, selected, buffer, baseline = {}, "", nil, "", ""
local cache = {}
local editing, dirty, status, revision = false, false, "", 0
local redraw, expand
local function path(name) return dir .. "/" .. name end
local function errorMessage(message)
    if status ~= message then noctalia.notify("Cards", message) end
    status = message
end
-- Slice before cleaning Markdown: string patterns must never scan a whole note
-- just to display a three-line preview. Keep valid UTF-8 at the cut boundary.
local function prefix(text, limit)
    if #text <= limit then return text end
    while limit > 0 do
        local nextByte = text:byte(limit + 1)
        if not nextByte or nextByte < 128 or nextByte >= 192 then break end
        limit = limit - 1
    end
    return text:sub(1, limit)
end

local function cardData(name, text, info)
    local head = prefix(text, 512)
    return {
        name = name, text = text, mtime = info.mtime, size = info.size,
        title = head:match("^#%s+([^\n]+)") or name:sub(1, -4),
        preview = prefix(head:gsub("[#*`>]", ""):gsub("%s+", " "), 180),
        search = (name .. "\n" .. text):lower(),
    }
end

-- Metadata avoids reading unchanged files. The selected reader is also checked
-- directly, so same-size edits within one timestamp tick are still detected.
local function refresh(force)
    local entries, err = noctalia.listDir(dir)
    if not entries then errorMessage("Cannot read cards directory: " .. tostring(err)); return false end
    local nextFiles, nextCache, changed = {}, {}, false
    for _, name in ipairs(entries) do
        if name:sub(1,1) ~= "." and name:lower():sub(-3) == ".md" then
            local info = noctalia.fileInfo(path(name))
            if info and not info.isDir then
                local previous = cache[name]
                local card = previous
                if force or not previous or info.mtime == nil
                    or info.mtime ~= previous.mtime or info.size ~= previous.size
                    or (name == selected and not editing) then
                    local text = noctalia.readFile(path(name))
                    if text then
                        if previous and text == previous.text then
                            previous.mtime, previous.size = info.mtime, info.size
                        else
                            card = cardData(name, text, info)
                            changed = true
                        end
                    end
                end
                if card then
                    nextCache[name] = card
                    table.insert(nextFiles, card)
                end
            end
        end
    end
    table.sort(nextFiles, function(a,b)
        if (pins[a.name] == true) ~= (pins[b.name] == true) then return pins[a.name] == true end
        if (a.mtime or 0) ~= (b.mtime or 0) then return (a.mtime or 0) > (b.mtime or 0) end
        return a.name < b.name
    end)
    if #nextFiles ~= #files then changed = true end
    for index, card in ipairs(nextFiles) do
        if not files[index] or files[index].name ~= card.name then changed = true; break end
    end
    files, cache = nextFiles, nextCache
    return changed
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
    refresh(true)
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
        dir=directory;selected=nil;editing=false;dirty=false;status="";cache={};files={}
        refresh()
    end
    return true
end
function M.tick()
    if dirty then
        local previousStatus = status
        local saved = M.save()
        if saved or status ~= previousStatus then redraw() end
    elseif not editing then
        local changed = refresh()
        local card = selected and cache[selected]
        if card and card.text ~= baseline then
            buffer, baseline = card.text, card.text
            revision = revision + 1
            changed = true
        end
        if changed then redraw() end
    end
end

function M.render(expanded, totalWidth)
    -- Reveal the index progressively as the surface widens, preserving the reader.
    local indexWidth = expanded and math.max(0, math.min(240, totalWidth - 450)) or 0
    local split = expanded and indexWidth > 0
    -- Compact reading does not need to construct an invisible card index.
    local list
    if not selected or split then
        local rows = {}
        local needle = query:lower()
        for _, card in ipairs(files) do
            local name = card.name
            if needle == "" or card.search:find(needle,1,true) then
                local title = card.title
                table.insert(rows, ui.column({ key=name, padding=12, gap=8, radius=12,
                    fill=selected == name and "secondary_container/0.6" or "surface_container/0.6",
                    onClick=function() open(name) end }, {
                    ui.row({gap=6,align="center"},{
                        ui.label({text=title,fontWeight="bold",flexGrow=1,maxLines=1}),
                        ui.button({glyph=pins[name] and "pinned-filled" or "pin",variant="ghost",tooltip="Pin card",onClick=function() togglePin(name) end}),
                    }),
                    ui.label({text=card.preview, maxLines=3,color="on_surface_variant",fontSize=12}),
                    ui.label({text=name,fontSize=10,color="on_surface_variant",maxLines=1}),
                }))
            end
        end
        if #rows == 0 then table.insert(rows,ui.label({text="No cards found",color="on_surface_variant"})) end
        list = ui.column({key="card-list",gap=12,padding=0,width=split and 240 or nil,flexGrow=split and 0 or 1},{
            ui.row({gap=6},{
                ui.input({key="card-search",value=query,placeholder="Search cards…",flexGrow=1,onChange=function(value) query=value; redraw() end}),
                ui.button({glyph="plus",tooltip="New card",onClick=create}),
                ui.button({glyph="refresh",variant="ghost",tooltip="Refresh",onClick=function() refresh(true); redraw() end}),
            }),
            ui.scroll({key="card-scroll",flexGrow=1,gap=10,padding=0},rows),
            ui.label({text=tostring(#files) .. " Markdown cards",fontSize=11,color="on_surface_variant"}),
        })
    end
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
