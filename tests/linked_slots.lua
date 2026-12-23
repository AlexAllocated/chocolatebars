-- A fresh character keeps the actual binding and slot until the user edits a key.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local page=1
local main=CreateFrame("Button","ActionButton1",UIParent)
main.CalculateAction=function() return (page-1)*12+1 end
local override=CreateFrame("Frame","OverrideActionBar",UIParent); override:Hide()
local vehicle=CreateFrame("Button","OverrideActionBarButton1",override); vehicle.action=181
function GetActionButtonForID(n)
    return override:IsShown() and _G["OverrideActionBarButton"..n] or _G["ActionButton"..n]
end
local bar=CreateFrame("Frame","MultiBarBottomLeft",UIParent)
local fixed=CreateFrame("Button","MultiBarBottomLeftButton3",bar); fixed.action=63
bar.actionButtons={[3]=fixed}
local extra=CreateFrame("Button","ExtraActionButton1",UIParent); extra.action=169
C_ActionBar.GetActionTexture=function(slot) return 9000+slot end
C_ActionBar.GetActionDisplayCount=function(slot) return tostring(slot) end
C_ActionBar.GetActionText=function(slot) return env.slots[slot] and env.slots[slot].name end
C_ActionBar.GetActionCooldownDuration=function(slot) return {id=slot} end
C_ActionBar.IsCurrentAction=function(slot) return env.currentSlot==slot end
env.movementBindings={ACTIONBUTTON1={"1","F"},MULTIACTIONBAR1BUTTON3={"SHIFT-2"},
    ["CLICK MultiBarBottomLeftButton3:LeftButton"]={"ALT-3"},NEXTACTIONPAGE={"4"},EXTRAACTIONBUTTON1={"5"}}
env.slots[1]={kind="spell",id=810}; env.slots[63]={kind="item",id=310}
env.slots[169]={kind="spell",id=820}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function key(id,layer) return assert(H.hudAnchor(id,layer or 1)) end
local function linked(b,slot)
    assert(b.nativeSlot==slot and b.displayAction.id==slot and b.icon.tex==9000+slot)
    assert(not b.arrow:IsShown() and b.legend.point[1]=="TOPRIGHT" and b.count:GetText()==tostring(slot))
    assert(b.cd.duration.id==slot)
end
local one=key("1"); linked(one,1); linked(key("F"),1); linked(key("5"),169)
assert(not env.overrides["1"] and not env.overrides.F and not H.char.assignments.keyboard["1"])
assert(not key("4").displayAction and not key("4").arrow:IsShown())
H.openEditor("1",1)
assert(H.editor.dropName:GetText()=="Spell 810" and H.editor.dropHint:GetText()=="Linked to WoW action bar")
local function editorKey(id)
    for _,b in ipairs(H.editor.keys) do if b.key.id==id then return b end end
end
linked(editorKey("1"),1)
one.scripts.OnEnter(one); assert(GameTooltip.tooltipAction==1)
env.cursor={"item",117}; env.event("CURSOR_CHANGED"); GameTooltip.tooltipAction=nil
one.dropTarget.scripts.OnEnter(one.dropTarget)
assert(GameTooltip:GetOwner()==one.dropTarget and GameTooltip.tooltipAction==1 and env.cursor[2]==117)
one.dropTarget.scripts.OnLeave(one.dropTarget); ClearCursor(); env.event("CURSOR_CHANGED")
env.currentSlot=1; env.event("ACTIONBAR_UPDATE_STATE")
assert(one.currentSpellBorder.alpha==1)
C_ActionBar.IsAttackAction=function(slot) return slot==1 end
C_ActionBar.IsAutoRepeatAction=function(slot) return slot==13 end
env.event("ACTIONBAR_UPDATE_STATE")
assert(one.repeatFlash:GetAlpha()==1)
env.combat=true; page=2; env.event("ACTIONBAR_PAGE_CHANGED")
assert(not one.displayAction and not editorKey("1").displayAction and not env.overrides["1"])
env.slots[13]={kind="spell",id=812}; env.event("ACTIONBAR_SLOT_CHANGED",13)
assert(one.repeatFlash:GetAlpha()==1); linked(one,13); linked(editorKey("1"),13); assert(H.editor.dropName:GetText()=="Spell 812")
env.slots[13]={kind="item",id=310}; env.event("ACTIONBAR_SLOT_CHANGED",13)
assert(one.displayItemID==310 and not one.displaySpellID)
env.slots[181]={kind="spell",id=820}; override:Show(); env.event("UPDATE_OVERRIDE_ACTIONBAR")
linked(one,181)
override:Hide(); page=1; env.event("UPDATE_BONUS_ACTIONBAR"); linked(one,1)
local macroName=GetMacroInfo(1)
env.slots[1]={kind="macro",id=1,name=macroName}; env.event("ACTIONBAR_SLOT_CHANGED",1)
linked(one,1); assert(one.displaySpellID==GetMacroSpell(macroName) and H.editor.dropName:GetText()==macroName)
env.slots[1]={kind="spell",id=810}; env.event("ACTIONBAR_SLOT_CHANGED",1)
env.mods=1; env.event("MODIFIER_STATE_CHANGED"); linked(key("2",2),63)
assert(not key("1",2).displayAction and not env.overrides["SHIFT-2"])
env.mods=4; env.event("MODIFIER_STATE_CHANGED"); linked(key("3",5),63)
env.mods=0; env.combat=false; env.event("PLAYER_REGEN_ENABLED"); env.event("MODIFIER_STATE_CHANGED")
-- A changed slot cancels a move. A successful move removes only this shortcut,
-- leaves its alternate key working and never modifies the underlying WoW slot.
H.setArranging(true)
H.startAbilityDrag(one); assert(H.isDraggingAbility())
page=2; env.event("ACTIONBAR_PAGE_CHANGED")
assert(H.dropAbilityOn(key("G"))); assert(not H.char.assignments.keyboard.G and select(2,H.nativeShortcut("1",1))=="ACTIONBUTTON1")
page=1; env.event("ACTIONBAR_PAGE_CHANGED"); H.startAbilityDrag(one); assert(H.dropAbilityOn(key("G")))
assert(key("G").displayAction.kind=="spell" and key("G").displayAction.id==810 and not one.displayAction)
assert(env.slots[1].id==810 and select(2,H.nativeShortcut("1",1))=="ACTIONBUTTON1" and env.overrides["1"].target)
linked(key("F"),1)
assert(H.assignAbility("F",1,{kind="spell",id=812}) and key("F").displayAction.id==812)
assert(env.slots[1].id==810 and select(2,H.nativeShortcut("F",1))=="ACTIONBUTTON1")
assert(H.assignAbility("F",1,nil) and not env.overrides.F); linked(key("F"),1)
local apply=H.apply; H.apply=function() H.apply=apply; return nil,"Failed" end
assert(not H.unbindLinkedCell("F",1,0) and select(2,H.nativeShortcut("F",1))=="ACTIONBUTTON1")
linked(key("F"),1)
assert(H.unbindLinkedCell("F",1,0) and not key("F").displayAction)
assert(not env.nativeWrites and H.restoreInherited("F",1)); linked(key("F"),1)
print("Passed live WoW slot links on a fresh character, modified and alternate shortcuts, page and vehicle changes in combat, settings, safe moves and replacement.")

local tile=key("F")
C_ActionBar.GetSpell=function(slot) if slot==63 then return 500 end end
C_ActionBar.IsEquippedAction=function(slot) return slot==63 end
C_ActionBar.GetProfessionQualityInfo=function(slot) if slot==63 then return {iconInventory="Tier3"} end end
env.slots[63]={kind="item",id=310}
H.paintAction(tile,{kind="native",id=63})
assert(tile.effectSpellID==500 and tile.quality:IsShown() and tile.quality.tex=="Tier3")
assert(tile.activeGlow:GetAlpha()==1 and tile.repeatFlash:GetAlpha()==0)
H.paintAction(tile,nil)
assert(not tile.quality:IsShown() and not tile.effectSpellID and tile.activeGlow:GetAlpha()==0)
print("Verified linked attack, auto-repeat, equipped item, quality and effect feedback.")
