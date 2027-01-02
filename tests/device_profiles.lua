-- Edit Mode selects devices. The same key can take different actions on the
-- keyboard and V2 Pro without writing to either saved WoW binding set.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local types=Enum.EditModeLayoutType
local manager=EditModeManagerFrame
local pad="tartarusV2Pro"
local source={layoutName="Keypad",layoutType=types.Account}
local other={layoutName="Keypad",layoutType=types.Character}
local copy={layoutName="Keyboard",layoutType=types.Account}
local raw={activeLayout=2,layouts={source,other}}
Enum.EditModePresetLayoutsMeta={NumValues=1}
C_EditMode={GetLayouts=function() return raw end}
manager.layoutInfo={activeLayout=2,layouts={{layoutType=types.Preset},source,other}}
manager.ShowNewLayoutDialog=function() end
manager.MakeNewLayout=function() end
local shortcuts={MOVEFORWARD={"W","UP"},MOVEBACKWARD={"S","DOWN"},STRAFELEFT={"A","LEFT"},
    STRAFERIGHT={"D","RIGHT"},TOGGLEAUTORUN={"R","NUMLOCK"}}
local controls={W="K8",A="K13",S="K14",D="K15",R="K10",F="K16"}
env.movementBindings=CopyTable(shortcuts)
-- A pre-upgrade device list and position-only character layout.
ChocolateBarsDB={layout=pad,devices={pad,"mouse12"},wrapperAnimations=false,
    views={mouse12={disabled=true,widgets={{id="dynamic",x=.5,y=.7,scale=1,opacity=1}},owners={},nextID=1}},positions={Keypad={[pad..":dynamic"]={x=.33,y=.40,scale=.81}}}}
ChocolateBarsCharacterDB={positions={Keypad={[pad..":dynamic"]={x=.54,y=.41,scale=.92}}}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function switch(i,spec)
    raw.activeLayout=i
    if spec then env.event("PLAYER_SPECIALIZATION_CHANGED","player")
    else env.event("EDIT_MODE_LAYOUTS_UPDATED") end
end
local function cast(key,spell)
    local route=env.overrides[key]
    assert(route and route.target and route.target.attrs["*spell1"]==spell,key.." missing spell "..spell)
end
local function native()
    for command,keys in pairs(shortcuts) do
        for _,key in ipairs(keys) do assert(GetBindingAction(key,false)==command,key.." lost "..command) end
    end
    assert(not env.nativeWrites and not next(env.savedBindings))
end
local function keypad()
    native()
    assert(H.db.layout==pad and table.concat(H.live.order,",")==pad..",mouse12")
    assert(H.live.devices.mouse12.disabled and not env.overrides.NUMPAD1)
    for key in pairs(controls) do cast(key,810) end
end
local function keyboard()
    native()
    assert(H.db.layout=="left" and table.concat(H.live.order,",")=="left,mouse12")
    assert(not H.live.devices.mouse12.disabled and not H.live.devices[pad])
    for _,keys in pairs(shortcuts) do assert(not env.overrides[keys[1]]) end
    cast("F",812); cast("NUMPAD1",810)
end
local spell={kind="spell",id=810}
for key,id in pairs(controls) do
    assert(H.live.inputs[id]==key)
    assert(H.assignAbility(id,1,spell))
end
keypad()
-- The copy starts with the source's exact order, selection, enabled flags and size.
env.hooks.ShowNewLayoutDialog(manager,source)
raw.layouts[3]=copy; manager.layoutInfo.layouts[4]=copy
switch(4) -- WoW can notify us before MakeNewLayout finishes.
env.hooks.MakeNewLayout(manager,copy,types.Account,copy.layoutName,false)
EventRegistry.callbacks["EditMode.SavedLayouts"]()
keypad()
local group=H.editProfiles.group()
assert(group[pad..":dynamic"].scale==.81)
H.setViewScale(H.db.views[pad].widgets[1],1.2)
H.openEditor()
local e=H.editor
e.deviceTab.scripts.OnClick(e.deviceTab)
e.studio.selectDevice("mouse12")
assert(e.deviceLabel:GetText()=="Input device  /  Keyboard")
local enable=e.studio.buttons.enable
enable.scripts.OnClick(enable)
assert(H.assignAbility("M1",1,spell))
e.studio.selectDevice(pad)
e.studio.change("left","replace")
assert(H.assignAbility("F",1,{kind="spell",id=812}))
keyboard()
-- The copy's resized list entry now belongs to the replacement keyboard.
assert(group.devices~=H.db.positions.Keypad.devices and group["left:dynamic"].scale==1.2)
assert(H.viewScale(H.db.views.left.widgets[1])==1.2)
assert(H.db.positions.Keypad[pad..":dynamic"].scale==.81)
switch(2,true); keypad()
assert(e.deviceLabel:GetText()=="Input device  /  Keypad")
switch(4); keyboard()
-- Even with the same focused plate, enabled state and membership must rebind.
H.setDeviceEnabled("mouse12",false); assert(H.apply() and not env.overrides.NUMPAD1)
switch(1); assert(not env.overrides.NUMPAD1)
H.setDeviceEnabled("mouse12",true); assert(H.apply()); keyboard()
switch(4); assert(not env.overrides.NUMPAD1)
H.setDeviceEnabled("mouse12",true); assert(H.apply())
switch(1); assert(H.changeDevice("mouse12","remove") and H.apply() and not env.overrides.NUMPAD1)
switch(4); keyboard()
-- A position-only profile for another character inherits the upgrade setup.
switch(3); keypad()
assert(H.editProfiles.group()[pad..":dynamic"].scale==.92)
switch(4); keyboard()
local before=H.live
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
switch(2,true)
assert(H.pending and H.live==before and H.db.layout==pad)
cast("F",812); cast("NUMPAD1",810); assert(not env.overrides.W)
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); keypad()
-- Revert restores device choices, but never rolls back character mappings.
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
assert(H.changeDevice("left","replace") and H.apply() and not env.overrides.W)
env.hooks.RevertAllChanges(); keypad()
EventRegistry.callbacks["EditMode.Exit"](); env.editActive=false
copy.layoutName="Desk"; EventRegistry.callbacks["EditMode.SavedLayouts"]()
assert(H.db.positions.Desk and not H.db.positions.Keyboard)
switch(4); keyboard()
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply()); keyboard()
switch(2); keypad()
assert(H.assignAbility("K8",1,{kind="spell",id=812})); cast("W",812)
switch(3); cast("W",812) -- shared device mappings, separate profile
switch(4); keyboard()
switch(2); assert(H.assignAbility("K8",1,nil)); assert(not env.overrides.W); native()
-- A late profile restores saved state, unless the player explicitly edited
-- the list while waiting for the login layout.
raw=nil; manager.layoutInfo=nil
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply() and H.editProfiles.isWaiting())
raw={activeLayout=4,layouts={source,other,copy}}
env.event("EDIT_MODE_LAYOUTS_UPDATED"); keyboard()
raw=nil
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
assert(H.changeDevice("right","replace") and H.apply())
raw={activeLayout=4,layouts={source,other,copy}}
env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(H.db.layout=="right" and H.live.devices.right and not H.live.devices.left)
switch(2); assert(H.db.layout==pad and H.live.devices.mouse12.disabled); native()
print("Verified Edit Mode device inheritance, layout independence, upgrades, reload, combat, and keyboard and V2 Pro routes without saved binding changes.")
