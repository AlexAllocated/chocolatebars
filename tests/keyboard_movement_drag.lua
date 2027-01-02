-- WoW owns these saved bindings. The player wants to turn with A/D and
-- hold the right mouse button to strafe, freeing Q/E for keyboard actions.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={
    TURNLEFT={"Q","LEFT"},TURNRIGHT={"E","RIGHT"},STRAFELEFT={"A"},STRAFERIGHT={"D"},
    MOVEFORWARD={"W","UP"},TOGGLEBACKPACK={"SHIFT-E"},TOGGLEAUTORUN={"R"},
}
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function native()
    assert(not env.nativeWrites and not next(env.savedBindings))
    assert(GetBindingAction("Q",false)=="TURNLEFT" and GetBindingAction("E",false)=="TURNRIGHT")
    assert(GetBindingAction("A",false)=="STRAFELEFT" and GetBindingAction("D",false)=="STRAFERIGHT")
    assert(GetBindingAction("LEFT",false)=="TURNLEFT" and GetBindingAction("RIGHT",false)=="TURNRIGHT")
end
local function key(id) return assert(H.hudAnchor(id,1),id) end
local function send(b,event) b.scripts[event](b,"LeftButton") end
local function escape()
    local catcher=next(env.events.GLOBAL_MOUSE_DOWN)
    catcher.scripts.OnKeyDown(catcher,"ESCAPE")
    assert(not H.isDraggingAbility())
end
local function held(id)
    local a=assert(H.displacedAbility(nil))
    assert(a.kind=="binding" and a.id==id)
end
local function empty(id)
    local override=assert(env.overrides[id],id)
    assert(override.target and override.target.attrs["*type1"]=="")
    assert(not key(id).displayBinding and not key(id).displayMove and not key(id).displayAction)
end
local function turn(id,command)
    assert(env.overrides[id].move==command and not env.overrides[id].target)
    assert(key(id).displayMove==H.moves[command])
end
local spell={kind="spell",id=810}
H.setArranging(true)
-- Grabbing movement can be cancelled without editing either key.
send(key("E").dropTarget,"OnDragStart")
assert(H.isDraggingAbility() and not key("E").displayMove,"E should be draggable")
escape()
assert(key("E").displayMove==H.moves.TURNRIGHT and not env.overrides.E)
assert(not H.assignAbility("D",1,spell) and not H.assignNative("D",1,"TOGGLEAUTORUN"))
send(key("E").dropTarget,"OnDragStart")
send(key("D").dropTarget,"OnEnter")
assert(key("D").rim:IsShown() and not GameTooltip.detail:find("protected",1,true))
-- A shortcut has no real payload for Blizzard to deliver. A drag stop
-- over D must also work when no OnReceiveDrag event is sent.
env.mouseFoci={key("D").dropTarget}
send(key("E").dropTarget,"OnDragStop")
env.mouseFoci={}
held("STRAFERIGHT"); escape()
empty("E"); turn("D","TURNRIGHT"); native()
assert(not env.overrides["SHIFT-E"] and not env.overrides.RIGHT and not env.overrides.LEFT)
-- Repeat on the other side through the editor, with Arrange locked.
H.setArranging(false)
H.openEditor("Q",1)
local function editor(id)
    for _,b in ipairs(H.editor.keys) do if b.key.id==id then return b end end
    error(id)
end
local panel=H.editor.drop
assert(panel.enabled)
send(panel,"OnDragStart"); assert(H.isDraggingAbility() and not editor("Q").displayMove)
escape()
H.openEditor("A",1)
send(editor("Q"),"OnDragStart"); assert(H.isDraggingAbility())
send(panel,"OnReceiveDrag"); held("STRAFELEFT"); escape()
assert(H.restoreInherited("Q",1) and H.restoreInherited("A",1))
H.refreshEditor()
send(editor("Q"),"OnDragStart"); assert(H.isDraggingAbility())
send(editor("A"),"OnReceiveDrag"); held("STRAFELEFT"); escape()
empty("Q"); turn("A","TURNLEFT"); native()
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
empty("E"); empty("Q"); turn("A","TURNLEFT"); turn("D","TURNRIGHT"); native()
-- Freed keys stay available for spells. Clearing the spell leaves E empty.
assert(H.placeAbility("E",1,spell,0) and not H.isDraggingAbility())
assert(env.overrides.E.target.attrs["*spell1"]==810)
assert(H.assignAbility("E",1,nil)); empty("E")
assert(H.assignNative("Q",1,"TOGGLEAUTORUN") and env.overrides.Q.move=="TOGGLEAUTORUN")
assert(H.changeDevice("ansi","replace") and H.apply())
turn("D","TURNRIGHT"); turn("A","TURNLEFT")
assert(H.changeDevice("tartarusV2Pro","replace") and H.apply())
assert(not env.overrides.Q and not env.overrides.E and not env.overrides.A and not env.overrides.D)
assert(H.cellMovement(H.live.records.K9,1)=="TURNRIGHT" and H.cellMovement(H.live.records.K15,1)=="STRAFERIGHT")
assert(H.changeDevice("left","replace") and H.apply())
turn("D","TURNRIGHT"); turn("A","TURNLEFT")
for _,id in ipairs({"A","Q","D","E"}) do assert(H.restoreInherited(id,1) and not env.overrides[id]) end
assert(key("D").displayMove==H.moves.STRAFERIGHT and key("E").displayMove==H.moves.TURNRIGHT)
-- Replacing another movement key with a displaced command works too.
H.setArranging(true)
send(key("E").dropTarget,"OnDragStart"); send(key("D").dropTarget,"OnReceiveDrag")
held("STRAFERIGHT")
assert(H.receiveCursor("A",1,0)); held("STRAFELEFT")
assert(H.receiveCursor("E",1,0) and not H.isDraggingAbility())
turn("D","TURNRIGHT"); turn("A","STRAFERIGHT"); turn("E","STRAFELEFT")
H.db.enabled=false; assert(H.apply() and not next(env.overrides)); native()
print("Verified native turn and strafe drags on the keyboard, displacement, Escape, freed keys, reload, device isolation and restore.")
