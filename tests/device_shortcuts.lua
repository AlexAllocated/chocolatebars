-- Move a displaced WoW command in one Edit Mode layout, including over
-- the native binding used by the other device. Never save either WoW set.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local bear=3411
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo(slot) return bear,env.stanceSlot==slot,true,bear end
local pad="tartarusV2Pro"
local account=Enum.EditModeLayoutType.Account
local raw={activeLayout=1,layouts={{layoutName="Pad",layoutType=account},{layoutName="Desk",layoutType=account}}}
Enum.EditModePresetLayoutsMeta={NumValues=0}
C_EditMode={GetLayouts=function() return raw end}
EditModeManagerFrame.layoutInfo=raw
env.movementBindings={MOVEFORWARD={"W","UP"},TOGGLEAUTORUN={"R","NUMLOCK"},TOGGLEBACKPACK={"SHIFT-W"}}
ChocolateBarsDB={layout=pad,wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function switch(index)
    raw.activeLayout=index; env.event("EDIT_MODE_LAYOUTS_UPDATED")
end
local function native()
    assert(not env.nativeWrites and not next(env.savedBindings))
    assert(GetBindingAction("W",false)=="MOVEFORWARD" and GetBindingAction("UP",false)=="MOVEFORWARD")
    assert(GetBindingAction("R",false)=="TOGGLEAUTORUN" and GetBindingAction("NUMLOCK",false)=="TOGGLEAUTORUN")
    assert(GetBindingAction("SHIFT-W",false)=="TOGGLEBACKPACK")
end
local function held(name)
    local command=assert(H.displacedAbility(nil))
    assert(command.kind=="binding" and command.id==name)
end
local function empty(key)
    assert(env.overrides[key].target.attrs["*type1"]=="" and not env.overrides[key].move)
end
local function option(id,layer,name)
    H.openEditor(id,layer)
    local editor=H.editor
    editor.more.scripts.OnClick(editor.more)
    for _,b in ipairs(editor.menuRows) do
        if b:IsShown() and b.caption:GetText()==name then b.scripts.OnClick(b); return end
    end
    error("Missing option "..name)
end
local spell={kind="spell",id=810}
assert(H.live.inputs.K8=="W" and H.live.inputs.K11=="T")
env.cursor={"spell",0,0,810}
assert(H.receiveCursor("K8",1,0)); held("MOVEFORWARD")
assert(env.overrides.W.target.attrs["*spell1"]==810 and not env.overrides["SHIFT-W"])
native()
-- An invalid destination leaves the command on the cursor.
assert(not H.receiveCursor("PADNE",1,0)); held("MOVEFORWARD")
assert(H.receiveCursor("K11",1,0) and not H.isDraggingAbility())
assert(env.overrides.T.move=="MOVEFORWARD" and H.cellMovement(H.live.records.K11,1)=="MOVEFORWARD")
assert(H.assignAbility("K8",1,nil)); empty("W"); native()
assert(not H.cellMovement(H.live.records.K8,1) and not H.cellBinding(H.live.records.K8,1))
assert(not env.overrides["SHIFT-W"] and H.cellBinding(H.live.records.K8,2)=="TOGGLEBACKPACK")
assert(H.assignNative("K10",1,"TOGGLEWORLDMAP") and env.overrides.R.move=="TOGGLEWORLDMAP")
switch(2); assert(H.changeDevice("left","replace") and H.apply())
assert(not env.overrides.W and not env.overrides.T and not env.overrides.R)
assert(H.cellMovement(H.live.records.W,1)=="MOVEFORWARD" and H.cellBinding(H.live.records.R,1)=="TOGGLEAUTORUN")
assert(not H.assignNative("W",1,"TOGGLEAUTORUN"))
assert(H.assignNative("T",1,"TOGGLEBACKPACK")); native()
switch(1); assert(H.db.layout==pad)
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
empty("W"); assert(env.overrides.T.move=="MOVEFORWARD" and env.overrides.R.move=="TOGGLEWORLDMAP")
option("K8",1,"Restore inherited binding")
assert(not env.overrides.W and H.cellMovement(H.live.records.K8,1)=="MOVEFORWARD")
option("K10",1,"Leave empty on this device"); empty("R")
option("K10",1,"Restore inherited binding"); assert(not env.overrides.R)
option("K11",1,"Restore inherited binding"); assert(not env.overrides.T)
-- Moving a CB spell onto a shortcut also picks it up. Escape leaves the
-- old shortcut available again on removing the spell.
assert(H.assignAbility("K9",1,spell))
assert(H.transferAbility("K9",1,"K10",1,"swap",0,0)); held("TOGGLEAUTORUN")
H.cancelAbilityDrag(); assert(H.assignAbility("K10",1,nil) and not env.overrides.R)
assert(H.placeAbility("K10",1,spell,0)); held("TOGGLEAUTORUN")
assert(H.receiveCursor("K8",2,0)); held("TOGGLEBACKPACK")
assert(H.receiveCursor("K9",2,0) and not H.isDraggingAbility())
assert(env.overrides["SHIFT-W"].move=="TOGGLEAUTORUN" and env.overrides["SHIFT-E"].move=="TOGGLEBACKPACK")
assert(H.assignAbility("K10",1,nil)); empty("R"); native()
switch(2); assert(env.overrides.T.move=="TOGGLEBACKPACK" and not env.overrides["SHIFT-W"] and not env.overrides.R)
switch(1); empty("R")
-- A stance spell masks only its form. An editable local command and
-- its secure Base fallback must stay aligned.
assert(H.assignNative("K9",1,"TOGGLEWORLDMAP"))
assert(H.placeAbility("K9",1,spell,bear) and not H.isDraggingAbility())
local record=H.live.records.K9
assert(H.cellBinding(record,1,0)=="TOGGLEWORLDMAP" and not H.cellBinding(record,1,bear))
assert(H.cellAction(record,1,bear)==spell or H.cellAction(record,1,bear).id==spell.id)
local found
for _,plan in ipairs(H.bindingPlan(H.live.layout,H.live.inputs,H.live.records)) do
    if plan.key=="E" then found=plan end
end
assert(found and found.baseCommand=="TOGGLEWORLDMAP" and found.stances[bear].id==810)
assert(H.assignAbility("K9",1,nil,bear) and env.overrides.E.move=="TOGGLEWORLDMAP")
-- Leave an explicit empty on a modifier while the native Base is unbound.
assert(H.clearShortcut("K9",2,H.shortcutAt("K9",2))); empty("SHIFT-E")
assert(env.overrides.E.move=="TOGGLEWORLDMAP")
assert(H.restoreInherited("K9",2) and not env.overrides["SHIFT-E"])
H.db.enabled=false; assert(H.apply() and not next(env.overrides)); native()
print("Verified V2 Pro and keyboard shortcut isolation, chained displacements, explicit empty, restore, reload and disable.")
