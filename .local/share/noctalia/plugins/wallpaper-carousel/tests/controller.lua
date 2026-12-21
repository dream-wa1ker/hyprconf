-- Preview lifecycle and keyboard checks; never changes real wallpaper settings.
local state,watchers,commands,applied,layers={}, {},{}, {},{}
local configured=0
local deferred={}
noctalia={
 state={set=function(k,v) state[k]=v;if watchers[k] then watchers[k](v) end end,get=function(k) return state[k] end,watch=function(k,fn) watchers[k]=fn end},
 runAsync=function(argv,cb) commands[#commands+1]=argv;if cb then if argv[3]=="bar-auto-hide-set" and argv[4]=="on" then deferred[#deferred+1]=cb else cb({exitCode=0}) end end;return true end,
 outputs=function() return {{name='DP-1',height=1200},{name='DP-2',height=1080}} end,
 focusedOutputName=function() return 'DP-1' end,
 setWallpaper=function(...) applied[#applied+1]={...} end,
}
noctalia.layer={show=function(id) layers[id]=true end,hide=function(id) layers[id]=false end,configure=function(id,props) layers[id..'-props']=props;if id=="preview" then configured=configured+1 end end}
local originalRequire=require
require=function(path)
 return {preview=function() end,finish=function() end,exit=function() end}
end
noctalia.getSetting=function(key) if key=='bar.left' then return {position='left',thickness=40,reserve_space=false,smart_auto_hide=true} end end
noctalia.getConfig=function() return false end
assert(loadfile('/home/rev/.local/share/noctalia/plugins/wallpaper-carousel/controller.luau'))()
require=originalRequire
onIpc('open');for _,cb in ipairs(deferred) do cb({exitCode=0}) end;deferred={};assert((function() for _,cmd in ipairs(commands) do if cmd[3]=='hl.dsp.submap("wallpaper-carousel")' then return true end end end)())
noctalia.state.set('preview',{action='show',path='/preview.png',scope='all'})
assert(layers.preview and layers['preview-props'].output=='all')
assert(state.preview_path=='/preview.png' and #applied==0)
noctalia.state.set('preview',{action='show',path='/next.png',scope='focused',output='DP-1'})
assert(layers['preview-props'].output=='DP-1' and state.preview_path=='/next.png' and #applied==0)
local countConfigured=configured
noctalia.state.set('preview',{action='show',path='/third.png',scope='focused',output='DP-1'})
assert(configured==countConfigured,'Navigation must not recreate preview surfaces')
onIpc('close')
assert((function() for _,cmd in ipairs(commands) do if cmd[3]=='hl.dsp.submap("reset")' then return true end end end)())
assert(layers.preview==false and state.preview_path==nil and #applied==0)
onIpc('open');noctalia.state.set('preview',{action='show',path='/chosen.png',scope='focused',output='DP-1'})
noctalia.state.set('preview',{action='commit',path='/chosen.png',scope='focused',output='DP-1'})
assert(layers.preview==false and #applied==0)
onIpc('open');noctalia.state.set('preview',{action='show',path='/temporary.png',scope='focused',output='DP-1'})
onConfigChanged();assert(state.open==true)
onExit();assert(layers.preview==false and #applied==0)
assert((function() for _,cmd in ipairs(commands) do if cmd[3]=='hl.dsp.submap("reset")' then return true end end end)())
for _,cmd in ipairs(commands) do
 assert(cmd[3]~='bar-hide' and cmd[3]~='bar-show' and cmd[3]~='bar-auto-hide-set','Carousel must not modify bar visibility')
end
print('PASS: instant preview layer lifecycle, output scope, no native wallpaper changes, commit cleanup, close cleanup and unload cleanup')
