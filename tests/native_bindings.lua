local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={TOGGLEAUTORUN={"R","NUMLOCK"},TOGGLESHEATH={"Z","F8"},TOGGLEUI={"ALT-Z","F10"},
    MOVEFORWARD={"W","UP"},TOGGLEWORLDMAP={"M"},ACTIONBUTTON1={"1"},OTHER_COMMAND={"J"},TOGGLECURRENCY={"C"}}
env.bindingLabels={TOGGLEAUTORUN="Toggle Auto Run",TOGGLESHEATH="Sheathe/Unsheathe",TOGGLEUI="Toggle User Interface"}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local E=H.editor
local function layout(id) H.db.layout=id; assert(H.apply()); H.refreshEditor() end
local function held(n) env.mods=n-1; env.event("MODIFIER_STATE_CHANGED") end
local function tile(id)
    for _,b in ipairs(env.frames) do if b.protected and b.key and b.key.id==id and b.dropTarget and b:IsVisible() then return b end end
    error("Missing HUD key "..id)
end
local function glyph(id,command)
    local b=tile(id)
    assert(b.displayBinding==command and b.arrow.tex==H.ui.media.."Bindings" and b.arrow:IsShown())
    assert(b.legend.point[1]==(b.wheel and "TOP" or "TOPRIGHT") and not b.legendPlate)
    return table.concat(b.arrow.texCoord,",")
end
local function press(b,event) b.scripts[event or "OnClick"](b) end
local function drop(id,spell)
    env.cursor={"spell",0,0,spell}; env.event("CURSOR_CHANGED"); press(tile(id).dropTarget,"OnReceiveDrag")
end
local function remove(id,n)
    H.openEditor(id,n); press(E.more)
    for _,b in ipairs(E.menuRows) do if b:IsShown() and b.caption:GetText()=="Remove ability" then press(b); return end end
    error("Remove ability missing")
end
local function exact(key,cmd)
    local token,n=H.splitChord(key)
    return select(2,H.nativeShortcut(token,n))==cmd
end
layout("left")
-- Bar shortcuts stay bound, but their keycaps use the same layout as empty keys.
local function emptyCap(b)
    assert(not b.displayAction and not b.arrow:IsShown() and not b.legendPlate)
    assert(b.legend:IsShown() and b.legend.point[1]=="CENTER" and b.legend:GetText()==b.key.label)
end
emptyCap(tile("1")); press(tile("1"),"OnEnter")
assert(GameTooltip:GetText()=="ACTIONBUTTON1" and exact("1","ACTIONBUTTON1") and not env.overrides["1"])
for _,cmd in ipairs({"MULTIACTIONBAR7BUTTON12","BONUSACTIONBUTTON3","EXTRAACTIONBUTTON1","SHAPESHIFTBUTTON4",
        "CLICK MultiBarBottomLeftButton12:LeftButton","CLICK ActionButton11:LeftButton",
        "ACTIONPAGE1","ACTIONPAGE6","PREVIOUSACTIONPAGE","NEXTACTIONPAGE"}) do
    SetBinding("SHIFT-1",cmd); env.event("UPDATE_BINDINGS"); held(2)
    emptyCap(tile("1")); press(tile("1"),"OnEnter"); assert(GameTooltip:GetText()==cmd and exact("SHIFT-1",cmd))
    H.openEditor("1",2)
    local editorKey
    for _,b in ipairs(E.keys) do if b:IsShown() and b.key.id=="1" then editorKey=b; break end end
    emptyCap(assert(editorKey))
    assert(E.dropName:GetText()==cmd and E.drop.enabled and not env.overrides["SHIFT-1"])
end
drop("1",810)
assert(tile("1").displayAction.id==810 and not tile("1").legendPlate and tile("1").legend.point[1]=="TOPRIGHT" and exact("SHIFT-1",nil))
held(1); emptyCap(tile("1")); assert(exact("1","ACTIONBUTTON1"))
SetBinding("SHIFT-2","TOGGLEACTIONBARLOCK"); env.event("UPDATE_BINDINGS"); held(2); glyph("2","TOGGLEACTIONBARLOCK"); held(1)
local run,sheath=glyph("R","TOGGLEAUTORUN"),glyph("Z","TOGGLESHEATH")
assert(run~=sheath)
press(tile("Z"),"OnEnter"); assert(GameTooltip:GetText()=="Sheathe/Unsheathe")
held(5); local hidden=glyph("Z","TOGGLEUI"); assert(hidden~=sheath and hidden~=run)
H.openEditor("Z",5); assert(E.dropName:GetText()=="Toggle User Interface" and E.choose.enabled)
drop("Z",810)
assert(not env.cursor and env.overrides["ALT-Z"].target.attrs["*spell1"]==810)
assert(exact("ALT-Z",nil) and exact("F10","TOGGLEUI") and exact("Z","TOGGLESHEATH"))
assert(env.savedBindings[1].TOGGLEUI[1]=="F10")
remove("Z",5); assert(not tile("Z").displayBinding and not tile("Z").displayAction)
held(1); glyph("Z","TOGGLESHEATH")
-- No wildcard or addon override can cause a less-specific native shortcut to be erased.
held(2); drop("Z",812); assert(exact("Z","TOGGLESHEATH") and exact("SHIFT-Z",nil) and not env.overrides.Z)
held(1); glyph("Z","TOGGLESHEATH")
local writes=env.nativeWrites
drop("W",810); assert(env.cursor and exact("W","MOVEFORWARD") and writes==env.nativeWrites)
env.cursor=nil
-- A rejected save restores the previous shortcut and the edit. Retrying succeeds.
env.failSave=true; drop("R",812)
assert(env.cursor and not H.record("R")[1] and exact("R","TOGGLEAUTORUN")); glyph("R","TOGGLEAUTORUN")
assert(table.concat(env.movementBindings.TOGGLEAUTORUN," ")=="R NUMLOCK")
press(tile("R").dropTarget,"OnReceiveDrag"); assert(not env.cursor and exact("R",nil) and exact("NUMLOCK","TOGGLEAUTORUN"))
remove("R",1); assert(not tile("R").displayBinding and not env.overrides.R)
H.db.enabled=false; assert(H.apply() and exact("R",nil))
env.movementBindings=CopyTable(env.savedBindings[1]); env.event("PLAYER_ENTERING_WORLD")
H.db.enabled=true; assert(H.apply()); assert(exact("R",nil) and not tile("R").displayBinding)
SetBinding("R","TOGGLEAUTORUN"); SaveBindings(1); env.event("UPDATE_BINDINGS"); glyph("R","TOGGLEAUTORUN")
-- A legacy ability masks the native shortcut until the user explicitly edits it.
assert(H.put("R",1,{kind="spell",id=812}) and H.apply() and exact("R","TOGGLEAUTORUN"))
env.rejectKey="R"
local ok=H.transferAbility("R",1,"C",1,"move",0,0)
assert(not ok and H.record("R")[1].id==812 and not H.record("C")[1])
assert(exact("C","TOGGLECURRENCY") and exact("R","TOGGLEAUTORUN"))
env.rejectKey=nil
H.setArranging(true); press(tile("R").dropTarget,"OnDragStart"); press(tile("C").dropTarget,"OnReceiveDrag")
assert(not H.record("R")[1] and H.record("C")[1].id==812 and exact("C",nil) and exact("R",nil))
assert(not tile("R").displayBinding); H.setArranging(false)
layout("right"); glyph("J","OTHER_COMMAND"); glyph("M","TOGGLEWORLDMAP")
layout("tartarus"); assert(tile("K1").displayBinding=="ACTIONBUTTON1")
assert(not H.map("K2","1") and exact("1","ACTIONBUTTON1"))
glyph("WD","TOGGLESHEATH")
assert(H.setMovement("WD","TOGGLEAUTORUN") and H.apply()); glyph("WD","TOGGLEAUTORUN")
env.bindingSet=2
env.slots[9]={kind="spell",id=812}; env.pick(9,{"action",9})
press(tile("WD").dropTarget,"OnReceiveDrag")
assert(env.slots[9].id==812 and not env.cursor and not H.record("WD").move)
assert(exact("F8",nil) and exact("Z","TOGGLESHEATH") and env.savedBindings[2] and env.savedBindings[1].TOGGLESHEATH[2]=="F8")
remove("WD",1); assert(not tile("WD").displayBinding)
assert(H.setMovement("K7","FOLLOWTARGET") and H.apply())
assert(tile("K7").displayMove==H.moves.MOVEFORWARD and not tile("K7").displayBinding)
-- A failed save keeps the old primary and alternate and the spell on the cursor.
env.failSave=true; drop("K7",810)
assert(env.cursor and not H.record("K7")[1] and table.concat(env.movementBindings.MOVEFORWARD," ")=="W UP")
press(tile("K7").dropTarget,"OnReceiveDrag")
assert(not env.cursor and exact("W",nil) and exact("UP","MOVEFORWARD") and env.overrides.W.target.attrs["*spell1"]==810)
assert(table.concat(env.savedBindings[2].MOVEFORWARD," ")=="UP" and env.savedBindings[1].MOVEFORWARD[1]=="W")
remove("K7",1)
assert(not env.overrides.W and exact("W",nil) and exact("UP","MOVEFORWARD"))
layout("ansi"); held(1)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
writes=env.nativeWrites; assert(not H.assignAbility("M",1,{kind="spell",id=810}) and env.nativeWrites==writes)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
-- The native binding and the assignment both roll back if a secure rebuild fails.
local apply=H.apply; H.apply=function() H.apply=apply; error("simulated secure rebuild failure") end
assert(not H.assignAbility("M",1,{kind="spell",id=810}))
assert(exact("M","TOGGLEWORLDMAP") and not H.record("M")[1]); glyph("M","TOGGLEWORLDMAP")
print("Passed native glyphs, exact-chord replacement and restoration through WoW, account/character saves, legacy transfers, rollback and protected movement.")
