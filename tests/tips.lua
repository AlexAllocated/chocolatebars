-- Each invocation can run in a separate simulated client locale.
local env=dofile("tests/runtime.lua")
local locale=arg[1] or "enUS"
GetLocale=function() return locale end
local handler,modified,version
LinkUtil={
    IsLinkHandlerRegistered=function(name) return name~="chocolatebarstip" or handler~=nil end,
    RegisterLinkHandler=function(name,callback)
        assert(name=="chocolatebarstip" and not handler)
        handler=callback
    end,
}
IsModifiedClick=function(key) return key=="CHATLINK" and modified end
local function loadAddon()
    local addon={}
    for file in io.lines("chocolatebars.toc") do
        version=version or file:match("^## Version: (%S+)")
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",addon) end
    end
    return addon
end
local H=loadAddon()
assert(version)
C_AddOns={GetAddOnMetadata=function() return version end}
ChocolateBarsDB={wrapperAnimations=false,releaseNotesSeenVersion=version}
ChocolateBarsCharacterDB={welcomed=true}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
env.event("PLAYER_ENTERING_WORLD",true,false)
local account=ChocolateBarsDB
assert(account.showStartupTips and account.hintPool and #env.messages==1)
assert(handler and not H:ScheduleStartupHint())
local rows=H:GetHintCatalog()
assert(#rows>=24)
local expected={}
for _,row in ipairs(rows) do
    assert(row.text~="" and not expected[row.id] and not row.text:find("|H",1,true))
    expected[row.id]=H:FormatHintEntry(row)
end
assert(expected.spellRanks and expected.spellRanks:find("|Hchocolatebarstip:actions|h",1,true))
assert(expected.copy and expected.copy:find("|Hchocolatebarstip:controls|h",1,true))
local prefix="|TInterface\\AddOns\\chocolatebars\\Media\\TipIcon:14:14:0:0|t |cffffd100"..H.L("Tip:").."|r"
for i=1,#rows do
    if i>1 then SlashCmdList.CHOCOLATEBARS(i%2==0 and " TIP " or "hint") end
    local last=account.hintPool.last
    assert(env.messages[i]==expected[last],last)
    assert(env.messages[i]:sub(1,#prefix)==prefix)
    expected[last]=nil
end
assert(not next(expected))
-- An existing player who has seen the previous catalog gets the new tip before a refill.
account.hintPool.seen.copy=nil
assert(H:ShowHint() and account.hintPool.last=="copy" and account.hintPool.seen.unlock)
local last=account.hintPool.last
assert(H:ShowHint() and account.hintPool.last~=last)
local e=H.editor
handler("chocolatebarstip:actions")
assert(e.globalPages.actions:IsVisible() and e.startupTips:IsVisible() and e.nextTip:IsVisible())
local function click(b) b.scripts.OnClick(b,"LeftButton",false) end
click(e.startupTips)
assert(not account.showStartupTips)
local old=#env.messages
click(e.nextTip)
assert(#env.messages==old+1 and not account.showStartupTips)
assert(not H:ParseHintActionLink("questtogethertip:actions"))
handler("chocolatebarstip:bars:extra")
handler("chocolatebarstip:openEditor")
modified=true
handler("chocolatebarstip:devices")
modified=false
env.combat=true
handler("chocolatebarstip:bars")
env.combat=false
assert(e.globalPages.actions:IsVisible())
for _,page in ipairs({"devices","bars","controls"}) do
    handler("chocolatebarstip:"..page)
    assert(e.tab==page,page)
end
for _,page in ipairs({"actions","appearance","cues","effects"}) do
    handler("chocolatebarstip:"..page)
    assert(e.globalPages[page]:IsVisible(),page)
end
handler("chocolatebarstip:notes")
assert(ChocolateBarsReleaseNotes and ChocolateBarsReleaseNotes:IsShown())
-- A new instance without a free link handler still prints plain local tips.
local nextLogin=loadAddon()
nextLogin.started=true
nextLogin.startRuntime()
assert(nextLogin.openDB(account,{})==account)
assert(not nextLogin:ScheduleStartupHint())
last=account.hintPool.last
assert(nextLogin:ShowHint() and account.hintPool.last~=last)
assert(not env.messages[#env.messages]:find("|H",1,true))
account.showStartupTips=true
account.enabled=false
assert(not nextLogin:ScheduleStartupHint())
account.enabled=true
local previous,chat=account.hintPool,DEFAULT_CHAT_FRAME
DEFAULT_CHAT_FRAME=nil
assert(not nextLogin:ShowHint() and account.hintPool==previous)
DEFAULT_CHAT_FRAME=chat
assert(nextLogin:ScheduleStartupHint() and account.hintPool~=previous)
print("Verified "..#rows.." local ChocolateBars tips, chat links, safety, opt-out, history and refill in "..locale)
