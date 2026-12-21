-- Model checks never access source wallpapers or apply a real wallpaper.
local applied,writes,tree,clock={}, {},nil,1000
local stateValues={}
local minimal=false
local items={}
for i=1,6 do items[i]={path='/wall/'..i..'.png',name='Image '..i,filename=i..'.png',thumbnail='/thumb/'..i..'.jpg',width=1920,height=1080,bytes=1048576,palette={'#112233'},collection='.'} end
noctalia={
 pluginDataDir=function() return '/data' end,pluginDir=function() return '/plugin' end,
 readFile=function() return nil end,getConfig=function(key) if key=='minimal' then return minimal end;return key=='wallpaper_dir' and '/wall' or false end,expandPath=function(p) return p end,
 json={decode=function(raw) return raw=='scan' and {items=items,errors={}} or {} end,encode=function() return 'saved' end},
 runAsync=function(argv,cb) cb({exitCode=0,stdout='scan'});return true end,
 wallpaperPath=function() return '/wall/1.png' end,nowMs=function() return clock end,
 getColor=function() return "#111318" end,
 getSetting=function(key) return ({['theme.source']='wallpaper',['theme.wallpaper_scheme']='m3-content',['theme.builtin']='Nord'})[key] end,
 getenv=function() return nil end,listDir=function() return {} end,isDarkMode=function() return true end,
 writeFile=function(p,s) writes[p]=s;return true end,
 setWallpaper=function(...) applied[#applied+1]={...} end,
 state={set=function(k,v) stateValues[k]=v end,get=function(k) return stateValues[k] end},focusedOutputName=function() return 'DP-1' end,
}
layer={outputName=function() return 'DP-1' end,setNeedsFrameTick=function() end}
ui=setmetatable({},{__index=function(_,kind) return function(props,children) return {kind=kind,props=props or {},children=children or {}} end end})
local m=assert(loadfile('/home/rev/.local/share/noctalia/plugins/wallpaper-carousel/model.luau'))()
local function render() tree=m.render(1544) end
local function find(fn,node)
 node=node or tree;if fn(node) then return node end
 for _,child in ipairs(node.children) do local found=find(fn,child);if found then return found end end
end
m.init(render);render()
m.navigate(-1);assert(#applied==0)
assert(m.frame());clock=1300;assert(not m.frame())
m.apply();assert(applied[1][1]=='DP-1' and applied[1][2]=='/wall/6.png')
m.toggleFavorite();assert(writes['/data/favorites.json'])
find(function(n) return n.props.text=='Favorites' end).props.onClick()
assert(find(function(n) return n.props.text=='Image 6' end))
find(function(n) return n.props.key=='search' end).props.onChange('no match')
local count=#applied;m.apply();assert(#applied==count)
find(function(n) return n.props.key=='search' end).props.onChange('Image 6')
find(function(n) return n.props.text=='This display' end).props.onClick()
m.apply();assert(#applied[#applied]==1 and applied[#applied][1]=='/wall/6.png')
find(function(n) return n.props.key=='palette' end).props.onClick()
assert(find(function(n) return n.props.key=='palette-dropdown' end).props.visible)
assert(find(function(n) return n.props.key=='carousel-images' end).props.visible)
assert(find(function(n) return n.props.key=='filmstrip' end),'Images must remain mounted when palette menu opens')
find(function(n) return n.props.key=='palette-search' end).props.onChange('Nord')
find(function(n) return n.props.key=='builtin:Nord' end).props.onClick()
assert(stateValues.palette_choice.source=='builtin' and stateValues.palette_choice.name=='Nord')
assert(not find(function(n) return n.props.key=='palette-dropdown' end).props.visible)
minimal=true;render()
assert(tree.props.key=='minimal-carousel')
assert(find(function(n) return n.kind=='image' end))
assert(find(function(n) return n.props.key=='minimal-palette' end))
assert(not find(function(n) return n.kind=='button' or n.kind=='input' or n.kind=='select' end),'Minimal mode must contain no picker or controls')
assert(not find(function(n) return n.props.text=='Applied' end))
m.navigate(1);assert(tree.props.key=='minimal-carousel')
minimal=false;render();assert(find(function(n) return n.props.key=='palette' end))
print('PASS: cyclic navigation, smooth motion completion, no application during browsing, explicit apply, favorites, empty search, display scope')
