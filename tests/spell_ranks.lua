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
ChocolateBarsCharacterDB={assignments={keyboard={
    F={[1]=spell(99),[2]=spell(5185),stances={[bear]=spell(5185)}},
    R={[1]=spell(9100)},T={[1]=spell(9200)},G={[1]={kind="macro",id="Heal"}},
}}}
local dormant={ [1]=spell(5185),underMovement=spell(5185),
    layerStances={[8]={[bear]=spell(5185),[9999]=false}} }
ChocolateBarsCharacterDB.scopes={["spec:2:config:3"]={mouse={M1=dormant}}}
local oldSpell=dormant[1]
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local function tile() return assert(H.hudAnchor("F",1)) end
local function live(id,layer) return H.live.records[id][layer].id end
assert(H.db.autoUpgradeRanks and live("F",1)==99) -- book not populated yet
rows={entry(5186),entry(1735),entry(5185),entry(9101),entry(9300,99),entry(9400,nil,true),entry(9500,nil,false,true)}
known={[1735]=true,[5185]=true,[5186]=true,[9101]=true,[9300]=true,[9400]=true,[9500]=true}
env.event("SPELLS_CHANGED")
assert(live("F",1)==1735 and live("F",2)==5186 and H.live.records.F.stances[bear].id==5186)
assert(H.record("F")[1].id==1735 and H.record("F")[2].id==5186)
assert(dormant[1].id==5186 and dormant.underMovement.id==5186 and dormant.layerStances[8][bear].id==5186)
assert(dormant.layerStances[8][9999]==false and oldSpell.id==5185)
assert(dormant[1]~=dormant.underMovement and dormant[1]~=H.record("F")[2])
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
-- Turning off upgrades freezes all saved ranks. Downrank just one key.
assert(not H.db.autoUpgradeRanks and live("F",1)==1735 and live("F",2)==5186)
assert(H.live.records.F.stances[bear].id==5186 and H.record("F").stances[bear].id==5186)
assert(env.overrides["SHIFT-F"].target.attrs["*spell1"]==heal.."(Rank 2)")
assert(H.assignAbility("F",2,spell(5185),0))
assert(H.record("F")[2].id==5185 and live("F",2)==5185)
assert(H.record("F").stances[bear].id==5186 and dormant[1].id==5186)
assert(env.overrides["SHIFT-F"].target.attrs["*spell1"]==heal.."(Rank 1)")
-- A stale/unlearned exact row cannot keep a retired rank alive.
rows[#rows+1]=entry(99)
assert(H.assignAbility("F",1,spell(99),0))
env.event("SPELLS_CHANGED"); assert(live("F",1)==1735 and H.record("F")[1].id==99)
rows[#rows+1]=entry(9888); known[9888]=true
env.event("LEARNED_SPELL_IN_SKILL_LINE",9888,1,false)
assert(live("F",2)==5185)
E.rankUpgrade.scripts.OnClick(E.rankUpgrade)
assert(live("F",2)==9888 and H.live.records.F.stances[bear].id==9888)

assert(H.record("F")[2].id==9888 and H.record("F")[1].id==1735 and dormant[1].id==9888)
-- Drag and swap the upgraded spell itself.
H.startAbilityDrag(tile())
assert(H.isDraggingAbility() and env.cursor[4]==1735)
assert(H.dropAbilityOn(H.hudAnchor("V",1),1))
assert(H.record("V")[1].id==1735 and live("V",1)==1735)
assert(H.placeAbility("V",1,spell(5185),0,false))
assert(H.isDraggingAbility() and env.cursor[4]==1735)
assert(H.receiveCursor("F",1,0)); assert(H.record("F")[1].id==1735 and live("F",1)==1735)
assert(H.record("V")[1].id==9888)
assert(not H.isDraggingAbility())

-- Numeric ranks in a translated client, arriving late and learned in combat.
for _,id in ipairs({99,1735,9490}) do ranks[id]=ranks[id]:gsub("Rank (%d+)","%1 레벨") end
ranks[99]=nil
rows={entry(5185),entry(9888),entry(1735)}
assert(H.put("F",1,spell(99)))
env.event("SPELLS_CHANGED")
assert(live("F",1)==99 and requested[99]==1)
ranks[99]="1 레벨"; env.event("SPELL_DATA_LOAD_RESULT",99,true)
assert(live("F",1)==1735 and H.record("F")[1].id==1735)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
known[1735],known[9490]=nil,true
rows[3]=entry(9490)
env.event("SPELLS_CHANGED")
assert(H.pending and live("F",1)==1735 and tile().assignedSpellID==1735 and H.record("F")[1].id==1735)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(live("F",1)==9490 and env.overrides.F.target.attrs["*spell1"]==roar.."(3 레벨)")
assert(H.record("F")[1].id==9490)
-- Spell text can finish loading after the underlying spell data is cached.
ranks[99]=nil
C_Spell.IsSpellDataCached=function() return true end
assert(H.put("F",1,spell(99)))
env.event("SPELLS_CHANGED"); assert(live("F",1)==99)
ranks[99]="1 레벨"; env.event("SPELL_TEXT_UPDATE")
assert(live("F",1)==9490 and tile().assignedSpellID==9490)

-- A routine route rebuild leaves saved cells alone. Opting out survives reload.
assert(H.record("F")[1].id==9490)
local visit=H.forEachSavedAction
H.forEachSavedAction=function() error("unexpected saved mapping scan") end
assert(H.apply())
H.forEachSavedAction=visit
E.rankUpgrade.scripts.OnClick(E.rankUpgrade)
assert(not H.db.autoUpgradeRanks and live("V",1)==9888 and live("F",1)==9490)
assert(H.assignAbility("F",2,spell(5185),0))
local account=H.openDB(CopyTable(H.db),CopyTable(H.char)); assert(account.autoUpgradeRanks==false)
assert(H.apply())
assert(H.record("F")[2].id==5185 and live("F",2)==5185)
assert(H.record("V")[1].id==9888 and live("V",1)==9888)
assert(H.record("F").stances[bear].id==9888 and H.record("F")[1].id==9490)
-- Enabling in combat must not rewrite either snapshot until secure setup can run.
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
H.setPreference("autoUpgradeRanks",true)
H.changed()
assert(H.pending and live("F",2)==5185 and H.record("F")[2].id==5185)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(live("F",2)==9888 and H.record("F")[2].id==9888)
-- An unavailable HUD should not rewrite saved ranks before being enabled.
H.db.enabled=false
assert(H.put("F",2,spell(5185)))
assert(H.apply() and H.record("F")[2].id==5185)
H.db.enabled=true
assert(H.apply() and H.record("F")[2].id==9888)
print("Passed persistent upgrades, deliberate downranking, reload, secure bindings, stance overrides, drag swaps, delayed data and combat deferral.")

-- Two different keys, one shared panel. Only exact player-book ranks count,
-- and scrolling crosses holes in the learned ranks without wrapping.
local function healKey() return assert(H.hudAnchor("V",1)) end
local function wheel(delta)
    local b=healKey()
    b.scripts.OnEnter(b)
    assert(b.face.wheelEnabled and b.rankMark:IsShown())
    b.face.scripts.OnMouseWheel(b.face,delta)
    b.scripts.OnLeave(b)
    assert(not b.face.wheelEnabled)
end
local function checkRank(id,level,pinned)
    local a=H.record("V")[1]
    assert(a.id==id and a.pinnedRank==pinned and live("V",1)==id)
    local b=healKey()
    local cell=level-1+(level==10 and 32 or 0)
    assert(b.displayAction.id==id and b.rankMark.texCoord[1]==cell%8/8 and b.rankMark.texCoord[3]==math.floor(cell/8)/8)
    local p=H.ui.paletteFor(b)
    local ink=level==10 and p.rankMaxInk or p.rankInk
    assert(b.rankMark.tint[1]==ink[1] and b.rankMark.tint[2]==ink[2])
    if pinned then assert(b.attrs.spell1==id and env.overrides.V.target.attrs["*spell1"]==id) end
end
local function toggle()
    local launcher=assert(healKey().attrs.clickbutton2)
    launcher:flyoutPre("RightButton",false)
    return launcher:GetFrameRef("panel")
end
assert(not tile().attrs.clickbutton2 and not tile().rankMark:IsShown())
assert(not env.overrides.V.target.attrs["*clickbutton2"])
checkRank(9888,10)
wheel(-1); checkRank(5185,1,true)
wheel(-1); checkRank(5185,1,true)
assert(live("F",2)==9888)
H.openDB(CopyTable(H.db),CopyTable(H.char)); assert(H.apply())
checkRank(5185,1,true)
table.insert(rows,entry(5186)); env.event("SPELLS_CHANGED")
checkRank(5185,1,true)
wheel(1); checkRank(5186,2,true)
wheel(1); checkRank(9888,10)
wheel(1); checkRank(9888,10)
MANA="Mana"
C_Spell.GetSpellPowerCost=function(id)
    if id==5186 then error("no data") end
    return {{name="MANA",cost=999,requiredAuraID=5,hasRequiredAura=false},{name="MANA",cost=id==5185 and 30 or 120}}
end
-- A top-row menu clears the wrapper including the keyboard gutter. Keep
-- the same panel and switch its destination when opening from another key.
assert(H.assignAbility("1",1,spell(9888),0))
local topKey=assert(H.hudAnchor("1",1))
assert(topKey.attrs["cb-flyout-inset"]==topKey.widget.deviceLive.headroom+topKey.key.y*topKey.units)
local topLaunch=assert(topKey.attrs.clickbutton2)
topLaunch:flyoutPre("RightButton",false)
local topPanel=topLaunch:GetFrameRef("panel")
assert(topPanel.point[5]==topKey.attrs["cb-flyout-inset"]+2 and topPanel.source.key=="1")
local p=toggle()
assert(p==topPanel and p.point[5]==2 and p.source.key=="V")
assert(not healKey().attrs.clickbutton3 and not healKey().attrs.type3)
assert(p:GetParent()==UIParent and p:GetFrameStrata()=="DIALOG" and p.mouseEnabled)
assert(p.anchor==healKey() and p.point[2]==healKey() and p:GetEffectiveScale()==healKey():GetEffectiveScale())
local high,mid,low=unpack(p.cells)
assert(p:IsVisible() and high.star:IsShown() and not low.star:IsShown())
assert(high.label:GetText():find("RankMarks:18:18:0:0:512:512:64:128:320:384:",1,true))
-- Number-first native labels must keep their suffix, even without a level guide.
do
    local capture=GameTooltip.AddLine
    local result
    function GameTooltip:AddLine(text) result=text end
    assert(H.rankTooltip({{id=9888,level=10,label="10 레벨"},ids={[9888]=1}},9888,healKey()))
    assert(result:match("^|T.-RankMarks:.-|t 레벨$"))
    GameTooltip.AddLine=capture
end
assert(low.spellID==5185 and low.attrs["*spell1"]==5185 and high.spellID==9888)
assert(low.cost:GetText()=="30 Mana" and mid.cost:GetText()=="" and high.cost:GetText()=="120 Mana")
low.scripts.OnEnter(low); assert(GameTooltip.tooltipSpell==5185)
low.scripts.OnClick(low,"RightButton",false); checkRank(5185,1,true)
assert(not p:IsShown())
toggle(); assert(low.star:IsShown())
low.scripts.OnClick(low,"RightButton",false); checkRank(9888,10)
toggle()
assert(toggle()==p and not p:IsShown() and not p.anchor and not p.source and not H.openRankPanel())
checkRank(9888,10)
-- A panel hidden outside the click handler must reopen on the first click.
toggle(); p:Hide()
assert(toggle()==p and p:IsShown() and p.anchor==healKey())
H.closeFlyouts()
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
toggle(); assert(p:IsVisible())
low.scripts.OnClick(low,"RightButton",false)
low.scripts.OnDragStart(low)
healKey().face.scripts.OnMouseWheel(healKey().face,-1)
assert(not H.isDraggingAbility() and not H.pending)
checkRank(9888,10)
local button,message=low:flyoutPre("LeftButton",false)
low:flyoutPost(button,false,message); assert(not p:IsShown())
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
toggle(); low.scripts.OnDragStart(low)
assert(not p:IsShown() and H.isDraggingAbility() and env.cursor[4]==5185)
assert(H.dropAbilityOn(H.hudAnchor("R",1),1))
assert(H.record("R")[1].id==5185 and H.record("R")[1].pinnedRank)
H.cancelAbilityDrag()
checkRank(9888,10)
H.setArranging(true)
healKey().face.scripts.OnMouseWheel(healKey().face,-1)
checkRank(9888,10)
H.setArranging(false)
-- A different rank in a stance must not overwrite the ordinary mapping.
env.stanceSlot=1; env.event("UPDATE_SHAPESHIFT_FORM")
local bearKey=tile()
bearKey.face.scripts.OnMouseWheel(bearKey.face,-1)
assert(H.record("F").stances[bear].id==5186 and H.record("F").stances[bear].pinnedRank)
assert(H.record("F")[1].id==9490 and H.record("F")[2].id==9888)
env.stanceSlot=0; env.event("UPDATE_SHAPESHIFT_FORM")
H.setPreference("autoUpgradeRanks",false); H.changed()
wheel(-1); checkRank(5186,2,true)
toggle(); mid.scripts.OnClick(mid,"RightButton",false); checkRank(5186,2)
wheel(1); checkRank(9888,10)
assert(H.db.autoUpgradeRanks==false)
toggle()
assert(H.assignAbility("V",1,spell(9490),0))
assert(not p:IsVisible() and not healKey().attrs.clickbutton2 and not healKey().rankMark:IsShown())
low.scripts.OnClick(low,"RightButton",false)
assert(live("V",1)==9490)
print("Passed rank seals, wheel steps, secure flyouts, cost availability, pinning, copying, stances, persistence and combat guards.")

-- Synthetic trainer levels. Two early ranks can share a lower bound.
-- Recommendations are visual only, independent of the mapped rank.
local learn={[1126]=1,[5232]=10,[6756]=20,[5234]=30}
for i,id in ipairs({1126,5232,6756,5234}) do
    names[id],ranks[id],known[id]="Mark of the Wild","Rank "..i,true
    rows[#rows+1]=entry(id)
end
local targetLevel,helpful,selfOnly=14,true,false
C_Spell.GetSpellLevelLearned=function(id) return learn[id] end
C_Spell.IsSpellHelpful=function(id) return helpful end
C_Spell.IsSpellHarmful=function(id) return false end
C_Spell.IsSelfBuff=function(id) return selfOnly end
C_Spell.GetSpellInfo=function(id) return {maxRange=40} end
function UnitIsPlayer(unit) return unit=="target" end
function UnitCanAssist(source,unit) return source=="player" and unit=="target" end
function UnitLevel(unit) assert(unit=="target"); return targetLevel end
H.setPreference("autoUpgradeRanks",true)
env.event("SPELLS_CHANGED")
assert(H.assignAbility("V",1,spell(1126),0))
healKey().scripts.OnEnter(healKey())
assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==healKey())
local mark=toggle()
assert(not GameTooltip:IsShown())
healKey().scripts.OnLeave(healKey())
local fourth,third,second,first=unpack(mark.cells)
assert(fourth.star:IsShown() and not third.star:IsShown())
-- Assert the actual atlas crop and byte tint, including the separate gold half.
local function badge(n)
    local p=H.ui.paletteFor(healKey())
    local ink=n==4 and p.rankMaxInk or p.rankInk
    local x,y=(n-1)*64,n==4 and 256 or 0
    return "Rank |T"..H.ui.media.."RankMarks:18:18:0:0:512:512:"..x..":"..(x+64)..":"..y..":"..(y+64)..":"
        ..math.floor(ink[1]*255+.5)..":"..math.floor(ink[2]*255+.5)..":"..math.floor(ink[3]*255+.5).."|t"
end
assert(mark.note:GetText()=="Level 14 target · Try "..badge(3))
assert(third.label:GetText()==badge(3).." (~Lv 10–19)" and fourth.label:GetText()==badge(4).." (~Lv 20+)")
assert(second.label:GetText()==badge(2).." (~Lv 1–9)" and first.label:GetText()==badge(1).." (~Lv 1–9)")
local nativeLine=GameTooltip.AddLine
local lines={}
function GameTooltip:AddLine(text,...) lines[text]=true; nativeLine(self,text,...) end
third.scripts.OnEnter(third)
assert(lines[badge(3).." (~Lv 10–19)"] and GameTooltip.tooltipSpell==6756)
third.scripts.OnLeave(third)
toggle()
healKey().scripts.OnEnter(healKey())
assert(lines[badge(4).." (~Lv 20+)"] and healKey().face.wheelEnabled)
assert(lines[H.keyIndicatorText(healKey())] and H.keyIndicatorText(healKey()):find("Right-click to choose a rank",1,true))
assert(not lines["Drop an action here. Right-click to edit."])
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not healKey().face.wheelEnabled)
healKey().scripts.OnLeave(healKey())
toggle()
for _,test in ipairs({{1,2},{9,2},{10,3},{19,3},{20,4},{60,4}}) do
    targetLevel=test[1]; env.event("PLAYER_TARGET_CHANGED")
    assert(mark.note:GetText()=="Level "..targetLevel.." target · Try "..badge(test[2]))
    assert(fourth.star:IsShown() and H.record("V")[1].id==5234 and healKey().attrs.spell1=="Mark of the Wild(Rank 4)")
end
targetLevel=C_Item.GetItemCount(71) -- secret
env.event("PLAYER_TARGET_CHANGED")
assert(mark.note:GetText()=="Suggested target levels (estimated)")
helpful=false; env.event("LEVEL_LINKED_LEVEL_CHANGED")
assert(third.label:GetText()==badge(3))
helpful=true; selfOnly=true; env.event("PARTY_SYNC_STATE_CHANGED")
assert(third.label:GetText()==badge(3))
selfOnly=false; learn[5232]=0; env.event("PARTY_SYNC_STATE_CHANGED")
assert(third.label:GetText()==badge(3))
learn[5232]=10; env.event("PARTY_SYNC_STATE_CHANGED")
assert(third.label:GetText()==badge(3).." (~Lv 10–19)")
local function match(a,b) for k=1,3 do assert(a[k]==b[k]) end end
local bar=healKey().widget.settings
for _,palette in ipairs(H.ui.themeOrder) do
    H.setFlavor(bar,1,palette.id)
    match(healKey().rankMark.tint,palette.rankMaxInk)
    match(mark.body.color,palette.deep)
    assert(fourth.label:GetText()==badge(4).." (~Lv 20+)" and third.label:GetText()==badge(3).." (~Lv 10–19)")
end
toggle()
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
wheel(-1)
for _,palette in ipairs(H.ui.themeOrder) do
    H.setFlavor(bar,1,palette.id)
    match(healKey().rankMark.tint,palette.rankInk)
end
H.setFlavor(bar,1,nil)
-- Releasing a modifier with the panel open leaves the original destination intact.
assert(H.assignAbility("V",2,spell(1126),0))
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
local shift=healKey().attrs["shift-clickbutton2"]
shift:flyoutPre("RightButton",false)
assert(mark.source.layer==2)
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
second.scripts.OnClick(second,"RightButton",false)
assert(H.record("V")[2].id==5232 and H.record("V")[2].pinnedRank and H.record("V")[1].id==6756)
print("Verified estimated target bands and recommendations, secret data, combat-safe targeting, modifier ownership and both seal colors in "..#H.ui.themeOrder.." flavors.")

-- A display-only preference never rebuilds bindings or cancels the flyout.
H.openEditor("V",1)
E.globalTab.scripts.OnClick(E.globalTab); E.sectionButtons.actions.scripts.OnClick(E.sectionButtons.actions)
assert(E.rankBadges:IsVisible() and H.db.showRankBadges)
targetLevel=14
healKey().scripts.OnEnter(healKey())
assert(lines["Level 14 target · Try "..badge(3)])
toggle()
local snapshot,route=H.live,env.overrides.V.target
env.combat=true
E.rankBadges.scripts.OnClick(E.rankBadges)
assert(not H.db.showRankBadges and not healKey().rankMark:IsShown())
assert(third.label:GetText()=="Rank 3 (~Lv 10–19)" and mark.note:GetText()=="Level 14 target · Try Rank 3")
wipe(lines); third.scripts.OnEnter(third)
assert(lines["Rank 3 (~Lv 10–19)"] and lines["Level 14 target · Try Rank 3"])
third.scripts.OnLeave(third)
assert(mark:IsShown() and H.live==snapshot and env.overrides.V.target==route and not H.pending)
env.combat=false
H.openDB(CopyTable(H.db),CopyTable(H.char)); assert(H.apply())
assert(not H.db.showRankBadges and not healKey().rankMark:IsShown())
healKey().scripts.OnEnter(healKey()); assert(healKey().face.wheelEnabled)
healKey().face.scripts.OnMouseWheel(healKey().face,1)
assert(H.record("V")[1].id==5234 and not H.record("V")[1].pinnedRank and not healKey().rankMark:IsShown())
toggle(); assert(mark:IsShown() and fourth.star:IsShown())
E.rankBadges.scripts.OnClick(E.rankBadges)
assert(H.db.showRankBadges and healKey().rankMark:IsShown() and mark:IsShown())
print("Verified immediate badge preference in combat, persistence and independent wheel, tooltip, binding and flyout behavior.")

-- A shared base spell must not collapse the player's chosen rank. When the
-- direct level API is absent, accept only an exact spellbook slot.
toggle()
C_Spell.GetBaseSpell=function(id) return learn[id] and 1126 or id end
C_Spell.GetSpellLevelLearned=nil
C_SpellBook.FindSpellBookSlotForSpell=function(id)
    for i,row in ipairs(rows) do if row.spellID==id then return i,Enum.SpellBookSpellBank.Player end end
end
C_SpellBook.GetSpellBookItemLevelLearned=function(i) return learn[rows[i].spellID] end
env.event("SPELLS_CHANGED")
assert(healKey().attrs.spell1==5234 and healKey().displaySpellID==5234 and env.overrides.V.target.attrs["*spell1"]==5234)
toggle(); assert(third.label:GetText()==badge(3).." (~Lv 10–19)")
C_SpellBook.FindSpellBookSlotForSpell=function() return #rows,Enum.SpellBookSpellBank.Player end
env.event("LEVEL_LINKED_LEVEL_CHANGED")
assert(third.label:GetText()==badge(3))
toggle()
-- An ambiguous family never offers a wheel or a rank selector.
names[5555],ranks[5555],known[5555]=names[6756],ranks[6756],true
rows[#rows+1]=entry(5555); env.event("SPELLS_CHANGED")
assert(not H.spellRankMenu(5234) and not healKey().attrs.clickbutton2 and not healKey().rankMark:IsShown())
print("Verified shared spell bases, exact-slot fallback, unavailable levels and ambiguous ranks.")
