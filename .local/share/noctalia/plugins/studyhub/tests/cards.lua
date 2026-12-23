-- Runs entirely against an in-memory filesystem; never touches user notes.
local fs={['/notes/example.md']='# Example\n\nHello **world**'}
local notices={}
local reads,redraws={},0
noctalia={
 getConfig=function() return '/notes' end, pluginDataDir=function() return '/data' end,
 readFile=function(p) reads[p]=(reads[p] or 0)+1;return fs[p] end,
 writeFile=function(p,s) fs[p]=s;return true end,
 renameFile=function(a,b) if not fs[a] then return false,'missing' end;fs[b]=fs[a];fs[a]=nil;return true end,
 fileExists=function(p) return fs[p]~=nil end,
 mkdirAll=function() return true end,
 listDir=function() local a={};for p in pairs(fs) do local n=p:match('^/notes/([^/]+)$');if n then a[#a+1]=n end end;return a end,
 fileInfo=function(p) return {mtime=1,size=fs[p] and #fs[p],isDir=false} end,
 notify=function(_,s) notices[#notices+1]=s end,
 json={decode=function() return {} end,encode=function() return '{}' end},
 string={trim=function(s) return s:match('^%s*(.-)%s*$') end},
}
ui=setmetatable({},{__index=function(_,kind) return function(props,children) return {kind=kind,props=props or {},children=children or {}} end end})
local m=assert(loadfile('/home/rev/.local/share/noctalia/plugins/studyhub/cards.luau'))()
local tree,expanded
local function render() redraws=redraws+1;tree=m.render(expanded,1000) end
local function find(predicate,node)
 node=node or tree
 if predicate(node) then return node end
 for _,child in ipairs(node.children) do local match=find(predicate,child);if match then return match end end
end
local function button(text) return assert(find(function(n) return n.kind=='button' and (n.props.text==text or n.props.glyph==text) end),text).props.onClick end
m.init(render,function() expanded=true end);render()
assert(find(function(n) return n.props.key=='example.md' end)).props.onClick()
assert(not expanded, "Opening a card must keep compact mode")
assert(find(function(n) return n.kind=='markdown' end).props.text:find('Hello',1,true))
button('Edit')()
local editor=assert(find(function(n) return n.kind=='input' and n.props.multiline end))
editor.props.onChange('# Changed\n\n```c\nint x = 1;\n```')
assert(m.save());assert(fs['/notes/example.md']:find('int x',1,true))
editor.props.onChange('local draft');fs['/notes/example.md']='external edit'
assert(not m.save());assert(fs['/notes/example.md']=='external edit');assert(fs['/data/draft-example.md']=='local draft')
fs['/notes/example.md']='# Changed\n\n```c\nint x = 1;\n```';assert(m.save())
render();button('Preview')();button('trash')();assert(fs['/notes/.trash/example.md']=='local draft');assert(not fs['/notes/example.md'])
button('plus')();assert(fs['/notes/Untitled.md'])
render();local title=assert(find(function(n) return n.kind=='input' and n.props.key=='title-Untitled.md' end))
title.props.onSubmit('../unsafe');assert(fs['/notes/Untitled.md'])
title.props.onSubmit('Renamed');assert(fs['/notes/Renamed.md']);assert(not fs['/notes/Untitled.md'])
expanded=false;render()
assert(not find(function(n) return n.props.key=='expanded-workspace' end))
expanded=true;render()
assert(find(function(n) return n.props.key=='expanded-workspace' end))
assert(find(function(n) return n.props.key=='card-list' end))
assert(find(function(n) return n.props.key=='detail' end))
print('PASS: loading, expansion, Markdown preview, editing, saving, conflict recovery, recoverable deletion, creation, rename and path validation')

-- Regression: unchanged data must not reread bodies or rebuild the UI each tick.
button('arrow-left')();expanded=false;render()
reads={};local before=redraws
for _=1,20 do m.tick() end
assert(redraws==before,'idle ticks must not redraw')
assert(next(reads)==nil,'idle index must reuse cached bodies')
-- Preview processing is bounded even for a very large Markdown body.
local large='# Large\n'..string.rep('**preview** ',100000)..'DEEP_SEARCH_SENTINEL'
fs['/notes/large.md']=large
m.tick()
assert(redraws==before+1,'new file must refresh the index')
local row=assert(find(function(n) return n.props.key=='large.md' end))
assert(#row.children[2].props.text<=180,'preview must be bounded')
reads={};before=redraws
for _=1,50 do render() end
assert(next(reads)==nil,'animation renders must never read note files')
local search=assert(find(function(n) return n.props.key=='card-search' end))
search.props.onChange('deep_search_sentinel')
assert(find(function(n) return n.props.key=='large.md' end),'search must include the full note')
search=assert(find(function(n) return n.props.key=='card-search' end))
search.props.onChange('')
-- Selected-reader same-size/same-timestamp edits still update from disk.
assert(m.open('large.md'))
assert(not find(function(n) return n.props.key=='card-list' end),'compact reader must skip the invisible index')
fs['/notes/large.md']='# Other'..large:sub(8)
before=redraws;m.tick()
assert(redraws==before+1)
assert(find(function(n) return n.kind=='markdown' end).props.text==fs['/notes/large.md'])
reads={};before=redraws;m.tick()
assert(redraws==before,'unchanged selected reader must not redraw')
assert(reads['/notes/large.md']==1,'reader should check its own file only')
-- Manual refresh bypasses metadata caches for same-size edits to other notes.
button('arrow-left')()
fs['/notes/Renamed.md']=string.rep('Z',#fs['/notes/Renamed.md'])
button('refresh')()
assert(m.open('Renamed.md'))
assert(find(function(n) return n.kind=='markdown' end).props.text==fs['/notes/Renamed.md'])
-- UTF-8 preview truncation must preserve valid code points.
button('arrow-left')();fs['/notes/unicode.md']=string.rep('界',250);m.tick()
row=assert(find(function(n) return n.props.key=='unicode.md' end))
assert(utf8.len(row.children[2].props.text),'preview must remain valid UTF-8')
print('PASS: idle read/redraw caching, large-note bounded previews, animation render isolation, full-body search, external edits, forced refresh and UTF-8')
