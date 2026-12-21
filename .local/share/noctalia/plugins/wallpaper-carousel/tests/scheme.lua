-- Async queue checks; never invokes real commands or writes a real palette.
local queue,states,written={}, {},{}
local capturedPalette
local function generated()
    local dark,light={},{}
    for _,key in ipairs({'primary','on_primary','secondary','on_secondary','tertiary','on_tertiary','error','on_error','surface','on_surface','surface_container','on_surface_variant','outline_variant','shadow','hover','on_hover'}) do dark[key]='#123456';light[key]='#abcdef' end
    return {dark=dark,light=light}
end
noctalia={
 getSetting=function(key) return ({['theme.source']='wallpaper',['theme.wallpaper_scheme']='m3-content',['theme.custom_palette']='PreviousCustom'})[key] end,
 state={set=function(k,v) states[k]=v end},getenv=function() return nil end,
 mkdirAll=function() return true end,renameFile=function(a,b) written[b]=written[a];written[a]=nil;return true end,writeFile=function(p,value) written[p]=value;return true end,
 json={decode=generated,encode=function(value) return type(value)=='string' and ('"'..value..'"') or (function() capturedPalette=value;return 'compatible-colors' end)() end},
 runAsync=function(argv,cb) queue[#queue+1]={argv=argv,cb=cb};return true end,
}
local m=assert(loadfile('/home/rev/.local/share/noctalia/plugins/wallpaper-carousel/scheme.luau'))()
local function complete(index) queue[index].cb({exitCode=0,stdout='colors'}) end
m.preview('/A.png');assert(#queue==1)
m.preview('/B.png');complete(1)
assert(#queue==2 and queue[2].argv[3]=='/B.png')
assert(next(written)==nil,'Stale generation must not apply')
complete(2);assert(capturedPalette.version==nil and capturedPalette.dark.mPrimary=='#123456' and capturedPalette.light.mPrimary=='#abcdef');assert(#queue==3 and queue[3].argv[3]=='color-scheme-set' and queue[3].argv[4]=='custom')
m.finish();complete(3)
assert(queue[4].argv[4]=='wallpaper' and queue[4].argv[5]=='m3-content')
complete(4);assert(queue[5].argv[3]=='config-set' and queue[5].argv[5]=='"PreviousCustom"')
complete(5);assert(states.scheme_baseline==nil)
m.preview('/C.png');m.finish();complete(6)
assert(queue[7].argv[4]=='wallpaper','Closing during generation must restore, never apply late colors')
complete(7);complete(8)
m.preview('/D.png');m.choose('builtin','Nord');complete(9)
assert(queue[10].argv[4]=='builtin' and queue[10].argv[5]=='Nord')
complete(10);complete(11)
print('PASS: newest selection wins, stale colors ignored, restore waits for in-flight work, original source and custom preference restored, close during generation')
