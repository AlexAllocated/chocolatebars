-- Offline. Run from the repository root. Four native notifications per render frame.
local env=dofile("tests/runtime.lua")
local H={}
for path in io.lines("chocolatebars.toc") do
    if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
end
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
env.widgetLayout(H,false)
for i,key in ipairs({"F","G","A","S","D","Q","E","R"}) do
    H.put(key,1,{kind="spell",id=810+i})
end
assert(H.apply())
local callbacks={}
C_Timer.After=function(_,fn) callbacks[#callbacks+1]=fn end
local calls,original=0,H.refreshHUD
H.refreshHUD=function(...) calls=calls+1; return original(...) end
local function tick()
    for i=1,2 do env.event("SPELL_UPDATE_COOLDOWN"); env.event("SPELL_UPDATE_USABLE") end
    local work=callbacks
    callbacks={}
    for _,run in ipairs(work) do run() end
end
for _,fps in ipairs({60,144}) do
    tick()
    calls=0
    local total,times=0,{}
    collectgarbage("collect")
    for i=1,fps*10 do
        local start=os.clock()
        tick()
        local elapsed=(os.clock()-start)*1000
        total=total+elapsed
        times[i]=elapsed
    end
    table.sort(times)
    collectgarbage("stop")
    local memory=collectgarbage("count")
    local repaints=calls
    for _=1,100 do tick() end
    print(("fps=%d cpu=%.2fms/s p95=%.3fms p99=%.3fms full=%d KiB/frame=%.2f"):format(fps,total/10,times[math.ceil(#times*.95)],times[math.ceil(#times*.99)],repaints,(collectgarbage("count")-memory)/100))
    collectgarbage("restart")
end
