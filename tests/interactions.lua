local env=dofile("tests/runtime.lua")
local H={}
for f in io.lines("HandCaster.toc") do if f:match("%.lua$") then assert(loadfile(f))("HandCaster",H) end end
env.nativeLayout={layoutName="Raid",layoutType=1}
env.event("ADDON_LOADED","HandCaster"); env.event("PLAYER_LOGIN")
local function tile(id,layer)
    for _,b in ipairs(env.frames) do
        if b.protected and b.key and b.key.id==id and b.dropTarget and b:IsShown() and b.parent.parent:IsShown() and b.displayLayer==layer then return b end
    end
    error("HUD tile unavailable")
end
local function press(b,which) b.scripts[which or "OnClick"](b) end
local raw={kind="spell",id=810}
env.slots[12]=raw
local first=tile("K1",1)
env.pick(12,{"spell",0,0,810})
assert(first.dropTarget:IsShown() and not env.slots[12])
press(first.dropTarget,"OnReceiveDrag")
assert(env.slots[12]==raw and H.record("K1")[1].id==810 and not env.cursor)
assert(not first.dropTarget:IsShown())
env.pick(12,{"action",12}) -- source slot temporarily emptied by the native pickup
press(tile("K2",1),"OnReceiveDrag")
assert(env.slots[12]==raw and H.record("K2")[1].id==810)
env.pick(12,{"spell",0,"spell"}) -- incomplete cursor metadata, restore and resolve the explicit source
press(tile("K3",1).dropTarget)
assert(env.slots[12]==raw and H.record("K3")[1].id==810)
env.pick(12,{"action",12},true)
press(tile("K4",1).dropTarget)
assert(env.slots[12]==raw and H.record("K4")[1].id==810)
env.pick(12,{"spell",0,0,810}); env.slots[12]={kind="item",id=45}
press(tile("K5",1).dropTarget)
assert(env.cursor and env.slots[12].id==45 and not H.record("K5")[1])
env.cursor=nil; env.event("CURSOR_CHANGED")
H.db.mode="fixed"; H.changed()
env.cursor={"spell",1,0,810}; env.event("CURSOR_CHANGED")
press(tile("K1",2).dropTarget)
assert(H.record("K1")[2].id==810)
H.openEditor("K6",1)
assert(env.categoryName=="HandCaster" and H.editor.body.parent==env.panel and SettingsPanel:IsShown())
assert(H.editor.device.caption:GetText()=="Tartarus V2" and H.editor.layerChoice.caption:GetText()=="Base")
for _,button in ipairs({H.editor.device,H.editor.layerChoice}) do
    assert(button.caret.tex==H.ui.media.."DropdownCaret")
end
H.openSpellPicker()
assert(#H.editor.catalog==2 and H.editor.catalog[1].name=="Flame")
H.editor.search:SetText("ice"); H.editor.search.scripts.OnTextChanged(H.editor.search)
assert(H.editor.spellRows[1].spell.id==812 and not H.editor.spellRows[2]:IsShown())
press(H.editor.spellRows[1])
assert(H.record("K6")[1].id==812 and not H.editor.picker:IsShown())
env.cursor={"spell",1,0,0}; press(H.editor.drop,"OnReceiveDrag")
assert(H.record("K6")[1].id==810 and not env.cursor)
H.editor.appearanceTab.scripts.OnClick(); assert(H.editor.appearance:IsShown() and not H.editor.controls:IsShown())
env.editActive=true; env.snap=true
EventRegistry.callbacks["EditMode.Enter"]()
local base,shift
for v in pairs(H.editMode.handles) do if v.fixed==1 then base=v elseif v.fixed==2 then shift=v end end
assert(base.handle:IsShown() and shift.handle:IsShown() and H.db.locked)
local prior=H.viewPosition(base); local other=H.viewPosition(shift)
env.pointerX=prior.x*1440; env.pointerY=prior.y*900
press(base.handle,"OnDragStart"); env.pointerX=env.pointerX+107; env.pointerY=env.pointerY+62
press(base.handle,"OnUpdate"); press(base.handle,"OnDragStop")
local moved=H.viewPosition(base)
assert(moved.x~=prior.x and moved.y~=prior.y and other.x==H.viewPosition(shift).x)
assert(math.abs((moved.x*1440-720)/20-math.floor((moved.x*1440-720)/20+.5))<.00001)
env.hooks.RevertAllChanges(); assert(H.viewPosition(base).x==prior.x)
H.saveViewPosition(base,320,287); EventRegistry.callbacks["EditMode.SavedLayouts"]()
H.saveViewPosition(base,405,395); env.hooks.RevertAllChanges(); assert(H.viewPosition(base).x==320/1440)
env.editActive=false; EventRegistry.callbacks["EditMode.Exit"](); assert(not base.handle:IsShown())
env.nativeLayout={layoutName="Solo",layoutType=1}; env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(H.viewPosition(base).x==prior.x)
env.nativeLayout={layoutName="Raid",layoutType=1}; env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(H.viewPosition(base).x==320/1440)
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
press(shift.handle,"OnDragStart"); env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not shift.drag and H.pending and not shift.handle:IsShown())
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
print("Passed action-bar copy and restoration, HUD drag/click, Settings picker, native Edit Mode drag, grid, revert, profiles and combat interruption.")
