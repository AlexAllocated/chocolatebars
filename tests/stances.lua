local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local bear,cat=3411,3412
local forms={bear,cat}
function GetNumShapeshiftForms() return #forms end
function GetShapeshiftFormInfo(slot)
    local id=forms[slot]
    if id then return id,env.stanceSlot==slot,true,id end
end
local oldName=C_Spell.GetSpellName
C_Spell.GetSpellName=function(id)
    return id==bear and "Bear Form" or id==cat and "Cat Form" or oldName(id)
end
env.movementBindings={MOVEFORWARD={"W"}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; assert(H.apply())
local E=H.editor
local function press(b,which) b.scripts[which or "OnClick"](b) end
local function menu(button,label)
    press(button)
    for _,row in ipairs(E.menuRows) do
        if row:IsShown() and row.caption:GetText()==label then press(row); return end
    end
    error("Missing menu item "..label)
end
local function form(slot) env.stanceSlot=slot; env.event("UPDATE_SHAPESHIFT_FORM") end
local function tile(key)
    for v in pairs(H.editMode.handles) do
        if v.root:IsVisible() then
            for _,b in ipairs(v.tiles) do if b:IsVisible() and b.key.id==key then return b end end
        end
    end
    error("Missing HUD key "..key)
end
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id} end
local function drop(b,id,displaced)
    env.cursor={"spell",0,0,id}; env.event("CURSOR_CHANGED")
    if displaced and b==tile("F").dropTarget then
        GameTooltip.tooltipSpell=nil; press(b,"OnEnter")
        assert(GameTooltip.tooltipSpell==displaced and env.cursor[4]==id)
        press(b,"OnLeave")
    end
    press(b,"OnReceiveDrag")
    if displaced then
        assert(env.cursor and env.cursor[4]==displaced)
        H.cancelAbilityDrag()
    end
    assert(not env.cursor)
end
drop(tile("F").dropTarget,810); assert(H.record("F")[1].id==810)
form(1); assert(tile("F").displayAction.id==810)
drop(tile("F").dropTarget,812,810)
assert(not H.isDraggingAbility())
-- Replacing an explicit override still hands it back, even when the explicit
-- spell on the destination happens to match its Default Base spell.
drop(tile("F").dropTarget,810,812)
drop(tile("F").dropTarget,812,810)
assert(H.record("F").stances[bear].id==812 and H.record("F")[1].id==810)
assert(tile("F").displayStance==bear and tile("F").displayAction.id==812)
local reported={}
local refreshBook=H.refreshSpellBook
H.refreshSpellBook=function()
    wipe(reported); H.forEachMappedHUDAction(function(a) reported[a.id]=true end)
    refreshBook()
end
form(2); assert(reported[810] and reported[812])
form(1); assert(reported[812] and reported[810])
H.openEditor("F",1)
assert(E.stanceChoice:IsShown() and E.stanceChoice.caption:GetText()=="Bear Form")
assert(E.mappingTitle:GetText()=="Bear Form")
assert(E.selectedAction.id==812 and E.dropHint:GetText()=="Stance override")
menu(E.stanceChoice,"Cat Form")
assert(E.mappingTitle:GetText()=="Cat Form")
assert(E.selectedAction.id==810 and E.dropHint:GetText()=="Uses default Base")
H.openMappingPicker(); press(E.mappingRows[2])
assert(H.record("F").stances[cat].id==812 and env.cursor[4]==810)
env.event("GLOBAL_MOUSE_DOWN","RightButton")
assert(not env.cursor and not H.isDraggingAbility() and H.record("F")[1].id==810)
-- Continue a swap through another inherited key, then place the Base spell
-- on a third key in Bear Form without changing what Default Base casts.
assert(H.assignAbility("H",1,{kind="spell",id=821},0))
env.cursor={"spell",0,0,810}; env.event("CURSOR_CHANGED"); press(E.drop,"OnReceiveDrag")
assert(env.cursor and env.cursor[4]==812)
press(tile("H").dropTarget)
assert(H.record("H").stances[bear].id==812 and H.record("H")[1].id==821)
assert(env.cursor[4]==821); press(tile("U").dropTarget)
assert(H.record("U").stances[bear].id==821 and not H.record("U")[1])
assert(not env.cursor and not H.isDraggingAbility())
menu(E.more,"Remove stance override")
assert(H.record("F").stances[cat]==nil and E.selectedAction.id==810 and E.dropHint:GetText()=="Uses default Base")
assert(tile("F").displayAction.id==812) -- still in Bear while editing Cat
form(2); assert(tile("F").displayAction.id==810 and reported[810] and reported[812])
menu(E.more,"Leave empty in this stance")
assert(H.record("F").stances[cat]==false and not tile("F").displayAction and not E.selectedAction)
assert(E.dropHint:GetText()=="Empty in this stance")
-- An explicitly empty stance key has nothing to hand back. Remove that
-- override, then drag from a Blizzard slot onto the inherited spell.
env.slots[12]={kind="spell",id=823}
PickupAction(12); press(E.drop,"OnReceiveDrag")
assert(not env.cursor and not env.slots[12] and H.record("F").stances[cat].id==823)
menu(E.more,"Remove stance override")
env.slots[12]={kind="spell",id=824}
PickupAction(12); press(E.drop,"OnReceiveDrag")
assert(env.cursor[4]==810 and not env.slots[12] and H.record("F").stances[cat].id==824)
env.event("GLOBAL_MOUSE_DOWN","RightButton")
assert(not env.cursor and H.record("F")[1].id==810 and H.record("F").stances[bear].id==812)
menu(E.more,"Leave empty in this stance")
local account,character=CopyTable(H.db),CopyTable(H.char)
H.openDB(account,character); assert(H.apply() and not tile("F").displayAction)
menu(E.more,"Remove stance override"); assert(tile("F").displayAction.id==810)
menu(E.stanceChoice,"Default Base"); drop(E.drop,820,810)
assert(E.mappingTitle:GetText()=="Base")
assert(H.record("F")[1].id==820 and tile("F").displayAction.id==820)
form(1); assert(E.selectedAction.id==820 and tile("F").displayAction.id==812)
menu(E.stanceChoice,"Follow current stance"); assert(E.selectedAction.id==812)
assert(E.mappingTitle:GetText()=="Bear Form")
form(0); assert(E.selectedAction.id==820)
form(1); assert(E.selectedAction.id==812)

-- Cross-key and cross-layer transfers only mutate the selected Base pages.
H.setArranging(true)
assert(H.assignAbility("J",1,{kind="spell",id=811},0))
assert(H.assignAbility("J",1,{kind="spell",id=812},bear))
assert(H.assignAbility("L",1,{kind="spell",id=821},0))
press(tile("J").dropTarget,"OnDragStart")
assert(not tile("J").displayAction and H.record("J").stances[bear].id==812)
form(2); assert(tile("J").displayAction.id==811)
form(1); assert(not tile("J").displayAction)
assert(H.dropAbilityOn(tile("L")))
assert(env.cursor[4]==821 and H.isDraggingAbility()); H.cancelAbilityDrag()
assert(tile("J").displayAction.id==811 and H.record("J").stances[bear]==nil)
assert(tile("L").displayAction.id==812 and H.record("L")[1].id==821)
form(2); assert(tile("L").displayAction.id==821 and tile("J").displayAction.id==811)
form(1); assert(H.assignAbility("J",1,{kind="spell",id=810},bear))
press(tile("L").dropTarget,"OnDragStart"); assert(H.dropAbilityOn(tile("J")))
assert(tile("L").displayAction.id==821 and H.record("L").stances[bear]==nil and tile("J").displayAction.id==812)
assert(env.cursor[4]==810 and H.displacedAbility(H.cursorPayload()).id==810)
-- Put the replaced override on the now-inherited source only when the player chooses it.
press(tile("L").dropTarget); assert(env.cursor[4]==821); H.cancelAbilityDrag()
assert(H.record("L").stances[bear].id==810 and H.record("L")[1].id==821)
local source=tile("F")
press(source.dropTarget,"OnDragStart")
assert(H.dropAbilityOn(tile("G")))
assert(tile("F").displayAction.id==820 and tile("G").displayAction.id==812)
assert(H.record("F").stances[bear]==nil and H.record("F")[1].id==820)
assert(E.notice:find("Moved",1,true))
-- Dragging an inherited spell away still empties only the source stance.
assert(H.assignAbility("I",1,{kind="spell",id=821},0))
press(tile("F").dropTarget,"OnDragStart"); assert(H.dropAbilityOn(tile("I")))
assert(H.record("I")[1].id==821 and env.cursor[4]==821); H.cancelAbilityDrag()
assert(not tile("F").displayAction and tile("I").displayAction.id==820 and H.record("F")[1].id==820)
menu(E.more,"Remove stance override"); assert(tile("F").displayAction.id==820)
form(2); assert(tile("F").displayAction.id==820 and not tile("G").displayAction)
assert(H.transfer("G",1,"F",2,"copy",bear,0)); assert(H.apply())
assert(H.record("F")[2].id==812)
assert(not H.transfer("G",1,"W",1,"move",bear,cat))
assert(not H.put("W",1,{kind="spell",id=820},cat))
H.setArranging(false)
E.layer=2; H.refreshEditor(); assert(E.stanceChoice:IsShown() and E.selectedAction.id==812)
E.layer=1
H.openEditor("G",1); menu(E.stanceChoice,"Bear Form")
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
form(1); assert(tile("G").displayAction.id==812)
menu(E.more,"Remove stance override")
assert(E.notice:match("combat") and not E.selectedAction and tile("G").displayAction.id==812)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not tile("G").displayAction and not env.overrides.G)
menu(E.stanceChoice,"Cat Form"); drop(E.drop,811)
assert(H.record("G").stances[cat].id==811 and not tile("G").displayAction)
-- Losing a form releases a form-only auto-binding. Relearning the form at
-- another index restores the saved spell without affecting the shared half views.
forms={bear}; env.event("UPDATE_SHAPESHIFT_FORMS")
assert(not env.overrides.G and H.record("G").stances[cat].id==811)
forms={cat,bear}; env.event("UPDATE_SHAPESHIFT_FORMS")
assert(env.overrides.G and tile("G").displayAction.id==811)
H.db.layout="right"; assert(H.apply() and not env.overrides.G)
H.db.layout="left"; assert(H.apply() and tile("G").displayAction.id==811)
local account,character=CopyTable(H.db),CopyTable(H.char)
H.openDB(account,character); assert(H.apply() and tile("G").displayAction.id==811)
H.db.layout="tartarus"; assert(H.apply())
form(2); drop(tile("K1").dropTarget,812)
assert(H.record("K1").stances[bear].id==812 and not H.record("K1")[1])
assert(env.routedButton(env.overrides["1"].target,"LeftButton",false)=="HCForm"..bear)
form(0); assert(not tile("K1").displayAction and env.routedButton(env.overrides["1"].target,"LeftButton",false)=="LeftButton")
-- A world right-click removes only the page from which the drag started,
-- even when the player changes form while holding the native cursor.
assert(H.assignAbility("K1",1,{kind="spell",id=820},0))
form(2); H.setArranging(true); press(tile("K1").dropTarget,"OnDragStart")
assert(env.cursor[4]==812); form(0); env.event("GLOBAL_MOUSE_DOWN","RightButton")
assert(H.record("K1").stances[bear]==nil and H.record("K1")[1].id==820 and not env.cursor)
form(2); assert(tile("K1").displayAction.id==820 and env.routedButton(env.overrides["1"].target,"LeftButton",false)=="LeftButton")
assert(H.assignAbility("K1",1,{kind="spell",id=821},0) and tile("K1").displayAction.id==821)
local savedAccount,savedCharacter=CopyTable(H.db),CopyTable(H.char)
H.openDB(savedAccount,savedCharacter); assert(H.apply() and tile("K1").displayAction.id==821)
H.db.enabled=false; assert(H.apply() and not next(env.overrides))
print("Passed stance-scoped HUD drops, settings, inheritance, transfers, combat staging, form roster changes, persistence and device switching.")
