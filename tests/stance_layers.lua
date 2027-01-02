-- Defaults follow the exact modifier chord. A form only changes the cells
-- the player edited, regardless of when that form is learned or selected.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local bear,cat=3411,3412
local forms={bear,cat}
function GetNumShapeshiftForms() return #forms end
local icons={[cat]=132115,[bear]=132276}
-- Both active stance buttons show the same cancel effect, even on login.
local cancelIcon=135735
function GetShapeshiftFormInfo(slot)
    local active=env.stanceSlot==slot
    return active and cancelIcon or icons[forms[slot]],active,true,forms[slot]
end
local texture=C_Spell.GetSpellTexture
local missingTexture
C_Spell.GetSpellTexture=function(id)
    if not icons[id] then return texture(id) end
    if id==missingTexture then return end
    local active=forms[env.stanceSlot]==id
    return active and cancelIcon or icons[id],icons[id],active and cancelIcon or nil
end
local name=C_Spell.GetSpellName
C_Spell.GetSpellName=function(id) return id==cat and "Cat Form" or id==bear and "Bear Form" or name(id) end
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id} end
env.movementBindings={MOVEFORWARD={"W"},TOGGLEBACKPACK={"SHIFT-B"},TOGGLEWORLDMAP={"M"}}
env.bindingLabels={TOGGLEBACKPACK="Backpack",TOGGLEWORLDMAP="World map"}
local function spell(id) return {kind="spell",id=id} end
ChocolateBarsDB={layout="ansi",wrapperAnimations=false}
ChocolateBarsCharacterDB={assignments={keyboard={F={[1]=spell(810),[2]=spell(811),stances={[cat]=spell(812)}}}}}
env.stanceSlot=1
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.stanceIcons[bear]==icons[bear],"login in Bear Form needs the original bear badge")
local _,activeIcon,active=H.spellAppearance(bear)
assert(active and activeIcon==cancelIcon,"the mapped form key keeps the live icon")
local E=H.editor
local function press(b,event) b.scripts[event or "OnClick"](b) end
local function selectRow(button,label)
    press(button)
    for _,row in ipairs(E.menuRows) do
        if row:IsShown() and row.caption:GetText()==label then press(row); return end
    end
    error("No menu entry "..label)
end
local function form(n) env.stanceSlot=n; env.event("UPDATE_SHAPESHIFT_FORM") end
local function layer(n) env.mods=n-1; env.event("MODIFIER_STATE_CHANGED") end
local function tile(id,n) return H.hudAnchor(id,n or env.mods+1) end
local function drop(id,n)
    env.cursor={"spell",0,0,n}; env.event("CURSOR_CHANGED")
    press(tile(id).dropTarget,"OnReceiveDrag")
    H.cancelAbilityDrag()
end
local function value(id,n,stance)
    local a=H.cellAction(H.live.records[id],n,stance)
    return a and a.id
end
local function plan(key)
    for _,entry in ipairs(H.bindingPlan(H.live.layout,H.live.inputs,H.live.records)) do
        if entry.key==key then return entry end
    end
end
env.widgetLayout(H,false); assert(H.apply())
assert(tile("F").widget.stanceIcon:GetTexture()==icons[bear])
missingTexture=cat
form(2); layer(2)
missingTexture=nil
assert(tile("F").displayAction.id==811 and tile("F").displayStance==cat)
local single=tile("F").widget
assert(single.title:GetText()=="Shift" and single.stanceIcon:IsVisible())
assert(single.stanceIcon:GetTexture()==icons[cat] and single.stanceIcon:GetNumMaskTextures()==1)
press(single.header,"OnEnter"); assert(GameTooltip:GetText()=="Shift (Cat Form)"); press(single.header,"OnLeave")
H.openEditor("F",2)
assert(E.mappingTitle:GetText()=="Shift (Cat Form)" and E.dropHint:GetText()=="Uses default Shift")
selectRow(E.stanceChoice,"Cat Form")
form(1)
assert(E.selectedAction.id==811 and H.editorStance()==cat and tile("F").displayStance==bear)
assert(single.title:GetText()=="Shift" and single.stanceIcon:GetTexture()==icons[bear])
H.openMappingPicker()
assert(E.pickerTitle:GetText():find("Shift (Cat Form)",1,true))
press(E.mappingRows[2]); H.cancelAbilityDrag()
assert(value("F",2,cat)==812 and value("F",2,bear)==811)
assert(E.dropHint:GetText()=="Stance override")
selectRow(E.layerChoice,"Ctrl")
assert(H.editorStance()==cat and not E.selectedAction)
selectRow(E.layerChoice,"Shift")
selectRow(E.stanceChoice,"Default Shift")
assert(H.editorStance()==0 and E.selectedAction.id==811)
env.cursor={"spell",0,0,815}; press(E.drop,"OnReceiveDrag"); H.cancelAbilityDrag()
assert(value("F",2,cat)==812 and value("F",2,bear)==815 and value("F",1,cat)==812)
selectRow(E.stanceChoice,"Follow current stance")
form(2)
selectRow(E.more,"Leave empty in this stance")
assert(not E.selectedAction and not tile("F").displayAction and H.savedCellValue(H.record("F"),2,cat)==false)
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
assert(not value("F",2,cat) and value("F",2,bear)==815)
selectRow(E.more,"Remove stance override"); assert(value("F",2,cat)==815)
drop("F",821)
assert(value("F",2,cat)==821 and value("F",2,0)==815)
assert(H.assignAbility("F",3,spell(822),cat))
assert(H.assignAbility("F",2,spell(823),bear))
-- Copy and move within and across form pages, and clear just one page.
assert(H.transferAbility("F",2,"G",4,"copy",cat,bear))
assert(value("G",4,bear)==821 and not value("G",4,cat))
assert(H.transferAbility("G",4,"G",2,"move",bear,cat))
assert(not value("G",4,bear) and value("G",2,cat)==821)
selectRow(E.more,"Reset stance on Shift")
assert(E.review:IsShown() and value("G",2,cat)==821)
press(E.review.accept)
assert(value("F",2,cat)==815 and not value("G",2,cat) and value("F",2,bear)==823)
assert(value("F",3,cat)==822 and value("F",1,cat)==812)
H.setArranging(true)
press(tile("F").dropTarget,"OnDragStart")
assert(H.dropAbilityOn(tile("G")))
assert(not value("F",2,cat) and value("F",2,0)==815 and value("G",2,cat)==815)
assert(H.assignAbility("G",8,spell(824),cat))
local mapped={}
H.forEachMappedHUDAction(function(action) mapped[action.id]=true end)
assert(mapped[822] and mapped[823] and mapped[824])
-- The protected W and its modifier combinations are independent.
assert(H.assignAbility("W",2,spell(830),cat))
assert(not env.overrides.W and env.overrides["SHIFT-W"] and not env.overrides["CTRL-W"])
assert(not H.assignAbility("W",1,spell(831),cat))
assert(H.assignAbility("B",2,spell(820),cat))
assert(plan("SHIFT-B").baseCommand=="TOGGLEBACKPACK")
assert(H.cellBinding(H.live.records.B,2,bear)=="TOGGLEBACKPACK" and not H.cellBinding(H.live.records.B,2,cat))
assert(H.assignAbility("B",2,nil,cat))
press(tile("B").dropTarget,"OnDragStart"); assert(H.dropAbilityOn(tile("V")))
assert(not H.cellBinding(H.live.records.B,2,cat) and H.cellBinding(H.live.records.B,2,bear)=="TOGGLEBACKPACK")
assert(H.cellBinding(H.live.records.V,2,cat)=="TOGGLEBACKPACK" and not H.cellBinding(H.live.records.V,2,bear))
assert(plan("SHIFT-V").stances[cat].id=="TOGGLEBACKPACK")
H.setArranging(false)
H.openEditor("F",3)
H.openMappingPicker("binding")
E.search:SetText("Backpack"); E.search.scripts.OnTextChanged(E.search)
press(E.mappingRows[1])
assert(H.cellBinding(H.live.records.F,3,cat)=="TOGGLEBACKPACK")
assert(H.assignNative("F",3,"TOGGLEWORLDMAP",0))
assert(plan("CTRL-F").baseCommand=="TOGGLEWORLDMAP" and plan("CTRL-F").stances[cat].id=="TOGGLEBACKPACK")
assert(not env.nativeWrites and not next(env.savedBindings))
-- Combat edits remain staged. Form slots can change without moving any saves.
layer(8); env.combat=true; env.event("PLAYER_REGEN_DISABLED")
form(1); assert(tile("G").widget.stanceIcon:GetTexture()==icons[bear])
form(2); assert(tile("G").widget.stanceIcon:GetTexture()==icons[cat])
assert(H.assignAbility("G",8,spell(825),cat))
assert(tile("G").displayAction.id==824 and H.savedCellValue(H.record("G"),8,cat).id==825)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(tile("G").displayAction.id==825)
form(0); forms={bear}; env.event("UPDATE_SHAPESHIFT_FORMS")
assert(not env.overrides["ALT-CTRL-SHIFT-G"] and not env.overrides["SHIFT-W"])
forms={cat,bear}; env.event("UPDATE_SHAPESHIFT_FORMS"); form(1)
assert(tile("G").displayAction.id==825 and value("F",2,bear)==823)
-- A new specialization starts with a copy, then keeps its own overrides.
PlayerUtil={GetCurrentSpecID=function() return 103 end}
H.char.mappingScope="spec"; assert(H.apply())
assert(value("G",8,cat)==825 and H.assignAbility("G",8,spell(826),cat))
H.char.mappingScope="shared"; assert(H.apply() and value("G",8,cat)==825)
H.char.mappingScope="spec"; assert(H.apply() and value("G",8,cat)==826)
H.char.mappingScope="shared"; assert(H.apply())
-- Single-page controls stay shared. Following modifiers exposes form pages.
local function following(device,id,field)
    H.db.layout=device
    local group=H.db.views[device]
    group[field]=false; assert(H.apply())
    assert(H.setButtonChoice(device,"labelColor","00FFFF",1))
    assert(H.setButtonChoice(device,"labelColor","FFFF00",2))
    assert(H.put(id,2,spell(826),cat) and H.record(id)[1].id==826)
    assert(not tile(id).widget.stanceIcon:IsShown())
    group[field]=true; assert(H.apply())
    assert(H.assignAbility(id,2,spell(827),cat)); layer(2)
    assert(tile(id).displayAction.id==827 and not value(id,2,bear))
    assert(tile(id).legend.textColor[1]==1 and tile(id).legend.textColor[3]==0)
    assert(tile(id).widget.stanceIcon:IsShown()==(field=="follow"))
    H.openEditor(id,2); assert(E.stanceChoice:IsVisible() and E.selectedAction.id==827)
    group[field]=false; assert(H.apply())
    assert(tile(id).displayAction.id==826)
    assert(tile(id).legend.textColor[1]==0 and tile(id).legend.textColor[3]==1)
end
following("tartarus","K20","thumbFollow")
following(H.mouseOrder[1],"M1","follow")
-- One medallion per connected group, even if the Base bar is not the dock
-- root, or an entire chain of modifiers detaches without a layer change.
H.db.layout="left"
H.db.barArtwork,H.db.wrapSide="wrapped","left"
H.db.inactiveCues.foil,H.db.inactiveCues.print=true,true
local group=H.viewSettings("left")
local function attach(w,parent,side)
    local p=H.editProfiles.placement(w,true)
    p.dockTo,p.dockSide=parent and parent.id,side
end
for _,n in ipairs({2,3,5}) do
    local w=H.addWidget("left")
    H.toggleWidgetLayer(group,w,n)
    if n~=2 then attach(w,group.widgets[#group.widgets-1],1) end
end
attach(group.widgets[1],group.widgets[2],-1)
assert(H.apply())
local base,shift,ctrl,alt=tile("F",1).widget,tile("F",2).widget,tile("F",3).widget,tile("F",5).widget
-- The same physical key may be visible on several bars. A modifier,
-- a stance switch and a theme refresh must leave the other legends alone.
for n,hex in ipairs({"FFFFFF","FFFF00","00FFFF","FF00FF"}) do
    assert(H.setButtonChoice("left","labelColor",hex,n))
end
local function checkColor(n,r,g,b)
    local key=tile("F",n)
    assert(key.displayLayer==n and key.legend.textColor[1]==r and key.legend.textColor[2]==g and key.legend.textColor[3]==b)
end
layer(3)
H.selectTheme("cherry")
checkColor(1,1,1,1);checkColor(2,1,1,0);checkColor(3,0,1,1)
assert(base.dockRoot==shift and base.stanceIcon:IsVisible() and base.stanceRim:IsVisible())
assert(base.title:GetText()=="Cat Form" and base.title.fontSize==13)
for v,label in pairs({[shift]="Shift",[ctrl]="Ctrl",[alt]="Alt"}) do
    assert(v.title:GetText()==label and not v.stanceIcon:IsShown() and not v.stanceRim:IsShown())
end
layer(1)
assert(base.foilTab:IsShown() and base.printMark:IsShown())
local badgeLeft=base.title.point[4]+base.stanceIcon.point[4]-base.stanceIcon:GetWidth()
local markRight=base.title.point[4]+base.printMark.point[4]
assert(markRight<=badgeLeft and base.foilStop.point[4]+base.foilTab:GetWidth()<=markRight-base.printMark:GetWidth())
for c=1,3 do assert(base.stanceRim.tint[c]==H.ui.paletteFor(base.deck).foilColor[c]) end
H.setBarTitleVisible(base,false)
assert(not base.stanceIcon:IsVisible() and not base.stanceRim:IsVisible())
H.setBarTitleVisible(base,true)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
form(2); layer(4)
checkColor(4,1,0,1);checkColor(2,1,1,0);checkColor(3,0,1,1)
assert(base.title:GetText()=="Ctrl+Shift" and base.stanceIcon:GetTexture()==icons[bear])
layer(5)
assert(base.title:GetText()=="Bear Form" and alt.title:GetText()=="Alt" and not alt.stanceIcon:IsShown())
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
attach(group.widgets[1],nil); H.positionBars()
assert(base.stanceIcon:IsVisible() and shift.stanceIcon:IsVisible() and not ctrl.stanceIcon:IsShown())
attach(group.widgets[1],group.widgets[2],-1); H.positionBars()
assert(base.stanceIcon:IsVisible() and not shift.stanceIcon:IsShown())
form(0)
assert(base.title:GetText()=="Base" and not base.stanceIcon:IsShown() and not base.stanceRim:IsShown())
form(1)
H.stanceNames[cat]=string.rep("Long form ",6); H.refreshHUD()
assert(base.title:GetText()=="Base" and base.stanceIcon:IsVisible())
press(base.header,"OnEnter"); assert(GameTooltip:GetText()==H.stanceNames[cat]); press(base.header,"OnLeave")
env.setArtwork(H,"unwrapped")
assert(base.title.fontSize==12 and base.stanceIcon:IsVisible())
print("Passed per-layer stance defaults, editor, HUD titles, snap groups, drag, shortcut, combat, roster, thumb and mouse checks.")
