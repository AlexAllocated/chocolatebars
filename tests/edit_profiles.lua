local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local manager=EditModeManagerFrame
EditModeManagerFrame=nil
local types=Enum.EditModeLayoutType
local preset={}
for i=1,3 do preset[i]={layoutType=types.Preset,layoutName="Preset "..i,layoutIndex=i} end
Enum.EditModePresetLayoutsMeta={NumValues=#preset}
local raid={layoutType=types.Account,layoutName="Raid"}
local personal={layoutType=types.Character,layoutName="Raid"}
local raw
C_EditMode={GetLayouts=function() return raw end}
ChocolateBarsDB={layout="left",locked=false,positions={Raid={["left:dynamic"]={x=.42,y=.52}},
    ["preset:1"]={["left:dynamic"]={x=.15,y=.25,scale=1.1}},
    [3]={["left:dynamic"]={x=.5,y=.24,scale=1}}}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function view(fixed)
    for v in pairs(H.editMode.handles) do if v.root:IsShown() and env.legacyWidgetID(v)==fixed then return v end end
    error("Missing view")
end
local function near(a,b) return math.abs(a-b)<.000001 end
local function check(v,x,y,scale)
    local point=v.root.point
    assert(near(v.root:GetScale(),scale) and near(point[4]*scale,x*UIParent:GetWidth())
        and near(point[5]*scale,y*UIParent:GetHeight()),"incorrect position or scale")
end
local function checkBottomCenter(v)
    check(v,.5,(45+v.root:GetHeight()/2)/UIParent:GetHeight(),1)
end
local function set(v,x,y,scale)
    H.setViewScale(v.settings,scale)
    H.saveViewPosition(v,x*UIParent:GetWidth(),y*UIParent:GetHeight())
end
local dynamic=view()
assert(H.db.locked==nil and not dynamic.header.scripts.OnDragStart and not dynamic.header.scripts.OnDragStop)
-- An appearance edit before layout data arrives must not leak to other profiles
-- or overwrite the active profile's already-saved coordinates.
H.setViewScale(dynamic.settings,.8)
assert(dynamic.settings.scale==1)
raw={activeLayout=4,layouts={raid,personal}}
env.event("EDIT_MODE_LAYOUTS_UPDATED")
check(dynamic,.42,.52,.8)
H.openEditor(); H.editor.widgetTab.scripts.OnClick(); H.editor.layoutPage.scripts.OnClick()
local sizeSlider
for _,f in ipairs(env.all) do if f.kind=="Slider" and f:GetParent()==H.editor.viewSliders then sizeSlider=f; break end end
raw.activeLayout=5; env.event("EDIT_MODE_LAYOUTS_UPDATED")
checkBottomCenter(dynamic); assert(sizeSlider.value==1)
set(dynamic,.7,.61,1.3); assert(H.char.positions.Raid["left:dynamic"].scale==1.3)
raw.activeLayout=1; env.event("EDIT_MODE_LAYOUTS_UPDATED"); check(dynamic,.15,.25,1.1)
-- A saved copy of the old default is still an explicit profile placement.
raw.activeLayout=3; env.event("EDIT_MODE_LAYOUTS_UPDATED"); check(dynamic,.5,.24,1)
raw.activeLayout=2; env.event("EDIT_MODE_LAYOUTS_UPDATED"); checkBottomCenter(dynamic)

-- The engine omits presets, the manager prepends them. Specialization can
-- switch the active profile before the manager's cached index is updated.
EditModeManagerFrame=manager
manager.UpdateLayoutInfo=function() end; manager.MakeNewLayout=function() end; manager.ShowNewLayoutDialog=function() end
manager.layoutInfo={activeLayout=2,layouts={preset[1],preset[2],preset[3],raid,personal}}
EditModePresetLayoutManager={presetLayoutInfo=preset}
env.event("ADDON_LOADED","Blizzard_EditMode")
raw.activeLayout=4; env.event("PLAYER_SPECIALIZATION_CHANGED","player")
check(dynamic,.42,.52,.8); assert(sizeSlider.value==.8)
-- Switching profiles during an Edit Mode drag cancels its unsaved placement.
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
local handle=dynamic.handle
handle.scripts.OnDragStart(handle)
env.pointerX=680; handle.scripts.OnUpdate(handle)
assert(dynamic.drag)
raw.activeLayout=5; env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(not dynamic.drag and not handle.scripts.OnUpdate)
handle.scripts.OnDragStop(handle); check(dynamic,.7,.61,1.3)
raw.activeLayout=4; env.event("EDIT_MODE_LAYOUTS_UPDATED"); check(dynamic,.42,.52,.8)
env.editActive=false; EventRegistry.callbacks["EditMode.Exit"]()
env.widgetLayout(H,true); H.apply()
local base,shift=view(1),view(2)
set(base,.32,.44,.65); set(shift,.68,.57,1.4)
raw.activeLayout=5; env.event("EDIT_MODE_LAYOUTS_UPDATED")
check(base,.29,.2,1); check(shift,.71,.2,1)
set(base,.24,.35,.9)
raw.activeLayout=4; env.event("EDIT_MODE_LAYOUTS_UPDATED")
check(base,.32,.44,.65); check(shift,.68,.57,1.4)
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
base.handle.scripts.OnMouseDown(base.handle,"LeftButton")
base.larger.scripts.OnClick(base.larger)
env.hooks.UpdateLayoutInfo(); assert(base.undo.enabled)
env.hooks.RevertAllChanges(); check(base,.32,.44,.65)
EventRegistry.callbacks["EditMode.Exit"](); env.editActive=false
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
raw.activeLayout=5; env.event("PLAYER_SPECIALIZATION_CHANGED","player")
check(base,.32,.44,.65); assert(H.pending)
H.setViewScale(base.settings,1.05)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
check(base,.24,.35,1.05)
raw.activeLayout=4; env.event("EDIT_MODE_LAYOUTS_UPDATED")
check(base,.32,.44,.65)

-- Rename an inactive character layout, copy the account layout while a
-- different one is selected, then delete and recreate the name from scratch.
personal.layoutName="Solo"; EventRegistry.callbacks["EditMode.SavedLayouts"]()
assert(not H.char.positions.Raid and H.char.positions.Solo["left:1"].scale==1.05)
raw.activeLayout=5; env.event("EDIT_MODE_LAYOUTS_UPDATED")
env.hooks.ShowNewLayoutDialog(manager,raid)
local copied={layoutName="Raid copy",layoutType=types.Account}
raw.layouts[3]=copied; manager.layoutInfo.layouts[6]=copied
EventRegistry.callbacks["EditMode.SavedLayouts"]()
raw.activeLayout=6
env.hooks.MakeNewLayout(manager,copied,types.Account,copied.layoutName,false)
check(base,.32,.44,.65); check(shift,.68,.57,1.4)
set(shift,.81,.5,.55); assert(H.db.positions.Raid["left:2"].scale==1.4)
raw.activeLayout=5; raw.layouts[3]=nil; manager.layoutInfo.layouts[6]=nil
EventRegistry.callbacks["EditMode.SavedLayouts"]()
assert(not H.db.positions["Raid copy"])
raw.layouts[3]=copied; manager.layoutInfo.layouts[6]=copied
raw.activeLayout=6; env.event("EDIT_MODE_LAYOUTS_UPDATED")
check(shift,.71,.2,1)
H.openDB(CopyTable(H.db),CopyTable(H.char)); assert(H.apply())
raw.activeLayout=4; env.event("EDIT_MODE_LAYOUTS_UPDATED")
check(base,.32,.44,.65); check(shift,.68,.57,1.4)
print("Passed login, preset/account/character placements, spec switching, independent layers, undo, copy, rename, deletion and combat deferral.")
