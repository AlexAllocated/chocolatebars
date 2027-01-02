-- The keyboard belongs to both layouts. Borrow its mappings for the desk
-- without changing what the player gets on the couch.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local keyboard,pad="ansi","tartarusV2Pro"
local account=Enum.EditModeLayoutType.Account
local raw={activeLayout=1,layouts={{layoutName="Couch",layoutType=account},{layoutName="Desk",layoutType=account}}}
Enum.EditModePresetLayoutsMeta={NumValues=0}
C_EditMode={GetLayouts=function() return raw end}
EditModeManagerFrame.layoutInfo=raw
local clearSpell=1247917
Constants={TransmogOutfitDataConsts={CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID=clearSpell}}
TRANSMOG_SHOW_EQUIPPED_GEAR="Show Equipped Gear"
C_TransmogOutfitInfo={
    PickupOutfit=function(id)
        assert(id==0)
        env.cursor={"spell",0,0,clearSpell}
        env.event("CURSOR_CHANGED")
    end,
}
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id}; env.event("CURSOR_CHANGED") end
env.movementBindings={TOGGLEAUTORUN={"R"},MOVEFORWARD={"W"},MOVEBACKWARD={"S"}}
local cat=3412
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo(slot) return 132115,env.stanceSlot==slot,true,cat end
ChocolateBarsDB={layout=keyboard,wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function switch(index)
    raw.activeLayout=index; env.event("EDIT_MODE_LAYOUTS_UPDATED")
end
local function saved(device,id,layer) return H.record(id,device)[layer or 1] end
local function key(device,id,layer)
    local b=H.hudAnchor(id,layer or 1,device)
    assert(b and b.key and b.key.id==id,device.." "..id)
    return b
end
local function click(device,id,button,layer)
    local target=key(device,id,layer).dropTarget
    assert(target:IsVisible())
    target.scripts.OnClick(target,button or "LeftButton")
end
local function copy(device,id,layer)
    click(device,id,"MiddleButton",layer)
    assert(H.isDraggingAbility() and H.hasDropPayload())
end
local function escape()
    local catcher=next(env.events.GLOBAL_MOUSE_DOWN)
    catcher.scripts.OnKeyDown(catcher,"ESCAPE")
    assert(not env.cursor and not H.isDraggingAbility())
end
local function clearOn(input)
    local a=env.overrides[input].target.attrs
    assert(a["*type1"]=="outfit" and a["*action1"]=="clear")
end
assert(H.assignAbility("F",1,{kind="outfit",id=0}))
assert(H.assignAbility("J",1,{kind="spell",id=810}))
local original=saved(keyboard,"F")
switch(2)
assert(H.changeDevice(pad,"add") and H.apply())
H.setArranging(true)
local f=key(keyboard,"F")
assert(table.concat(f.dropTarget.clicks,","):find("MiddleButtonUp",1,true))
f.dropTarget.scripts.OnEnter(f.dropTarget)
assert(GameTooltip.detail=="Middle-click to pick up a copy.")
f.dropTarget.scripts.OnLeave(f.dropTarget)
-- No drag is needed. Leaving the key visible and retaining its route is
-- essential, even after waiting out the normal Arrange timeout.
copy(keyboard,"F"); env.advanceTimers(35)
assert(H.arranging and f.displayAction and f.icon.tex and env.cursor[4]==clearSpell)
clearOn("F"); escape()
copy(keyboard,"F"); env.event("GLOBAL_MOUSE_DOWN","RightButton")
assert(not H.isDraggingAbility() and saved(keyboard,"F")==original)
copy(keyboard,"F"); click(keyboard,"F")
assert(not H.isDraggingAbility() and saved(keyboard,"F")==original)
-- Identical copies share an override. A different action on K16
-- replaces only that cell, handing its previous action to the cursor.
copy(keyboard,"F"); click(pad,"K16")
assert(saved(pad,"K16").id==0 and saved(pad,"K16")~=original and not H.isDraggingAbility())
assert(not H.live.conflicts.F and saved(keyboard,"F")==original)
copy(keyboard,"F"); click(pad,"K16")
assert(not H.isDraggingAbility() and not env.cursor)
copy(keyboard,"J")
local allowed=key(pad,"K16").dropTarget
allowed.scripts.OnEnter(allowed)
assert(allowed:GetParent().rim:IsShown())
allowed.scripts.OnLeave(allowed)
click(pad,"K16")
assert(saved(pad,"K16").id==810 and saved(keyboard,"F")==original and saved(keyboard,"J").id==810)
assert(H.live.conflicts.F==keyboard and H.displacedAbility(H.cursorPayload()).id==0)
clearOn("F"); escape()
assert(H.assignAbility("K16",1,nil,0,pad))
-- Hold and drag the middle button. The editing surface is a ping blocker,
-- while the ordinary locked button keeps its pet and ping behavior.
local source=f.dropTarget
assert(source:GetAttribute("ping-receiver") and not f:GetAttribute("ping-receiver"))
assert(table.concat(source.dragButtons,",")=="LeftButton,MiddleButton")
source.scripts.OnDragStart(source,"MiddleButton")
assert(f.displayAction and H.isDraggingAbility())
env.mouseFoci={key(pad,"K24").dropTarget}
source.scripts.OnDragStop(source)
env.mouseFoci={}

local duplicate=saved(pad,"K24")
assert(duplicate~=original and duplicate.kind=="outfit" and duplicate.id==0)
assert(not env.cursor and not H.isDraggingAbility() and saved(keyboard,"F")==original)
clearOn("F"); clearOn("F6")
-- The V2 Pro emits Alt+V for Alt+22. Both the native receive and the
-- drag-stop fallback can fire for one release. Place the copy only once.
H.focusDevice(keyboard)
assert(H.assignAbility("V",5,{kind="outfit",id=0}))
env.mods=4; env.event("MODIFIER_STATE_CHANGED")
local v=key(keyboard,"V",5).dropTarget
local target=key(pad,"K22",5).dropTarget
v.scripts.OnDragStart(v,"MiddleButton")
env.mouseFoci={target}
target.scripts.OnReceiveDrag(target)
v.scripts.OnDragStop(v)
env.mouseFoci={}
assert(not H.isDraggingAbility() and not env.cursor and not H.live.conflicts["ALT-V"])
assert(saved(keyboard,"V",5).id==0 and saved(pad,"K22",5).id==0)
assert(saved(keyboard,"V",5)~=saved(pad,"K22",5))
clearOn("ALT-V")
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
-- A form on one device never restricts the other device's Base edits.
assert(H.assignAbility("G",1,{kind="spell",id=810},0,keyboard))
assert(H.assignAbility("G",1,{kind="spell",id=811},cat,keyboard))
copy(keyboard,"G"); click(pad,"K17")
assert(not H.isDraggingAbility() and saved(pad,"K17").id==810 and H.record("G",keyboard).stances[cat].id==811)
assert(H.live.conflicts.G==keyboard and not H.record("K17",pad).stances)
assert(H.assignAbility("K17",1,nil,0,pad))
-- Alt+14 on the keypad sends Alt+S. Copy a different ability into that
-- slot while a keyboard is active. The selected editor device has no vote.
assert(H.live.devices[pad].inputs.K14=="S")
assert(H.assignAbility("S",5,{kind="spell",id=812},0,keyboard))
env.mods=4; env.event("MODIFIER_STATE_CHANGED")
copy(keyboard,"V",5); click(pad,"K14","LeftButton",5)
assert(not H.isDraggingAbility() and not env.cursor)
assert(saved(keyboard,"S",5).id==812 and saved(pad,"K14",5).id==0 and saved(keyboard,"V",5).id==0)
H.focusDevice(pad); assert(H.apply())
assert(env.overrides["ALT-S"].target.attrs["*spell1"]==812 and H.live.conflicts["ALT-S"]==keyboard)
H.setDeviceEnabled(keyboard,false); assert(H.apply())
clearOn("ALT-S")
assert(not next(H.live.conflicts))
H.setDeviceEnabled(keyboard,true); assert(H.apply())
assert(env.overrides["ALT-S"].target.attrs["*spell1"]==812)
-- A bag item can be dropped onto this shared chord, too. Only the
-- previous keypad action is displaced. The keyboard is untouched.
env.cursor={"item",117}; env.event("CURSOR_CHANGED")
local altS=key(pad,"K14",5).dropTarget
altS.scripts.OnReceiveDrag(altS)
assert(saved(pad,"K14",5).kind=="item" and saved(pad,"K14",5).id==117)
assert(H.displacedAbility(H.cursorPayload()).id==0 and saved(keyboard,"S",5).id==812)
escape()
H.setDeviceEnabled(keyboard,false); assert(H.apply())
assert(env.overrides["ALT-S"].target.attrs["*item1"]=="item:117")
H.setDeviceEnabled(keyboard,true); assert(H.apply())
H.focusDevice(keyboard)
assert(H.assignAbility("K14",5,nil,0,pad))
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
-- Keyboard and keypad can also agree on an explicit shortcut.
assert(H.assignNative("T",1,"TOGGLEWORLDMAP"))
copy(keyboard,"T"); click(pad,"K11")
assert(not H.isDraggingAbility() and env.overrides.T.move=="TOGGLEWORLDMAP")
assert(H.record("K11",pad).shortcuts[1]=="TOGGLEWORLDMAP" and H.record("T",keyboard).shortcuts[1]=="TOGGLEWORLDMAP")
-- Changing layers and stances never vacates or masks an inherited source.
env.stanceSlot=1; env.event("UPDATE_SHAPESHIFT_FORM")
copy(keyboard,"J"); click(keyboard,"J")
assert(not H.record("J",keyboard).stances and not H.isDraggingAbility())
copy(keyboard,"J"); env.mods=1; env.event("MODIFIER_STATE_CHANGED")
click(pad,"K25","LeftButton",2)
assert(H.savedCellValue(H.record("K25",pad),2,cat).id==810 and not saved(pad,"K25",2))
assert(saved(keyboard,"J").id==810 and not H.record("J",keyboard).stances)
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
env.stanceSlot=0; env.event("UPDATE_SHAPESHIFT_FORM")
-- Native shortcuts have no spell cursor. Occupied keys hand back the
-- displaced action, and protected or failed placements can be retried.
copy(keyboard,"R")
assert(not env.cursor and H.draggedCommand()=="TOGGLEAUTORUN")
click(pad,"K26")
assert(env.overrides.F8.move=="TOGGLEAUTORUN" and not H.record("R",keyboard).shortcuts)
assert(GetBindingAction("R",false)=="TOGGLEAUTORUN" and not env.nativeWrites)
copy(keyboard,"J"); click(keyboard,"W")
assert(not saved(keyboard,"W") and H.isDraggingAbility())
escape()
local j=key(keyboard,"J").dropTarget
j.scripts.OnDragStart(j,"MiddleButton")
local apply=H.apply
H.apply=function() H.apply=apply; return nil,"Simulated failure" end
-- A rejected drop must not be retried implicitly by OnDragStop.
local rejected=key(pad,"K26").dropTarget
env.mouseFoci={rejected}
rejected.scripts.OnReceiveDrag(rejected)
j.scripts.OnDragStop(j)
env.mouseFoci={}
assert(env.overrides.F8.move=="TOGGLEAUTORUN" and H.isDraggingAbility())
click(pad,"K26")
assert(saved(pad,"K26").id==810 and saved(keyboard,"J").id==810)
assert(H.draggedCommand()=="TOGGLEAUTORUN")
escape()
-- Ignore a second pickup while carrying something else. Combat cancels
-- the copy, and switching profiles restores each device's original route.
copy(keyboard,"F"); click(keyboard,"J","MiddleButton")
assert(env.cursor[4]==clearSpell)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not H.isDraggingAbility() and not H.arranging and not env.cursor)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
switch(1); clearOn("F"); assert(not env.overrides.F6)
switch(2); clearOn("F"); clearOn("F6")
assert(not next(H.live.conflicts))
print("Passed middle-click copies, transmog, shortcuts, protected drops, form layers, cancellation and Edit Mode switching.")
