local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
HandCasterDB={layout="ansi",wrapperAnimations=false}
HandCasterCharacterDB={assignments={keyboard={["3"]={[1]={kind="spell",id=810},[3]={kind="item",id=71}}}}}
local count,usable,low,far=0,false,false,false
local queued,proc,locked,repeatSpell=false,false,false,false
local secret=C_Item.GetItemCount(71)
C_Item.GetItemCount=function() return count end
C_Item.IsUsableItem=function() return usable,low end
C_Item.GetItemSpell=function() return "Use",1071 end
C_Spell.IsSpellInRange=function() return not far end
C_Spell.IsSpellUsable=function() return true,false end
C_Spell.IsCurrentSpell=function() return queued end
C_Spell.IsAutoRepeatSpell=function() return repeatSpell end
C_Spell.GetSpellDisplayCount=function() return "" end
C_Spell.GetSpellLossOfControlCooldownInfo=function()
    return {isActive=locked,shouldReplaceNormalCooldown=locked}
end
C_SpellActivationOverlay={IsSpellOverlayed=function() return proc end}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
env.mods=2; env.event("MODIFIER_STATE_CHANGED")
local key=H.hudAnchor("3",3)
local lines,builds={},0
local setOwner,addLine=GameTooltip.SetOwner,GameTooltip.AddLine
function GameTooltip:SetOwner(...)
    lines={}; builds=builds+1; setOwner(self,...)
end
function GameTooltip:AddLine(text,...)
    lines[#lines+1]=text; addLine(self,text,...)
end
local function shows(text) return table.concat(lines,"\n"):find(text,1,true) end
key.scripts.OnEnter(key)
assert(GameTooltip.tooltipItem==71 and shows("Unavailable (slash)") and shows("No uses remaining (0)"))
for _,line in ipairs(lines) do assert(not line:match("^3%s*/")) end
local initial=builds
H.refreshRange(); assert(builds==initial)
low=true; H.refreshRange()
assert(shows("Not enough resources (drop)") and not shows("Unavailable"))
far=true; H.refreshRange()
assert(shows("Target out of range (!)") and not shows("Not enough resources"))
locked=true; H.refreshHUD(true)
assert(shows("Locked out by loss of control (padlock)") and not shows("Target out of range"))
-- Secret alpha, secret cooldown times and secret count can still be drawn by
-- the game. None may be compared or formatted to infer a tooltip label.
key.lockoutMark.GetAlpha=function() return secret end
key.cd.GetAlpha=function() return 1 end
key.cd.GetCooldownTimes=function() return secret,secret end
key.count:SetText(secret); H.refreshKeyTooltip()
assert(not shows("Locked out") and not shows("Target out of range") and not shows("No uses") and not shows("On cooldown"))
key.lockoutMark.GetAlpha=nil; key.cd.GetAlpha=nil
locked,far,low,usable=false,false,false,true
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
assert(not shows("No uses") and not shows("Queued") and not shows("Unavailable"))
queued=true; env.event("CURRENT_SPELL_CAST_CHANGED")
proc=true; env.event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",810)
assert(shows("Queued for next swing (outline)") and shows("Proc available (star)"))
repeatSpell=true; env.event("START_AUTOREPEAT_SPELL")
assert(shows("Repeating attack (double arrows)") and not shows("Queued for next swing"))
repeatSpell,queued,proc=false,false,false; env.event("CURRENT_SPELL_CAST_CHANGED")
local cvar=GetCVarBool
GetCVarBool=function(name) return name=="assistedCombatHighlight" or cvar(name) end
C_AssistedCombat={GetActionSpell=function() return 777 end,GetNextCastSpell=function() return 810 end}
H.readAssisted(); H.refreshCombatFeedback()
assert(shows("Suggested by Assisted Combat"))
C_Spell.IsActiveSpell=function() return true end
H.refreshHUD(true); assert(shows("Toggled on (check)"))
C_Spell.IsActiveSpell=function() return false end
C_AssistedCombat=nil; H.readAssisted(); H.refreshHUD(true)
env.event("UNIT_SPELLCAST_START","player","cast",810)
assert(shows("Casting")); env.event("UNIT_SPELLCAST_STOP","player","cast",810)
env.event("UNIT_SPELLCAST_EMPOWER_START","player","cast",810)
assert(shows("Empowering")); env.event("UNIT_SPELLCAST_EMPOWER_STOP","player","cast",810,true)
env.event("UNIT_SPELLCAST_CHANNEL_START","player","cast",810)
assert(shows("Channeling")); env.event("UNIT_SPELLCAST_CHANNEL_STOP","player","cast",810)
env.event("UNIT_SPELLCAST_RETICLE_TARGET","player","cast",810)
assert(shows("Choose a ground target")); env.event("UNIT_SPELLCAST_RETICLE_CLEAR","player","cast",810)
local after=C_Timer.After
local clear
C_Timer.After=function(_,fn) clear=fn end
env.event("UNIT_SPELLCAST_INTERRUPTED","player","cast",810)
assert(shows("Cast interrupted (X)")); clear(); assert(not shows("Cast interrupted"))
C_Timer.After=after
key.cd.GetCooldownTimes=function() return 0,3000 end
key.recharge.GetCooldownTimes=function() return 0,10000 end
env.now=1; H.refreshRange(); assert(shows("On cooldown") and shows("Charge recharging"))
env.now=5; H.refreshRange(); assert(not shows("On cooldown") and shows("Charge recharging"))
env.now=12; H.refreshRange(); assert(not shows("Charge recharging"))
-- An empty key doesn't retain another layer's status, and range ticks don't
-- take ownership of a tooltip that belongs to another addon or Blizzard.
local empty=H.hudAnchor("T",1); empty.scripts.OnEnter(empty)
assert(not H.keyIndicatorText(empty))
H.setKeyDepressed(empty,true); assert(shows("Key held down"))
H.setKeyDepressed(empty,false); assert(not shows("Key held down"))
GameTooltip:SetOwner(UIParent,"ANCHOR_NONE"); initial=builds
H.refreshRange(); H.refreshCombatFeedback()
assert(GameTooltip:GetOwner()==UIParent and builds==initial)
print("Verified live key tooltip indicators, overlapping marks, item counts, cooldown expiry, secret values and tooltip ownership.")
