-- Replacing an entry carries its placement in the current Edit Mode layout.
-- Exercise the actual device menu path and the pooled, snapped HUD frames.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local pad,hand,mouse="tartarusV2Pro","left","mouse12"
local types=Enum.EditModeLayoutType
local raw={activeLayout=1,layouts={{layoutName="Desk",layoutType=types.Account},
    {layoutName="Desk",layoutType=types.Character}}}
Enum.EditModePresetLayoutsMeta={NumValues=0}
C_EditMode={GetLayouts=function() return raw end}
EditModeManagerFrame.layoutInfo=raw
UIParent:SetScale(.78)
UIParent:SetSize(2600,1400)
ChocolateBarsDB={layout=pad,wrapperAnimations=false,positions={Desk={
    ["tartarusV2Pro:dynamic"]={x=.4,y=.26,scale=.8},["left:dynamic"]={x=.82,y=.67,scale=1.15},
}}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function near(actual,expected)
    assert(math.abs(actual-expected)<.001,("%.5f expected %.5f"):format(actual,expected))
end
local function view(id,n)
    local bar=H.db.views[id].widgets[n or 1]
    for v in pairs(H.editMode.handles) do
        if v.root:IsShown() and v.settings==bar then return v end
    end
    error("No visible bar for "..id)
end
local function bounds(id,n)
    local v=view(id,n)
    local a=v.dockRoot
    local p=H.viewPosition(a)
    assert(not p.centerOnSwap and p.scale==v.barScale)
    local c=assert(H.editMode.captureCenters()[p])
    return {x=c.x,y=c.y,w=c.right-c.left,h=c.top-c.bottom,scale=v.root:GetScale()}
end
local function check(id,expected,n)
    local now=bounds(id,n)
    near(now.x,expected.x); near(now.y,expected.y); near(now.scale,expected.scale)
end
local function place(id,x,y,scale,n)
    local v=view(id,n)
    H.setViewScale(v.settings,scale)
    local old=bounds(id,n)
    local anchor=v.dockRoot
    H.saveViewPosition(anchor,anchor.barX+x-old.x,anchor.barY+y-old.y)
    check(id,{x=x,y=y,scale=scale},n)
end
local function setup(id,anchor)
    local group=H.db.views[id]
    for i=2,4 do H.toggleWidgetLayer(group,H.addWidget(id),i) end
    -- Different segments anchor the two devices. Ctrl is an independent bar.
    for i=1,3 do
        if i~=anchor then
            local p=H.editProfiles.placement(group.widgets[i],true)
            local side=i<anchor and -1 or 1
            p.dockTo,p.dockSide=group.widgets[i-side].id,side
        end
    end
end
local function switch(index)
    raw.activeLayout=index
    env.event("EDIT_MODE_LAYOUTS_UPDATED")
end
local function replace(id)
    H.editor.studio.change(id,"replace")
    assert(H.db.layout==id)
end
setup(pad,1); setup(hand,2)
H.setArtwork(nil,nil,"right",hand)
assert(H.apply())
assert(view(pad,3).thumbNeighbor)
assert(H.changeDevice(mouse,"add") and H.apply())
place(mouse,2180,920,.73)
H.focusDevice(pad)
place(pad,1260,435,.8)
place(pad,524,960,.64,4)
local bar,solo,other=bounds(pad),bounds(pad,4),bounds(mouse)
-- A character layout with the same name must not share the account slot.
switch(2)
place(pad,814,670,1.12)
local personal=bounds(pad)
switch(1)
H.openEditor()
H.editor.deviceTab.scripts.OnClick(H.editor.deviceTab)
H.editor.studio.selectDevice(pad)
replace(hand)
assert(table.concat(H.activeDevices(),",")==hand..","..mouse)
assert(view(hand).dockRoot==view(hand,2) and view(hand,2).rightBar==view(hand,3))
check(hand,bar); check(hand,solo,4); check(mouse,other)
-- The new device can be moved and resized. A second swap uses that position.
place(hand,1398,515,.91)
bar=bounds(hand)
H.editor.studio.selectDevice(mouse); H.editor.studio.selectDevice(hand)
check(mouse,other); check(hand,bar)
switch(2); check(pad,personal)
switch(1); check(hand,bar)
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
check(hand,bar); check(hand,solo,4)
replace(pad)
check(pad,bar); check(pad,solo,4); check(mouse,other)
assert(view(pad,3).thumbNeighbor)
-- Combat defers the actual layout. No intermediate frame may move.
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
local x=view(pad).barX
assert(H.changeDevice(hand,"replace"))
H.changed()
assert(H.pending and view(pad).barX==x)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
check(hand,bar); check(hand,solo,4); check(mouse,other)
-- A wider, taller replacement stops exactly at an edge on the affected axis.
local size=bounds(hand)
place(hand,2600-size.w/2,600,size.scale)
replace(pad)
local atRight=bounds(pad)
near(atRight.x+atRight.w/2,2600); near(atRight.y,600); near(atRight.scale,size.scale)
replace(hand)
place(hand,1200,1400-size.h/2,size.scale)
replace(pad)
local atTop=bounds(pad)
near(atTop.x,1200); near(atTop.y+atTop.h/2,1400); near(atTop.scale,size.scale)
-- At the opposite corner leave room for the wrapper crimp and foil roll.
replace(hand)
place(hand,size.w/2,size.h/2+view(hand).foilOverhang*size.scale,size.scale)
replace(pad)
local atCorner=bounds(pad)
local first=view(pad)
near(atCorner.x-atCorner.w/2,.108*first.units*size.scale)
near(atCorner.y-atCorner.h/2,first.foilOverhang*size.scale)
-- Preserve scale until even centering on screen cannot fit the whole group.
replace(hand)
place(hand,1300,650,1.25)
UIParent:SetSize(1100,900); H.positionBars()
local narrow=bounds(hand)
replace(pad)
local smaller=bounds(pad)
assert(smaller.scale<1.25 and smaller.scale>=H.minViewScale and smaller.w<=1100)
near(smaller.x,math.max(smaller.w/2,math.min(narrow.x,1100-smaller.w/2)))
assert(view(pad,3).thumbNeighbor.barScale==smaller.scale)
check(pad,smaller)
UIParent:SetSize(2600,1400); H.positionBars()
-- Adding the vacated type creates an independent entry. It must not reuse
-- the active anchor, and selecting either entry must not transfer placement.
local kept=bounds(pad)
assert(H.changeDevice(hand,"add") and H.apply())
local added=bounds(hand)
assert(math.abs(added.x-kept.x)>1 or math.abs(added.y-kept.y)>1)
place(hand,1800,360,.95)
H.focusDevice(pad); check(pad,kept); check(mouse,other)
switch(2); check(pad,personal)
print("Device replacement kept group centers, scales and profile isolation through swaps, edges, Add, combat and reload.")
