-- Exercise real Arrange targets on simultaneous devices, including duplicate
-- button names and the keyboard's shared full/half mapping bank.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local keyboard,mouse,pad="ansi","mouse12","tartarusV2Pro"
local cat=3412
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo(slot) return 132115,env.stanceSlot==slot,true,cat end
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id}; env.event("CURSOR_CHANGED") end
local bar=CreateFrame("Frame","MultiBarBottomLeft",UIParent)
bar.actionButtons={CreateFrame("Button","MultiBarBottomLeftButton1",bar)}
bar.actionButtons[1].action=61
env.movementBindings={MOVEFORWARD={"W"},TOGGLEBACKPACK={"NUMPAD3"},TOGGLEAUTORUN={"R"},MULTIACTIONBAR1BUTTON1={"1"}}
ChocolateBarsDB={layout=keyboard,wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.changeDevice(mouse,"add") and H.changeDevice(pad,"add") and H.apply())
H.setArranging(true)
local function spell(id) return {kind="spell",id=id} end
local function key(device,id,layer)
    local b=H.hudAnchor(id,layer or 1,device)
    assert(b and b.key and b.key.id==id and b.dropTarget:IsVisible(),device.." "..id)
    return b
end
local function press(b,event) b.scripts[event](b) end
local function start(device,id,layer)
    local b=key(device,id,layer)
    press(b.dropTarget,"OnDragStart")
    assert(H.isDraggingAbility() and not b.displayAction,device.." "..id)
end
local function drop(device,id,layer)
    press(key(device,id,layer).dropTarget,"OnReceiveDrag")
end
local function saved(device,id,layer) return H.record(id,device)[layer or 1] end
local function failApply()
    local apply=H.apply
    H.apply=function() H.apply=apply; return nil,"Simulated rebuild failure" end
end
local function shift(on) env.mods=on and 1 or 0; env.event("MODIFIER_STATE_CHANGED") end

-- The original stays put on Escape and on stale, protected or failed drops.
H.focusDevice(keyboard); assert(H.assignAbility("F",1,spell(810)))
start(keyboard,"F"); H.cancelAbilityDrag()
assert(saved(keyboard,"F").id==810 and not env.cursor)
start(keyboard,"F"); assert(H.assignAbility("F",1,spell(811))); drop(mouse,"M1")
assert(saved(keyboard,"F").id==811 and not saved(mouse,"M1"))
start(keyboard,"F"); drop(mouse,"M1")
assert(not saved(keyboard,"F") and saved(mouse,"M1").id==811 and not H.isDraggingAbility())
assert(key(mouse,"M1").justPlaced and env.overrides.NUMPAD1.target.attrs["*spell1"]==811)
start(mouse,"M1"); drop(keyboard,"W")
assert(saved(mouse,"M1").id==811 and not saved(keyboard,"W") and not env.overrides.W)
start(mouse,"M1"); drop(pad,"PADNE")
assert(saved(mouse,"M1").id==811 and not saved(pad,"PADNE"))
H.focusDevice(pad); assert(H.assignAbility("K24",1,spell(812)))
start(mouse,"M1"); failApply(); drop(pad,"K24")
assert(saved(mouse,"M1").id==811 and saved(pad,"K24").id==812 and not H.isDraggingAbility())
start(mouse,"M1"); drop(pad,"K24")
assert(not saved(mouse,"M1") and saved(pad,"K24").id==811 and env.cursor[4]==812)
drop(keyboard,"F")
assert(saved(keyboard,"F").id==812 and not H.isDraggingAbility())
-- K16 sends F. Both devices can keep different spells for F. Only the
-- first enabled assignment receives the physical keypress.
start(pad,"K24"); drop(pad,"K16")
assert(not saved(pad,"K24") and saved(pad,"K16").id==811 and saved(keyboard,"F").id==812)
assert(env.overrides.F.target.attrs["*spell1"]==812 and H.live.conflicts.F==keyboard)
start(pad,"K16"); drop(pad,"K24")
assert(not saved(pad,"K16") and saved(pad,"K24").id==811)
start(keyboard,"F"); drop(pad,"K16")
assert(not saved(keyboard,"F") and saved(pad,"K16").id==812 and not next(H.live.conflicts))
start(pad,"K16"); drop(keyboard,"F")
assert(not saved(pad,"K16") and saved(keyboard,"F").id==812)
-- Follow the destination's modifier and form. A fixed mouse button always
-- lands on Base, even while a modified form mapping is on the cursor.
env.stanceSlot=1; env.event("UPDATE_SHAPESHIFT_FORM")
start(keyboard,"F"); shift(true); drop(mouse,"M1")
assert(saved(mouse,"M1").id==812 and not saved(mouse,"M1",2))
assert(saved(keyboard,"F").id==812 and H.savedCellValue(H.record("F",keyboard),1,cat)==false)
start(mouse,"M1"); drop(keyboard,"G",2)
assert(not saved(mouse,"M1") and not saved(keyboard,"G",2))
assert(H.savedCellValue(H.record("G",keyboard),2,cat).id==812)
start(keyboard,"G",2); drop(pad,"K28")
assert(saved(pad,"K28").id==812 and not H.savedCellValue(H.record("G",keyboard),2,cat))
H.db.views[mouse].extras=true; assert(H.apply())
start(pad,"K28"); drop(mouse,"MX1")
assert(saved(mouse,"MX1").id==812 and not H.record("MX1",mouse).stances)
start(mouse,"MX1"); drop(pad,"K28")
assert(not saved(mouse,"MX1") and saved(pad,"K28").id==812)
shift(false); env.stanceSlot=0; env.event("UPDATE_SHAPESHIFT_FORM")

-- Displace a native command, then carry it to a third device. Only the
-- covered mouse key gets a local suppression, never the WoW binding set.
start(pad,"K28"); drop(mouse,"M3")
assert(H.displacedAbility(nil).id=="TOGGLEBACKPACK" and saved(mouse,"M3").id==812)
drop(keyboard,"T")
assert(not H.isDraggingAbility() and env.overrides.T.move=="TOGGLEBACKPACK")
assert(H.record("M3",mouse).shortcuts[1]==false and GetBindingAction("NUMPAD3",false)=="TOGGLEBACKPACK")
start(keyboard,"R"); drop(mouse,"M2")
assert(H.record("R",keyboard).shortcuts[1]==false and env.overrides.NUMPAD2.move=="TOGGLEAUTORUN")
start(mouse,"M2"); drop(pad,"K25")
assert(env.overrides.F7.move=="TOGGLEAUTORUN" and GetBindingAction("R",false)=="TOGGLEAUTORUN")
env.slots[61]=spell(815); env.event("ACTIONBAR_SLOT_CHANGED",61)
start(keyboard,"1"); drop(mouse,"M4")
assert(saved(mouse,"M4").id==815 and env.slots[61].id==815 and H.record("1",keyboard).shortcuts[1]==false)
assert(not env.nativeWrites and not next(env.savedBindings))

-- Identical IDs are distinct across mouse banks, but the keyboard views
-- deliberately alias the same physical cells.
assert(H.changeDevice("mouse6","add") and H.changeDevice("left","add") and H.apply())
H.setArranging(true)
start(keyboard,"F"); drop("left","F")
assert(saved(keyboard,"F").id==812 and saved("left","F")==saved(keyboard,"F") and not H.isDraggingAbility())
start(keyboard,"F"); drop(mouse,"M1")
start(mouse,"M1"); failApply(); drop("mouse6","M1")
assert(saved(mouse,"M1").id==812 and not saved("mouse6","M1"))
start(mouse,"M1"); drop("mouse6","M1")
assert(not saved(mouse,"M1") and saved("mouse6","M1").id==812 and not next(H.live.conflicts))

-- The same handoff works for a custom shortcut and a fixed mouse key.
-- An earlier Shift mapping wins only on that modifier combination.
H.focusDevice(mouse); assert(H.assignNative("M5",1,"TOGGLEWORLDMAP"))
start(mouse,"M5"); drop("mouse6","M5")
assert(not H.record("M5",mouse).shortcuts and H.record("M5","mouse6").shortcuts[1]=="TOGGLEWORLDMAP")
assert(env.overrides.NUMPAD5.move=="TOGGLEWORLDMAP" and not next(H.live.conflicts))
H.focusDevice(mouse); H.db.views[mouse].follow=true
assert(H.assignAbility("M6",1,spell(818)) and H.assignAbility("M6",2,spell(819)))
start(mouse,"M6"); drop("mouse6","M6")
assert(not saved(mouse,"M6") and saved(mouse,"M6",2).id==819 and saved("mouse6","M6").id==818)
assert(env.overrides.NUMPAD6.target.attrs["*spell1"]==818 and env.overrides["SHIFT-NUMPAD6"].target.attrs["*spell1"]==819)
assert(H.live.conflicts["SHIFT-NUMPAD6"]==mouse)
H.db.views.mouse6.follow=true; assert(H.apply())
assert(not saved(mouse,"M6") and saved("mouse6","M6").id==818 and saved(mouse,"M6",2).id==819)
assert(not next(H.live.conflicts))

-- Use the actual Key mappings menus and the device dropdown, in both
-- directions. A pending operation must never pick up a changed source.
H.setArranging(false)
H.focusDevice(keyboard); assert(H.assignAbility("J",1,spell(821)))
H.openEditor("J",1)
local E=H.editor
local function menu(button,label)
    assert(button:IsVisible())
    press(button,"OnClick")
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() and row.caption:GetText()==label then press(row,"OnClick"); return end
    end
    error("Missing menu item "..label)
end
local function selectKey(device,id)
    menu(E.device,H.editorDeviceLabel(device))
    assert(H.db.layout==device and E.transfer)
    for _,tile in ipairs(E.keys) do
        if tile:IsVisible() and tile.key.id==id then press(tile,"OnClick"); return end
    end
    error("Missing key "..id)
end
menu(E.more,"Copy assignment"); selectKey(mouse,"M8"); press(E.choose,"OnClick")
assert(not E.transfer and saved(keyboard,"J").id==821 and saved(mouse,"M8").id==821)
menu(E.more,"Move assignment"); selectKey(pad,"K26"); press(E.choose,"OnClick")
assert(not E.transfer and not saved(mouse,"M8") and saved(pad,"K26").id==821)
menu(E.more,"Move assignment"); selectKey(mouse,"M9")
assert(H.put("K26",1,spell(823),0,pad) and H.apply())
press(E.choose,"OnClick")
assert(not E.transfer and saved(pad,"K26").id==823 and not saved(mouse,"M9"))
assert(E.notice=="The source mapping changed. Start the transfer again.")
H.openEditor("M4",1)
menu(E.more,"Swap assignment"); selectKey(keyboard,"J"); press(E.choose,"OnClick")
assert(not E.transfer and not saved(mouse,"M4") and saved(keyboard,"J").id==815 and env.cursor[4]==821)
H.cancelAbilityDrag()
-- A HUD pickup focuses the source. A diagram already open on the other
-- device must still resolve the destination that was drawn.
H.setArranging(true)
H.openEditor("J",1)
start(pad,"K26"); press(E.drop,"OnReceiveDrag")
assert(not saved(pad,"K26") and saved(keyboard,"J").id==823 and env.cursor[4]==815)
H.cancelAbilityDrag()
H.focusDevice(keyboard); H.openEditor("J",1)
press(E.drop,"OnDragStart"); drop(pad,"K26")
assert(not saved(keyboard,"J") and saved(pad,"K26").id==823 and not H.isDraggingAbility())
print("Passed cross-device drags and menu transfers, occupied drops, shortcuts, form routing, shared inputs and rollback.")
