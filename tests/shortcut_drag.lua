local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={TOGGLEAUTORUN={"R","NUMLOCK"},TOGGLESHEATH={"Z","F8"},TOGGLEUI={"ALT-Z"},
    MOVEFORWARD={"W","UP"},SITORSTAND={"SHIFT-S"},TOGGLEWORLDMAP={"M"},TOGGLEBACKPACK={"B"},
    TOGGLEQUESTLOG={"L"},TOGGLECURRENCY={"C"},HOUSING_TOGGLEEDITOR={"P"},ACTIONBUTTON1={"1"},ACTIONBUTTON2={"2"}}
local slot=CreateFrame("Button","ActionButton2",UIParent)
slot.action=2
env.slots[2]={kind="spell",id=812}
env.bindingContexts={HOUSING_TOGGLEEDITOR="housing"}
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id}; env.event("CURSOR_CHANGED") end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; env.widgetLayout(H,false)
local function cursor(command)
    local expected=command and H.bindingCursorTexture(command)
    assert(env.cursorTexture==expected,tostring(env.cursorTexture).." vs "..tostring(expected))
end
for _,row in ipairs(H.bindingGlyphs) do
    local command=row[2]:match("%S+") or "UNKNOWN_ADDON_COMMAND"
    local path=H.bindingCursorTexture(command)
    assert(path:match("^Interface\\") and path:match("%.crosshair$") and not path:find("AddOns",1,true),command)
end
assert(H.bindingCursorTexture("RAIDTARGET8")==[[Interface\TargetingFrame\UI-RaidTargetingIcon_8.crosshair]])
assert(H.bindingCursorTexture("TOGGLEAUTORUN")==[[Interface\Icons\Ability_Rogue_Sprint.crosshair]])
assert(H.bindingCursorTexture("SITORSTAND")==[[Interface\Buttons\Arrow-Down-Up.crosshair]])
local function held(mask) env.mods=mask; env.event("MODIFIER_STATE_CHANGED") end
local function key(id,n) return (assert(H.hudAnchor(id,n or 1),id)) end
local function press(b,event) b.scripts[event](b,"LeftButton") end
local function start(id,n)
    local b=key(id,n).dropTarget
    press(b,"OnDragStart")
    assert(H.isDraggingAbility(),id)
    return b
end
local function drop(id,n)
    press(key(id,n).dropTarget,"OnReceiveDrag")
end
local original=CopyTable(env.movementBindings)
local function keys(command,expected)
    assert(not env.nativeWrites and not next(env.savedBindings))
    for name,keys in pairs(original) do
        assert(table.concat(env.movementBindings[name]," ")==table.concat(keys," "),name)
    end
    local active={}
    for _,chord in ipairs(original[command]) do
        if not env.overrides[chord] then active[chord]=true end
    end
    for chord,route in pairs(env.overrides) do
        if route.move==command then active[chord]=true end
    end
    for chord in expected:gmatch("%S+") do
        assert(active[chord],command.." missing on "..chord)
        active[chord]=nil
    end
    assert(not next(active),command.." still on "..tostring(next(active) or ""))
end
local function heldBinding(command)
    assert(not env.cursor)
    local a=assert(H.displacedAbility(nil))
    assert(a.kind=="binding" and a.id==command)
    cursor(command)
end
local function release(b,to)
    env.mouseFoci=to and {to} or {}
    press(b,"OnDragStop")
end
local function escape()
    local catcher=next(env.events.GLOBAL_MOUSE_DOWN)
    catcher.scripts.OnKeyDown(catcher,"ESCAPE")
end
H.setArranging(true)
-- Drag-stop fallback when there's no engine cursor. The source remains live
-- while selecting a different modifier layer and is replaced in the same slot.
local src=start("R")
cursor("TOGGLEAUTORUN")
assert(not key("R").displayBinding and not key("R").arrow:IsShown() and not key("R").cornerLegend)
assert(env.movementBindings.TOGGLEAUTORUN[1]=="R")
H.refreshHUD(true)
assert(not key("R").arrow:IsShown())
-- A corner should never replace the active drag with a resize arrow.
local grip=key("R").widget.arrangeFrame.grips.TOPRIGHT
grip.scripts.OnEnter(grip); cursor("TOGGLEAUTORUN")
env.event("CURSOR_CHANGED"); cursor("TOGGLEAUTORUN")
grip.scripts.OnLeave(grip); cursor("TOGGLEAUTORUN")
assert(not env.cursor and not env.nativeWrites)
env.advanceTimers(35); assert(H.arranging)
held(1); cursor("TOGGLEAUTORUN"); release(src,key("F",2).dropTarget); cursor(nil)
keys("TOGGLEAUTORUN","SHIFT-F NUMLOCK")
assert(not H.isDraggingAbility() and env.overrides["SHIFT-F"].move=="TOGGLEAUTORUN" and env.overrides.R.target)
assert(key("F",2).displayBinding=="TOGGLEAUTORUN")
held(0); assert(not key("R").displayBinding)
-- The next drop moves the displaced command. Both native slots stay intact.
src=start("M"); cursor("TOGGLEWORLDMAP"); drop("Z"); cursor("TOGGLESHEATH"); release(src,key("Z").dropTarget)
keys("TOGGLEWORLDMAP","Z"); keys("TOGGLESHEATH","F8"); heldBinding("TOGGLESHEATH")
drop("W"); heldBinding("TOGGLESHEATH"); keys("MOVEFORWARD","W UP")
drop("X"); keys("TOGGLESHEATH","X F8"); assert(not H.isDraggingAbility() and not H.record("X")[1])
held(4); start("Z",5); held(1); drop("S",2)
keys("TOGGLEUI","SHIFT-S"); keys("SITORSTAND",""); heldBinding("SITORSTAND"); cursor("SITORSTAND")
drop("D",2); keys("SITORSTAND","SHIFT-D")
held(0); start("W"); cursor("MOVEFORWARD"); escape(); assert(key("W").displayMove==H.moves.MOVEFORWARD)
-- Empty Blizzard slots do not offer an invisible shortcut on the cursor.
-- Occupied slots keep their live link and the original action in the slot.
start("B"); drop("1"); keys("TOGGLEBACKPACK","1"); assert(not H.isDraggingAbility())
start("1"); drop("2"); heldBinding("ACTIONBUTTON2")
drop("3"); assert(key("3").displayAction.id==2 and env.slots[2].id==812)
start("2"); drop("B"); keys("TOGGLEBACKPACK","B")
-- A command and a spell can displace each other and chain to another key.
assert(H.assignAbility("G",1,{kind="spell",id=810}))
start("X"); cursor("TOGGLESHEATH"); drop("G"); cursor(nil); keys("TOGGLESHEATH","G F8")
assert(not H.record("G")[1] and env.cursor[4]==810)
-- Displacing a command picks it up. Escape leaves it under the spell.
drop("C"); assert(H.record("C")[1].id==810); heldBinding("TOGGLECURRENCY")
keys("TOGGLECURRENCY",""); escape()
start("C"); drop("J"); assert(not H.isDraggingAbility())
assert(not H.record("C")[1] and H.record("J")[1].id==810)
assert(key("C").displayBinding=="TOGGLECURRENCY"); cursor(nil); keys("TOGGLECURRENCY","C")
-- Escape, same-key drops, protected movement, click-only, a changed binding
-- set and changed alternate must never modify the source.
local writes=env.nativeWrites
start("Z"); assert(not key("Z").arrow:IsShown())
escape(); cursor(nil)
assert(key("Z").displayBinding=="TOGGLEWORLDMAP" and key("Z").arrow:IsShown())
start("Z"); env.cursor={"item",117}; env.event("CURSOR_CHANGED"); cursor(nil)
assert(not H.isDraggingAbility() and env.cursor[2]==117); ClearCursor(); env.event("CURSOR_CHANGED")
start("Z"); H.setArranging(false); cursor(nil); H.setArranging(true)
start("Z"); drop("Z")
start("Z"); drop("W")
assert(H.map("N",nil)); assert(H.apply())
start("Z"); drop("N")
start("Z"); env.bindingSet=2; drop("Y"); env.bindingSet=1
start("Z"); env.movementBindings.TOGGLEWORLDMAP[2]="F4"; drop("Y")
env.movementBindings.TOGGLEWORLDMAP[2]=nil
assert(writes==env.nativeWrites); keys("TOGGLEWORLDMAP","Z")
-- Moving a default shortcut leaves form-specific mappings intact.
H.record("H").stances={[42]={kind="spell",id=812}}
start("Z"); drop("H"); keys("TOGGLEWORLDMAP","H")
start("H"); drop("Z"); keys("TOGGLEWORLDMAP","Z")
assert(H.record("H").stances[42].id==812 and writes==env.nativeWrites)
-- A failed rebuild rolls back both commands, including a displaced spell.
env.failSave=true; env.rejectKey="G"
local originalApply=H.apply
start("Z"); H.apply=function() H.apply=originalApply; error("Rebuild failed") end; drop("G")
keys("TOGGLEWORLDMAP","Z"); keys("TOGGLESHEATH","G F8")
assert(not H.isDraggingAbility())
local apply=H.apply
start("G"); H.apply=function() H.apply=apply; return nil,"Failed" end; drop("J")
keys("TOGGLESHEATH","G F8"); assert(H.record("J")[1].id==810)
-- Drag off, then right-click, removes only the key that was picked up.
src=start("G"); release(src); cursor("TOGGLESHEATH"); env.event("GLOBAL_MOUSE_DOWN","RightButton"); cursor(nil)
keys("TOGGLESHEATH","F8"); assert(not H.isDraggingAbility())
-- An addon editor drag also moves a sole key, even with the HUD locked.
H.setArranging(false); H.openEditor("Z",1)
local function editorKey(id)
    for _,b in ipairs(H.editor.keys) do if b.key.id==id then return b end end
end
press(editorKey("Z"),"OnDragStart"); cursor("TOGGLEWORLDMAP")
H.refreshEditor()
assert(not editorKey("Z").arrow:IsShown() and not key("Z").arrow:IsShown())
press(editorKey("U"),"OnReceiveDrag"); cursor(nil)
keys("TOGGLEWORLDMAP","U")
H.editor.panel:Hide()
-- Character binding set and a context-specific shortcut leave the account
-- and the global command in place. The fixed thumb uses Base with Shift held.
env.bindingSet=2; env.activeContext="housing"; env.event("UPDATE_BINDINGS")
H.setArranging(true); start("P"); drop("U")
keys("HOUSING_TOGGLEEDITOR","U"); keys("TOGGLEWORLDMAP","")
assert(not H.isDraggingAbility() and env.movementBindings.HOUSING_TOGGLEEDITOR[1]=="P")
start("B"); drop("U"); keys("TOGGLEBACKPACK","B"); keys("TOGGLEWORLDMAP","")
env.activeContext=nil; env.event("UPDATE_BINDINGS"); keys("TOGGLEWORLDMAP","U")
H.db.layout="tartarus"; assert(H.apply()); H.setArranging(true)
local thumb
for _,k in ipairs(H.live.layout.keys) do if k.fixedThumb and k.profileInput=="B" then thumb=k.id end end
start("K7"); cursor("MOVEFORWARD")
assert(not key("K7").displayMove and not key("K7").arrow:IsShown())
drop("K4")
assert(env.overrides.W.target and env.overrides["4"].move=="MOVEFORWARD" and env.overrides["SHIFT-UP"].move=="MOVEFORWARD")
assert(key("K4").displayMove==H.moves.MOVEFORWARD and key("K4").canReplaceMove)
held(1); start(assert(thumb)); drop("K2",2)
keys("TOGGLEBACKPACK","SHIFT-2")
start("K2",2); drop(thumb); assert(env.overrides.B.move=="TOGGLEBACKPACK" and env.overrides["SHIFT-B"].move=="TOGGLEBACKPACK")
start(thumb); cursor("TOGGLEBACKPACK"); env.combat=true; env.event("PLAYER_REGEN_DISABLED"); cursor(nil)
assert(not H.isDraggingAbility() and env.overrides.B.move=="TOGGLEBACKPACK" and not env.nativeWrites)
print("Verified shortcut drag chains, slot order, rollback, stale edits, editor, modifiers, thumb and combat.")
