local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end

-- Use the real HUD handlers and a Blizzard button that swaps native cursors.
local bar=CreateFrame("Frame","MultiBarBottomLeft",UIParent)
bar.actionButtons={}
local reject=false
for i=1,2 do
    local button=CreateFrame("Button","MultiBarBottomLeftButton"..i,bar)
    button.action=60+i
    button.OnReceiveDrag=function(self)
        if not reject then PlaceAction(self.action); env.event("CURSOR_CHANGED") end
    end
    bar.actionButtons[i]=button
end
env.movementBindings={MOVEFORWARD={"W"},MULTIACTIONBAR1BUTTON1={"1"}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; H.db.blizzardBarMode="show"; env.widgetLayout(H,false); assert(H.apply())
H.setArranging(true)
local flame={kind="spell",id=810}
local ice={kind="spell",id=812}
local potion={kind="item",id=117}
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id}; env.event("CURSOR_CHANGED") end
C_Item.PickupItem=function(id) env.cursor={"item",id}; env.event("CURSOR_CHANGED") end
local function hud(key) return assert(H.hudAnchor(key,1)).dropTarget end
local function start(key)
    local button=hud(key); button.scripts.OnDragStart(button); assert(H.isDraggingAbility())
end
local function place(key)
    local button=hud(key); button.scripts.OnReceiveDrag(button)
end
local function nativeTarget(i)
    for _,target in ipairs(env.frames) do
        if target.parent==bar.actionButtons[i] and target.scripts.OnReceiveDrag then return target end
    end
    error("Missing Blizzard drop target")
end
local function drop(i,event)
    local target=nativeTarget(i)
    assert(target:IsVisible())
    target.scripts[event or "OnReceiveDrag"](target)
end
local function escape()
    local catcher=next(env.events.GLOBAL_MOUSE_DOWN)
    catcher.scripts.OnKeyDown(catcher,"ESCAPE")
    assert(not env.cursor and not H.isDraggingAbility())
end
local function saved(key) return H.record(key)[1] end
local function failNextEdit()
    local apply=H.apply
    H.apply=function() H.apply=apply; return nil,"Simulated binding failure" end
end

assert(H.assignAbility("F",1,flame))
start("F")
assert(nativeTarget(1).propagatesMouseMotion and nativeTarget(2).propagatesMouseMotion)
escape()
assert(saved("F")==flame and not env.slots[61] and not nativeTarget(1):IsVisible())
start("F"); reject=true; drop(1); reject=false
assert(saved("F")==flame and env.cursor[4]==810 and not env.slots[61])
env.combat=true; drop(1); env.combat=false
assert(saved("F")==flame and not env.slots[61])
drop(1,"OnClick")
assert(not saved("F") and env.slots[61].id==810 and not env.cursor and not nativeTarget(1):IsVisible())

-- Replacing an occupied Blizzard slot continues with its old action,
-- including when the engine identifies it only by an opaque slot token.
assert(H.assignAbility("F",1,potion))
start("F")
local after,callbacks=C_Timer.After,{}
C_Timer.After=function(_,callback) callbacks[#callbacks+1]=callback end
drop(1); drop(1,"OnClick")
assert(not saved("F") and env.slots[61].id==117 and env.picked.id==810)
C_Timer.After=after
for _,callback in ipairs(callbacks) do callback() end
place("W")
assert(not saved("W") and env.picked.id==810)
place("G")
assert(saved("G").id==810 and not env.cursor and not H.isDraggingAbility())

-- Return a Blizzard spell to ChocolateBars, and put the displaced key on
-- a different Blizzard slot. Neither source is refilled by the exchange.
env.slots[61]=ice; PickupAction(61); place("G")
assert(not env.slots[61] and saved("G").id==812 and env.cursor[4]==810)
drop(2)
assert(env.slots[62].id==810 and not env.cursor)

-- A changed ChocolateBars source and a declined mirrored move stay intact.
start("G"); assert(H.assignAbility("G",1,potion))
assert(hud("G"):GetParent().displayItemID==potion.id)
drop(2)
assert(saved("G").id==potion.id and env.slots[62].id==810); escape()
env.slots[61]=ice; env.event("ACTIONBAR_SLOT_CHANGED",61)
start("1")
assert(not hud("1"):GetParent().displayAction and not hud("1"):GetParent().icon.tex and env.slots[61]==ice)
drop(1)
assert(env.slots[61]==ice and not env.cursor and hud("1"):GetParent().nativeSlot==61)
start("1"); reject=true; drop(2); reject=false
assert(env.slots[61]==ice and env.slots[62].id==810 and not env.cursor)
start("1"); drop(2)
assert(not env.slots[61] and env.slots[62]==ice and env.picked.id==810)
assert(GetBindingAction("1",false)=="MULTIACTIONBAR1BUTTON1")
place("T"); assert(saved("T").id==810 and not env.cursor)

-- Failures in rebuilding the ChocolateBars binding roll back native moves
-- in both directions, with either an occupied or empty Blizzard destination.
env.slots[61]=ice; PickupAction(61); failNextEdit(); place("G")
assert(env.slots[61]==ice and saved("G").id==potion.id and not env.cursor)
start("G"); failNextEdit(); drop(2)
assert(saved("G").id==potion.id and env.slots[62]==ice and not env.cursor)
env.slots[62]=nil
start("G"); failNextEdit(); drop(2)
assert(saved("G").id==potion.id and not env.slots[62] and not env.cursor)

-- An unsupported displaced slot token must not map the newly placed spell.
env.slots[62]={kind="petaction",id=7}; start("G"); drop(2)
assert(not saved("G") and env.slots[62].id==117 and env.picked.id==7)
place("J"); assert(not saved("J") and env.picked.id==7)
PlaceAction(61); assert(env.slots[61].kind=="petaction")
-- The hold-to-cast allocator must not reclaim a player's destination or
-- refill a native slot that the player has deliberately moved a spell out of.
ClearCursor(); env.slots[62]=nil
C_Spell.IsPressHoldReleaseSpell=function(id) return id==833 end
assert(H.assignAbility("K",1,{kind="spell",id=833}))
assert(env.slots[62].id==833 and H.heldSlotOwnership()[62]==833)
start("K"); drop(2); escape()
env.event("CURSOR_CHANGED"); assert(H.apply())
assert(not saved("K") and env.slots[62].id==833 and not H.heldSlotOwnership()[62])
PickupAction(62); place("Y"); env.event("CURSOR_CHANGED"); assert(H.apply())
assert(saved("Y").id==833 and not env.slots[62] and H.heldSlotOwnership()[62]==false)
-- Copying onto a native slot must never clear the CB source. A mirrored
-- slot also stays in place, including when the copy lands on the same slot.
local function copy(key)
    local target=hud(key)
    target.scripts.OnClick(target,"MiddleButton")
    assert(target:GetParent().displayAction and H.isDraggingAbility())
end
copy("T"); drop(1,"OnClick")
assert(saved("T").id==810 and env.slots[61].id==810)
ClearCursor(); env.event("CURSOR_CHANGED"); env.event("ACTIONBAR_SLOT_CHANGED",61)
copy("1"); drop(1,"OnClick")
assert(not env.cursor and not H.isDraggingAbility() and env.slots[61].id==810)
copy("1"); drop(2,"OnClick")
assert(env.slots[61].id==810 and env.slots[62].id==810 and not env.cursor)
copy("1"); place("B")
assert(env.slots[61].id==810 and saved("B").id==810 and not saved("1") and not H.record("1").shortcuts)
print("Passed two-way Blizzard moves, chained swaps, protected drops, mirrored slots, canceled drags and rollback.")
