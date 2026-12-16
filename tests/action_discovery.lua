local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
function UpdateOnBarHighlightMarksBySpell() end
function UpdateOnBarHighlightMarksByFlyout() end
function ClearOnBarHighlightMarks() end
C_LevelLink={IsSpellLocked=function(id) return env.locked and id==810 end}
C_TransmogOutfitInfo={
    GetOutfitInfo=function(id) return {name="Outfit",icon=84,playerFacingOutfitIndex=1} end,
    IsLockedOutfit=function(id) return id==10 end,
}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; env.widgetLayout(H,false); assert(H.apply())
local function key(id) return H.hudAnchor(id,1) end
local after=C_Timer.After
local timeout
C_Timer.After=function(seconds,fn) if seconds==2 then timeout=fn else fn() end end
assert(H.placeAbility("F",1,{kind="spell",id=810}))
local f=key("F")
assert(f.discovery:IsShown() and f.justPlaced)
timeout(); assert(not f.discovery:IsShown()); C_Timer.After=after
assert(H.assignAbility("G",1,{kind="outfit",id=10}))
local g=key("G")
assert(g.outfitLock:IsShown() and H.keyIndicatorText(g):find("Outfit locked"))
env.hooks.UpdateOnBarHighlightMarksBySpell(810)
assert(f.discovery:IsShown() and not g.discovery:IsShown())
env.hooks.ClearOnBarHighlightMarks(); assert(not f.discovery:IsShown())
env.locked=true; env.event("LEVEL_LINKED_LEVEL_CHANGED")
assert(f.outfitLock:IsShown() and H.keyIndicatorText(f):find("Party Sync"))
env.locked=false; env.event("LEVEL_LINKED_LEVEL_CHANGED")
assert(not f.outfitLock:IsShown())
C_Spell.GetSpellCooldownDuration=nil; C_Spell.GetSpellChargeDuration=nil
C_Spell.GetSpellCooldown=function() return {startTime=1,duration=7,modRate=.75} end
C_Spell.GetSpellCharges=function() return {cooldownStartTime=3,cooldownDuration=10,chargeModRate=1.5} end
f.cd.SetCooldown=function(_,a,b,c) assert(a==1 and b==7 and c==.75); env.base=true end
f.recharge.SetCooldown=function(_,a,b,c) assert(a==3 and b==10 and c==1.5); env.charges=true end
H.refreshHUD(true); assert(env.base and env.charges)
C_ActionBar.GetActionTexture=function() return 441 end
C_ActionBar.IsUsableAction=function() return true,false end
C_ActionBar.IsActionInRange=function() return env.range end
C_ActionBar.IsAutoCastPetAction=function() return true end
C_ActionBar.IsEnabledAutoCastPetAction=function() return false end
env.slots[62]={kind="unknown",id=7}
assert(H.assignAbility("G",1,{kind="slot",id=62}))
assert(g.petAuto==false and not g.outfitLock:IsShown())
env.range=false; env.event("ACTION_RANGE_CHECK_UPDATE",62,false,true)
assert(g.farMark:GetAlpha()==1)
env.range=nil; env.event("ACTION_RANGE_CHECK_UPDATE",62,false,false)
assert(g.farMark:GetAlpha()==0)
env.event("ACTION_COMBAT_ACTION_RANGE_CHECK_UPDATE",62,false,true)
assert(g.farMark:GetAlpha()==1)
env.event("ACTION_COMBAT_ACTION_RANGE_CHECK_UPDATE",62,true,true)
assert(g.farMark:GetAlpha()==0)
Enum.GameRule={FlashActionButtonOnInsufficientResource=123}
C_GameRules={IsGameRuleActive=function(rule) return rule==123 end}
function IsActionLackingRequirements(id) return id==62 end
C_Timer.After=function(seconds,fn) assert(seconds==.5); timeout=fn end
H.flashMissingResource(g); assert(g.resourceFlash:IsShown()); timeout(); assert(not g.resourceFlash:IsShown())
print("Verified spellbook discovery, successful placement, lock and autocast marks, fallback cooldowns, range events and resource flash.")
