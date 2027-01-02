-- Offline rehearsal. Simulate WoW, boot the addon's TOC and drive its own HUD.
-- lua5.1 tests/rank_demo.lua --trace mint  (tab-separated frames and inputs)
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end

local targetLevel=2
local rows,byID,byName={},{},{}
local icons={["Mark of the Wild"]="Spell_Nature_Regeneration",Thorns="Spell_Nature_Thorns"}
local keyboard={}
local function bind(key,id)
    keyboard[key]={[1]={kind="spell",id=id}}
end
local function learn(name,id,rank,level,cost)
    local row={itemType=Enum.SpellBookItemType.Spell,spellID=id,name=name,
        subName="Rank "..rank,level=level,cost=cost}
    rows[#rows+1]=row
    byID[id],byName[name.."("..row.subName..")"]=row,id
end
learn("Mark of the Wild",1126,1,1,20)
learn("Mark of the Wild",5232,2,10,50)
learn("Mark of the Wild",6756,3,20,100)
learn("Mark of the Wild",5234,4,30,160)
learn("Thorns",467,1)
learn("Thorns",782,2)
bind("V",5234)
bind("B",782)
-- A fictional loadout. Keep the movement cluster free and let CB lay out
-- the neighboring spells. Native art is identified separately by icon name.
local function neighbor(key,id,name,icon)
    icons[name]=icon
    learn(name,id,1)
    bind(key,id)
end
neighbor("1",774,"Rejuvenation","Spell_Nature_Rejuvenation")
neighbor("2",5185,"Healing Touch","Spell_Nature_HealingTouch")
neighbor("3",8936,"Regrowth","Spell_Nature_ResistNature")
neighbor("4",8921,"Moonfire","Spell_Nature_StarFall")
neighbor("Q",5176,"Wrath","Spell_Nature_AbolishMagic")
neighbor("E",339,"Entangling Roots","Spell_Nature_StrangleVines")
neighbor("F",770,"Faerie Fire","Spell_Nature_FaerieFire")
neighbor("C",2782,"Remove Curse","Spell_Holy_RemoveCurse")
MANA="Mana"
function C_SpellBook.GetSpellBookSkillLineInfo() return {name="Druid",itemIndexOffset=0,numSpellBookItems=#rows} end
function C_SpellBook.GetSpellBookItemInfo(i) return rows[i] end
function C_SpellBook.IsSpellKnown(id) return byID[id]~=nil end
function C_Spell.GetSpellName(id) return byID[id] and byID[id].name end
function C_Spell.GetSpellSubtext(id) return byID[id] and byID[id].subName end
function C_Spell.GetSpellIDForSpellIdentifier(name) return byName[name] end
function C_Spell.GetSpellTexture(id)
    if byID[id] then return "Interface\\Icons\\"..assert(icons[byID[id].name]) end
end
function C_Spell.GetSpellLevelLearned(id) return byID[id] and byID[id].level end
function C_Spell.GetSpellPowerCost(id)
    if byID[id] and byID[id].cost then return {{name="MANA",cost=byID[id].cost}} end
end
function C_Spell.GetSpellDisplayCount() return "" end
function C_Spell.IsSpellUsable() return true,false end
function C_Spell.IsSpellInRange() return true end
function C_Spell.GetSpellInfo() return {maxRange=40} end
function C_Spell.IsSpellHelpful() return true end
function C_Spell.IsSpellHarmful() return false end
function UnitIsPlayer(unit) return unit=="target" end
function UnitCanAssist(source,unit) return source=="player" and unit=="target" end
function UnitLevel() return targetLevel end

ChocolateBarsCharacterDB={assignments={keyboard=keyboard}}
ChocolateBarsDB={layout="left",barArtwork="wrapped",wrapSide="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local flavor=arg[2] or "mint"
H.selectTheme(flavor)
assert(H.apply())
local function tile(key) return assert(H.hudAnchor(key,1)) end

local snapshot,emit=dofile("scripts/film_hud.lua")(env,H,arg[1]=="--trace")
local view=tile("V").widget
local mark=H.ui.media.."RankMarks"
assert(view==tile("B").widget and not H.arranging and view.wrapped)
assert(H.flavorValue(view.settings,1)==flavor and view.arrange.icon:IsVisible())

local lines={}
local setOwner,add=GameTooltip.SetOwner,GameTooltip.AddLine
function GameTooltip:SetOwner(...)
    lines={}
    setOwner(self,...)
end
function GameTooltip:AddLine(text,...)
    lines[#lines+1]=text
    add(self,text,...)
end

local function sample(name)
    local b=tile("V")
    snapshot(name,view,H.openRankPanel())
    emit("target",targetLevel)
    if GameTooltip:IsShown() then
        emit("tooltip",GameTooltip:GetOwner().index,GameTooltip.tooltipSpell or "")
        for _,line in ipairs(lines) do emit("line",line) end
    end
    -- Check the persistent action, live action, secure binding and actual
    -- badge coordinates together. A tooltip alone cannot prove a pin worked.
    local a=H.record("V")[1]
    assert(a.id==b.displaySpellID and H.live.records.V[1].id==a.id)
    assert(env.overrides.V.target.attrs["*spell1"]==b.attrs.spell1)
    assert(b.rankMark:IsVisible() and b.rankMark.tex==mark)
    local uv=b.rankMark.texCoord
    local r=byID[a.id]
    assert(uv[1]==(tonumber(r.subName:match("%d+"))-1)/8 and uv[3]==(a.id==5234 and .5 or 0))
    local palette=H.ui.paletteFor(b)
    local ink=a.id==5234 and palette.rankMaxInk or palette.rankInk
    for i=1,3 do assert(ink[i]==b.rankMark.tint[i]) end
    if a.pinnedRank then assert(b.attrs.spell1==a.id)
    else assert(b.attrs.spell1==r.name.."("..r.subName..")") end
    emit("binding","V",b.attrs.spell1,a.pinnedRank and "pinned" or "auto")
end

local function hover(control)
    control.mouseOver=true
    control.scripts.OnEnter(control)
end
local function leave(control)
    control.mouseOver=false
    control.scripts.OnLeave(control)
end

local function open(key)
    local b=tile(key)
    hover(b)
    local launcher=assert(b.attrs.clickbutton2)
    emit("click",b.index,"RightButton")
    launcher:flyoutPre("RightButton",false)
    leave(b)
    local panel=assert(H.openRankPanel())
    assert(panel.anchor==b and panel.point[2]==b and panel:GetFrameStrata()=="DIALOG")
    assert(panel.icon.tex==b.icon.tex and panel.title:GetText()==byID[b.displaySpellID].name)
    for _,row in ipairs(panel.cells) do
        assert(row.star:IsShown()==(row.spellID==b.displaySpellID))
        assert(row.label:GetText():find(mark,1,true))
        if byID[row.spellID].cost then assert(row.cost:GetText()==byID[row.spellID].cost.." Mana") end
    end
    return panel
end

local function choose(button)
    local menu=open("V")
    sample("menu-"..button)
    assert(menu.note:GetText():find("Level 2 target · Try Rank ",1,true))
    assert(menu.note:GetText():find(":64:128:0:64:",1,true))
    local row=menu.cells[3]
    assert(row.spellID==5232 and row.attrs["*spell1"]==5232 and row.attrs["*type1"]=="spell")
    for i,c in ipairs(H.ui.paletteFor(tile("V")).selected) do assert(row.back.color[i]==c) end
    hover(row)
    assert(GameTooltip:GetOwner()==row and GameTooltip.tooltipSpell==5232)
    assert(table.concat(lines):find("Left-click to cast once.",1,true))
    assert(table.concat(lines):find("Right-click to pin this rank.",1,true))
    sample("hover-"..button)
    emit("click",row.index,button)
    local route,message=row:flyoutPre(button,false)
    if button=="LeftButton" then emit("spell",row:GetAttribute("*spell1")) end
    row.scripts.OnClick(row,button,false)
    row:flyoutPost(route,false,message)
    leave(row)
    assert(not GameTooltip:IsShown())
    assert(not menu:IsShown() and not H.openRankPanel())
    assert((not not message)==(button=="LeftButton"))
end

local function keyState(down)
    emit("input","V",down and "down" or "up")
    env.downKeys.V=down
    env.now=(env.now or 0)+1/30
    for _,frame in ipairs(env.frames) do
        if frame.scripts.OnUpdate and frame:IsVisible() then frame.scripts.OnUpdate(frame,1/30) end
    end
    local b=tile("V")
    assert(b.depressed==down and b.pressedCap:IsVisible()==down)
    assert(b.pressedCap.tex==H.ui.media..H.ui.paletteFor(b).artwork.."Pieces.blp")
end

local function wheel(name,delta,id)
    local b=tile("V")
    hover(b)
    assert(b.face.wheelEnabled)
    b.face.scripts.OnMouseWheel(b.face,delta)
    assert(tile("V").displaySpellID==id and GameTooltip.tooltipSpell==id)
    assert((not not H.record("V")[1].pinnedRank)==(id~=5234))
    emit("wheel",delta)
    sample(name)
    leave(b)
end

sample("ready")
keyState(true); sample("max-press"); keyState(false)
choose("LeftButton")
assert(tile("V").displaySpellID==5234)
sample("cast-once")
choose("RightButton")
assert(H.record("V")[1].pinnedRank and tile("V").displaySpellID==5232)
sample("pinned")
keyState(true); sample("pinned-press"); keyState(false)
env.event("PLAYER_TARGET_CHANGED")
keyState(true); sample("second-press"); keyState(false)
targetLevel=14
env.event("PLAYER_TARGET_CHANGED")
assert(tile("V").displaySpellID==5232)
wheel("level-14",1,6756)
keyState(true); sample("rank-three-press"); keyState(false)
targetLevel=2
env.event("PLAYER_TARGET_CHANGED")
wheel("level-2",-1,5232)
keyState(true); sample("rank-two-press"); keyState(false)
wheel("back-to-three",1,6756)
wheel("back-to-four",1,5234)
assert(H.db.autoUpgradeRanks)
assert(open("V").cells[1].star:IsShown())
sample("gold")
emit("click",tile("V").index,"RightButton")
tile("V").attrs.clickbutton2:flyoutPre("RightButton",false)
assert(not H.openRankPanel())
assert(open("B").title:GetText()=="Thorns")
sample("thorns")
if arg[1]~="--trace" then print("Verified release demo controls, menu, tooltips, bindings and HUD assets.") end
