local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
ChocolateBarsDB={layout="tartarus"}
env.movementBindings={MOVEFORWARD={"W","UP"},MOVEBACKWARD={"S","DOWN"},
    TURNLEFT={"A","LEFT"},TURNRIGHT={"D","RIGHT"},JUMP={"SPACE"},ACTIONBUTTON1={"1"}}
local bear=3411
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo(slot) if slot==1 then return bear,env.stanceSlot==slot,true,bear end end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local rows="12345QWERTASDFGZXCV"
for n=1,#rows do assert(H.live.inputs["K"..n]==rows:sub(n,n)) end
for id,input in pairs({WU="F6",WC="F7",WD="F8",THUMB="B",K20="L",PADN="UP",PADS="DOWN",PADE="RIGHT",PADW="LEFT"}) do
    assert(H.live.inputs[id]==input)
end
assert(not H.live.inputs.PADNE and not next(H.db.inputs.tartarus))
assert(H.cellBinding(H.live.records.K1,1)=="ACTIONBUTTON1")
local spell={kind="spell",id=810}
assert(not H.assignAbility("PADN",2,spell) and not H.assignAbility("PADNE",1,spell))
H.openEditor("PADNE",1)
local E=H.editor
assert(not E.choose.enabled and not E.mapping:IsShown() and E.inputLabel:GetText():find("UP + RIGHT",1,true))
H.openEditor("K7",1)
assert(E.choose.enabled and E.drop.enabled and not E.mapping:IsShown())
assert(E.inputLabel:GetText():find("W",1,true))
E.more.scripts.OnClick(E.more)
for _,row in ipairs(E.menuRows) do
    if row:IsVisible() then assert(row.caption:GetText()~="Unbind physical input") end
end
assert(not H.map("K7","F9") and not H.map("K7",nil) and H.live.inputs.K7=="W")
env.cursor={"spell",0,0,810}; E.drop.scripts.OnReceiveDrag(E.drop)
assert(not env.cursor and env.overrides.W.target.attrs["*spell1"]==810)
assert(GetBindingAction("W",false)=="MOVEFORWARD" and GetBindingAction("UP",false)=="MOVEFORWARD")
assert(env.overrides["SHIFT-UP"].move=="MOVEFORWARD" and not H.record("K7").replacedMovementInput)
assert(H.assignAbility("K7",1,nil) and not env.overrides.W)
assert(not env.nativeWrites and not next(env.savedBindings)); env.event("PLAYER_ENTERING_WORLD")
H.db.layout="left"; assert(H.apply() and not env.overrides.W and GetBindingAction("W",false)=="MOVEFORWARD")
H.db.layout="tartarus"; assert(H.apply())
-- Shift+W owns only its exact chord. A later Bear Form assignment owns plain W.
env.event("UPDATE_BINDINGS")
assert(H.cellMovement(H.live.records.K7,1,0)=="MOVEFORWARD")
assert(H.assignAbility("K7",2,spell) and GetBindingAction("W",false)=="MOVEFORWARD")
assert(H.assignAbility("K7",2,nil))
assert(H.assignAbility("K7",1,spell,bear) and GetBindingAction("W",false)=="MOVEFORWARD")
assert(H.cellMovement(H.live.records.K7,1,0)=="MOVEFORWARD" and H.cellAction(H.live.records.K7,1,bear).id==spell.id)
assert(H.assignAbility("K7",1,nil,bear) and not env.overrides.W and GetBindingAction("UP",false)=="MOVEFORWARD")
-- Previous captures and click-only settings give way to the shipping profile at startup.
local account={version=2,layout="tartarus",keypadPreset="factory",inputs={tartarus={K7="F9",WU=false}}}
local character={version=1,assignments={tartarus={K7={[1]=spell,legacyClickOnly=true,replacedMovementInput="W"}}}}
assert(SetBinding("W","MOVEFORWARD")); H.refreshNativeBindings()
assert(H.openDB(account,character) and H.apply() and GetBindingAction("W",false)=="MOVEFORWARD")
assert(not next(account.inputs.tartarus) and H.live.inputs.K7=="W" and env.overrides.W.target)
assert(not env.overrides.F9 and not H.map("PADNE","F10"))
-- Re-dropping the already mapped spell upgrades the previous local override.
assert(H.assignAbility("K7",1,spell) and GetBindingAction("W",false)=="MOVEFORWARD")
assert(not H.record("K7").replacedMovementInput and GetBindingAction("UP",false)=="MOVEFORWARD")
assert(SetBinding("MOUSEWHEELUP","CAMERAZOOMIN") and SetBinding("MOUSEWHEELDOWN","CAMERAZOOMOUT"))
assert(SetBinding("BUTTON3","TOGGLEAUTORUN") and SetBinding("F6","TARGETSELF"))
H.refreshNativeBindings(); assert(H.apply())
for _,id in ipairs({"WU","WC","WD"}) do assert(H.assignAbility(id,1,spell)) end
for n=6,8 do assert(env.overrides["F"..n].target.attrs["*spell1"]==spell.id) end
assert(GetBindingAction("F6",false)=="TARGETSELF")
for token,command in pairs({MOUSEWHEELUP="CAMERAZOOMIN",MOUSEWHEELDOWN="CAMERAZOOMOUT",BUTTON3="TOGGLEAUTORUN"}) do
    assert(not env.overrides[token] and GetBindingAction(token,false)==command)
end
H.db.layout="left"; assert(H.apply()); H.openEditor("F",1)
assert(E.mapping:IsVisible() and H.map("F","F9") and H.apply() and not env.overrides.F7)
print("Verified fixed Synapse inputs, read-only settings, protected stick corners, finger and wheel assignments, independent mouse bindings and saved assignments.")
