-- Run once per locale or with the default English catalog.
local env=dofile("tests/runtime.lua")
local locale=arg[1] or "enUS"
GetLocale=function() return locale end
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local private="Character-Realm-Private"
local version="1.13.0"
C_AddOns={GetAddOnMetadata=function() return version end}
local sfx="1"
C_CVar={GetCVar=function(name)
    if name=="Sound_EnableSFX" then return sfx end
    assert(name=="Sound_EnableAllSound")
    return "1"
end}
local function forbidden() error(private) end
C_ChatInfo={SendAddonMessage=forbidden}
SendChatMessage=forbidden
UnitName=forbidden
UnitGUID=forbidden
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
assert(H.put("F",1,{kind="spell",id=810}))
assert(H.apply() and H.boundCount>0)
H.debug:Append(private..string.rep("X",35000),"SETUP")
H.editProfiles.name=private
H.openEditor()
local E=H.editor
local function click(b)
    assert(b:IsVisible() and b:IsEnabled())
    b.scripts.OnClick(b,"LeftButton")
end
assert(E.troubleshoot.caption:GetText()==H.L("Troubleshoot"))
assert(-E.troubleshoot.point[3]+E.troubleshoot:GetHeight()<-E.globalStyle.point[5])
-- No collecting or opening a copy box during combat.
env.combat=true
SlashCmdList.CHOCOLATEBARS("diag")
assert(not ChocolateBarsDiagnostics and env.messages[#env.messages]:find("/chocolatebars diag",1,true))
env.combat=false
local messages=#env.messages
local live,overrides=H.live,env.overrides
local db,char=CopyTable(H.db),CopyTable(H.char)
local function same(a,b)
    if type(a)~="table" then return assert(a==b) end
    for key,v in pairs(a) do same(v,b[key]) end
    for key in pairs(b) do assert(a[key]~=nil) end
end
local apply,prepare=H.apply,H.prepareDevices
H.apply,H.prepareDevices=forbidden,forbidden
local function tick(f) f.scripts.OnUpdate(f,1/60) end
local function run(f,topic,total)
    click(f.rows[topic])
    for done=0,total-1 do
        local completed=done
        for index=1,done do
            if f.rows[index].info:GetText()==H.L("Skipped") then completed=completed-1 end
        end
        assert(f.page=="running" and f.body:GetText():find(H.F("{1}/{2} complete",completed,total),1,true))
        assert(f.fill:IsShown()==(completed>0))
        tick(f)
    end
    assert(f.page=="results")
end
local function copy(f)
    click(f.actions[3])
    assert(f.page=="copy" and f.box.focused and f.box.multiline)
    local text=f.box:GetText()
    assert(f.box.highlightedText==text and #text<=32768)
    assert(not text:find(private,1,true) and not text:find("|",1,true))
    assert(text:find("omitted=0\nEnd ChocolateBars diagnostics"))
    return text
end
click(E.troubleshoot)
local f=ChocolateBarsDiagnostics
assert(f:IsVisible() and f.page=="choose" and #f.rows==6)
assert(f.head:GetText()==H.L("What seems to be giving you trouble?"))
assert(not f.actions[2]:IsShown())
if locale~="enUS" then
    assert(f.head:GetText()~="What seems to be giving you trouble?")
    assert(E.troubleshoot.caption:GetText()~="Troubleshoot")
end
run(f,6,6)
click(f.actions[2])
assert(f.page=="details" and f.rows[3].info:GetText():find("visible=1"))
click(f.actions[1])
local report=copy(f)
for _,key in ipairs({"setup","devices","keys","hud","layers","effects"}) do
    assert(report:find("check."..key.."=pass",1,true),report)
end
assert(report:find("before.keys.expected="..H.boundCount,1,true))
assert(report:find("before.setup.locale="..locale,1,true))
assert(report:find("before.layers.layer8=1",1,true))
assert(f.maximum>0 and f.scrollBar:IsShown())
f.scroll.scripts.OnMouseWheel(f.scroll,-1)
assert(f.scrollOffset==nil and f.scroll:GetVerticalScroll()==42 and f.scrollBar.value==42)
f.scrollBar:SetValue(89)
assert(f.scroll:GetVerticalScroll()==89)
f.box:SetText(private)
f.box.scripts.OnTextChanged(f.box,true)
assert(f.box:GetText()==report)
f.box.scripts.OnEscapePressed(f.box)
assert(not f.box.focused)
click(f.actions[2])
assert(f.box.focused and f.box.highlightedText==report)
click(f.actions[3])
assert(not f:IsShown() and not f.box.focused and #env.messages==messages)
same(db,H.db);same(char,H.char)
assert(H.live==live and env.overrides==overrides and not env.nativeWrites)
H.apply,H.prepareDevices=apply,prepare
-- A fresh snapshot precedes topic selection. Reopening the previous session
-- must preserve its evidence despite changes to the current settings.
H.db.hudOpacity=0
SlashCmdList.CHOCOLATEBARS("  DIAGNOSTICS ")
assert(f.page=="choose" and f.rows[2].info:GetText()==H.L("Recommended"))
click(f.actions[1])
assert(copy(f)==report)
click(f.actions[1]); click(f.actions[1])
H.db.hudOpacity=1
run(f,2,3)
local hud=copy(f)
assert(hud:find("before.hud.opacity=0",1,true) and hud:find("after.hud.opacity=1",1,true))
assert(hud:find("check.hud=pass",1,true) and not hud:find("check.keys",1,true))
click(f.close)
assert(H.debug:ShowDiagnostics())
H.live.conflicts[private]=private
run(f,3,3)
assert(f.rows[2].info:GetText()==H.L("Two devices share a key. The first enabled device with a mapping for it takes priority."))
assert(copy(f):find("check.keys=warning",1,true))
H.live.conflicts[private]=nil
click(f.close)
-- No API fault, hostile build metadata, secret or arbitrary identifier may
-- escape into the report. Other readers must still run when one fails.
local bindingPlan=H.bindingPlan
H.bindingPlan=forbidden
version=private.."\n|H"
H.db.keyboardLayout=private
H.db.titleBars=123456789
H.db.barArtwork=C_Spell.GetSpellDisplayCount()
sfx=C_Spell.GetSpellDisplayCount()
SlashCmdList.CHOCOLATEBARS("diag")
run(f,6,6)
local bad=copy(f)
for _,field in ipairs({"fault.keys=true","check.keys=unknown","check.layers=pass","version=unknown",
    "keyboard=unknown","titles=unknown","artwork=inaccessible","check.effects=unknown"}) do assert(bad:find(field,1,true),field) end
assert(not bad:find("123456789",1,true) and not bad:find("forbidden",1,true))
click(f.close)
H.bindingPlan=bindingPlan
version,sfx="1.13.0","1"
H.db.keyboardLayout,H.db.titleBars,H.db.barArtwork=db.keyboardLayout,db.titleBars,db.barArtwork
-- Optional checks must never claim a partial run passed. Escape, the close
-- button, a restriction transition and combat all stop work.
SlashCmdList.CHOCOLATEBARS("diag")
click(f.rows[6]);tick(f);click(f.actions[1])
click(f.actions[2])
assert(f.body:GetText():find(H.F("{1}/{2} complete",1,6),1,true))
assert(f.body:GetText():find(H.L("Skipped").."  5",1,true))
click(f.actions[1])
local partial=copy(f)
assert(partial:find("reason=early") and partial:find("check.setup=pass",1,true) and partial:find("check.keys=skipped",1,true))
click(f.close)
SlashCmdList.CHOCOLATEBARS("diag")
click(f.rows[6])
env.combat=true
env.event("PLAYER_REGEN_DISABLED")
assert(not f:IsShown())
tick(f)
env.combat=false
SlashCmdList.CHOCOLATEBARS("diag")
click(f.actions[1])
assert(copy(f):find("check.setup=skipped",1,true))
Enum.AddOnRestrictionType={Encounter=1}
C_RestrictedActions={GetAddOnRestrictionState=function() return 1 end}
f.scripts.OnUpdate(f,.3)
assert(not f:IsShown() and not f.box.focused and not H.openDiagnosticWizard())
C_RestrictedActions=nil
UIParent:SetSize(540,310)
SlashCmdList.CHOCOLATEBARS("diag")
assert(f:GetScale()<1)
H.selectTheme("mint")
tick(f)
assert(f.head.textColor[1]==H.ui.palette.accent[1] and f.palette==H.ui.palette)
click(f.close)
UIParent:SetSize(1440,900)
-- Distinguish a disabled device, a fixed mouse layer and a muted game.
assert(H.changeDevice("mouse12","add") and H.apply())
SlashCmdList.CHOCOLATEBARS("diag")
run(f,4,3)
assert(copy(f):find("check.layers=warning",1,true))
click(f.close)
H.setDeviceEnabled("mouse12",false)
assert(H.apply())
SlashCmdList.CHOCOLATEBARS("diag")
run(f,1,2)
assert(copy(f):find("check.devices=warning",1,true))
click(f.close)
sfx="0"
SlashCmdList.CHOCOLATEBARS("diag")
run(f,5,2)
assert(copy(f):find("check.effects=warning",1,true))
click(f.close)
H.db.enabled=false
assert(H.apply())
SlashCmdList.CHOCOLATEBARS("diag")
run(f,6,6)
local off=copy(f)
assert(off:find("check.setup=warning",1,true) and off:find("check.hud=skipped",1,true))
click(f.close)
-- Commands still work when setup failed and there are no settings to inspect.
H.db,H.char,H.live=nil,nil,nil
SlashCmdList.CHOCOLATEBARS("diag")
run(f,6,6)
local unavailable=copy(f)
assert(unavailable:find("check.setup=failed",1,true) and unavailable:find("check.devices=skipped",1,true))
print("Passed ChocolateBars wizard, isolation, reports, navigation, restrictions and findings in "..locale..".")
