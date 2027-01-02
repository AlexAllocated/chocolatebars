-- Offline only. Each boot gets a fresh command registry, as on /reload.
local function boot(taken)
    local env=dofile("tests/runtime.lua")
    local H={}
    SLASH_CHOCOLATEBARS1,SLASH_CHOCOLATEBARS2=nil,nil
    hash_SlashCmdList={["/CB"]=taken}
    for file in io.lines("chocolatebars.toc") do
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
    end
    env.event("ADDON_LOADED","chocolatebars")
    env.event("PLAYER_LOGIN")
    local registry=hash_SlashCmdList
    for i=1,3 do
        local alias=_G["SLASH_CHOCOLATEBARS"..i]
        if not alias then break end
        registry[alias:upper()]=SlashCmdList.CHOCOLATEBARS
    end
    local calls=0
    H.openEditor=function() calls=calls+1 end
    H.openReleaseNotes=function() calls=calls+10 end
    registry["/CHOCOLATEBARS"]("")
    assert(calls==1)
    if taken then
        assert(registry["/CB"]==taken and SLASH_CHOCOLATEBARS2==nil)
    else
        assert(registry["/CB"]==registry["/CHOCOLATEBARS"])
        registry["/CB"](" notes ")
        assert(calls==11)
    end
end
boot()
boot(function() error("foreign shortcut was invoked") end)
print("ChocolateBars commands open settings and notes and yield to an existing shortcut.")
