local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end

local roar,heal="Demoralizing Roar","Healing Touch"
local bear=5487
local names={[99]=roar,[1735]=roar,[9490]=roar,[5185]=heal,[5186]=heal,[9888]=heal,
    [9100]="Gadget",[9101]="Gadget",[9200]="Unlearned spell",[9300]=roar,[9400]=roar,[9500]=roar,
    [bear]="Bear Form"}
local ranks={[99]="Rank 1",[1735]="Rank 2",[9490]="Rank 3",[5185]="Rank 1",[5186]="Rank 2",
    [9888]="Rank 10",[9100]="Mode 1",[9101]="Mode 2",[9200]="Rank 1",[9300]="Rank 7",
    [9400]="Rank 8",[9500]="Rank 9"}
local rows,known,requested={},{},{}
local function entry(id,kind,passive,offSpec)
    return {itemType=kind or Enum.SpellBookItemType.Spell,spellID=id,name=names[id],
        subName=ranks[id],isPassive=passive,isOffSpec=offSpec}
end
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo() return 3411,env.stanceSlot==1,true,bear end
C_Spell.GetSpellName=function(id) return names[id] or "Other spell" end
C_Spell.GetSpellSubtext=function(id) return ranks[id] end
C_Spell.GetSpellIDForSpellIdentifier=function(name)
    for id,rank in pairs(ranks) do
        if known[id] and names[id].."("..rank..")"==name then return id end
    end
end
C_SpellBook.GetSpellBookSkillLineInfo=function() return {name="Druid",itemIndexOffset=0,numSpellBookItems=#rows} end
C_SpellBook.GetSpellBookItemInfo=function(i,bank)
    assert(bank==Enum.SpellBookSpellBank.Player)
    return rows[i]
end
C_SpellBook.IsSpellKnown=function(id,bank) assert(bank==Enum.SpellBookSpellBank.Player); return known[id] or false end
C_Spell.IsSpellDataCached=function(id) return ranks[id]~=nil end
C_Spell.RequestLoadSpellData=function(id) requested[id]=(requested[id] or 0)+1 end
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id} end
local function spell(id) return {kind="spell",id=id} end

-- Existing mappings with a retired rank, a deliberate downrank and a stance override.
HandCasterCharacterDB={assignments={keyboard={
    F={[1]=spell(99),[2]=spell(5185),stances={[bear]=spell(5185)}},
    R={[1]=spell(9100)},T={[1]=spell(9200)},G={[1]={kind="macro",id="Heal"}},
}}}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local function tile() return assert(H.hudAnchor("F",1)) end
local function live(id,layer) return H.live.records[id][layer].id end
assert(H.db.autoUpgradeRanks and live("F",1)==99) -- book not populated yet
rows={entry(5186),entry(1735),entry(5185),entry(9101),entry(9300,99),entry(9400,nil,true),entry(9500,nil,false,true)}
known={[1735]=true,[5185]=true,[5186]=true,[9101]=true,[9300]=true,[9400]=true,[9500]=true}
env.event("SPELLS_CHANGED")
assert(live("F",1)==1735 and live("F",2)==5186 and H.live.records.F.stances[bear].id==5186)
assert(live("R",1)==9100 and live("T",1)==9200 and live("G",1)=="Heal")
assert(tile().assignedSpellID==1735 and H.keySpellSubtext(tile())=="Rank 2")
assert(tile().attrs.spell1==roar.."(Rank 2)" and env.overrides.F.target.attrs["*spell1"]==tile().attrs.spell1)
tile().scripts.OnEnter(tile()); assert(GameTooltip.tooltipSpell==1735)
tile().scripts.OnLeave(tile())

H.openEditor("F",1)
local E=H.editor
E.globalTab.scripts.OnClick(E.globalTab); E.sectionButtons.actions.scripts.OnClick(E.sectionButtons.actions)
assert(E.rankUpgrade:IsVisible())
E.rankUpgrade.scripts.OnClick(E.rankUpgrade)
assert(not H.db.autoUpgradeRanks and live("F",1)==1735 and live("F",2)==5185)
assert(H.live.records.F.stances[bear].id==5185 and H.record("F").stances[bear].id==5185)
assert(env.overrides["SHIFT-F"].target.attrs["*spell1"]==heal.."(Rank 1)")
-- A stale/unlearned exact row cannot keep a retired rank alive.
rows[#rows+1]=entry(99)
env.event("SPELLS_CHANGED"); assert(live("F",1)==1735)
rows[#rows+1]=entry(9888); known[9888]=true
env.event("LEARNED_SPELL_IN_SKILL_LINE",9888,1,false)
assert(live("F",2)==5185)
E.rankUpgrade.scripts.OnClick(E.rankUpgrade)
assert(live("F",2)==9888 and H.live.records.F.stances[bear].id==9888)

-- Drag the effective rank, retaining the original selection on the destination.
H.startAbilityDrag(tile())
assert(H.isDraggingAbility() and env.cursor[4]==1735)
assert(H.dropAbilityOn(H.hudAnchor("V",1),1))
assert(H.record("V")[1].id==99 and live("V",1)==1735)
assert(H.placeAbility("V",1,spell(5185),0,false))
assert(H.isDraggingAbility() and env.cursor[4]==1735)
assert(H.receiveCursor("F",1,0)); assert(H.record("F")[1].id==99 and live("F",1)==1735)
assert(not H.isDraggingAbility())

-- Numeric ranks in a translated client, arriving late and learned in combat.
for _,id in ipairs({99,1735,9490}) do ranks[id]=ranks[id]:gsub("Rank (%d+)","%1 레벨") end
ranks[99]=nil
rows={entry(5185),entry(9888),entry(1735)}
env.event("SPELLS_CHANGED")
assert(live("F",1)==99 and requested[99]==1)
ranks[99]="1 레벨"; env.event("SPELL_DATA_LOAD_RESULT",99,true)
assert(live("F",1)==1735)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
known[1735],known[9490]=nil,true
rows[3]=entry(9490)
env.event("SPELLS_CHANGED")
assert(H.pending and live("F",1)==1735 and tile().assignedSpellID==1735)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(live("F",1)==9490 and env.overrides.F.target.attrs["*spell1"]==roar.."(3 레벨)")
-- Spell text can finish loading after the underlying spell data is cached.
ranks[99]=nil
C_Spell.IsSpellDataCached=function() return true end
env.event("SPELLS_CHANGED"); assert(live("F",1)==99)
ranks[99]="1 레벨"; env.event("SPELL_TEXT_UPDATE")
assert(live("F",1)==9490 and tile().assignedSpellID==9490)

-- Restoring the opt-out on an existing account still repairs the unavailable spell.
E.rankUpgrade.scripts.OnClick(E.rankUpgrade)
assert(not H.db.autoUpgradeRanks and live("V",1)==5185 and live("F",1)==9490)
local account=H.openDB(H.db,H.char); assert(account.autoUpgradeRanks==false)
print("Passed retired and optional spell ranks, secure bindings, stance overrides, tooltips, swaps, localized ranks, late spell data and combat deferral.")
