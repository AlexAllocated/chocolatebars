local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local report=H.debug:BuildDiagnosticExport()
for _,field in ipairs({"addon=ChocolateBars","library=libchev "..H.LibChev.VERSION,"client.interface=16001","hud.layout="..H.db.layout,
    "layer.Base.bar=","Starting "..H.db.layout}) do assert(report:find(field,1,true),field) end
local success,passed,failed=H.debug:RunTests(false,false)
assert(success and passed>=2 and failed==0)
local original=H.debug.HandleCommand
local command
H.debug.HandleCommand=function(_,msg) command=msg;return true end
SlashCmdList.CHOCOLATEBARS("diag"); assert(command=="diag")
H.debug.HandleCommand=original
env.combat=true;assert(H.debug.policy.ui.restricted());env.combat=false
Enum.AddOnRestrictionType={Encounter=1}; C_RestrictedActions={GetAddOnRestrictionState=function() return 1 end}
assert(H.debug.policy.ui.restricted())
C_RestrictedActions.GetAddOnRestrictionState=function()return 0 end
assert(not H.debug.policy.ui.restricted())
print("Passed ChocolateBars diagnostic report, command routing, isolated self-tests and restriction policy.")
