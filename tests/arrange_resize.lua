local env=dofile("tests/runtime.lua")
local H={}
local cursorTexture
function SetCursor(texture) cursorTexture=texture end
local nwse=[[Interface\Cursor\UI-Cursor-SizeRight.crosshair]]
local nesw=[[Interface\Cursor\UI-Cursor-SizeLeft.crosshair]]
for f in io.lines("chocolatebars.toc") do
    if f:match("%.lua$") then assert(loadfile(f))("chocolatebars",H) end
end
env.nativeLayout={layoutName="Solo",layoutType=Enum.EditModeLayoutType.Account}
ChocolateBarsDB={layout="left",titleBars="hidden",wrapperAnimations=false,barArtwork="outlined"}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function near(a,b) assert(math.abs(a-b)<.0001,tostring(a).." differs from "..tostring(b)) end
local function view(settings)
    for v in pairs(H.editMode.handles) do if v.root:IsVisible() and v.settings==settings then return v end end
end
local function begin(v,corner)
    assert(v.arrangeFrame:IsVisible())
    local grip=v.arrangeFrame.grips[corner or "BOTTOMRIGHT"]
    env.pointerX,env.pointerY=700,410
    grip.scripts.OnDragStart(grip)
    return assert(H.editMode.resize)
end
local function move(r,delta,ctrl)
    env.pointerX,env.pointerY=r.x+delta*r.width*UIParent:GetEffectiveScale(),r.y+delta*r.height*UIParent:GetEffectiveScale()
    env.mods=ctrl and 2 or 0
    r.grip.scripts.OnUpdate(r.grip,.016)
end
local function finish(r)
    r.grip.scripts.OnDragStop(r.grip)
    env.mods=0
    assert(not H.editMode.resize and not r.grip.readout:IsVisible())
end
local g=H.viewSettings("left")
local side=H.addWidget("left")
H.toggleWidgetLayer(g,side,2); assert(H.apply())
local a,b=view(g.widgets[1]),view(side)
H.saveViewPosition(a,850,500)
-- The leftmost grip can represent an anchor to its right.
local p=H.viewPosition(b)
p.dockTo,p.dockSide=a.settings.id,-1
H.positionBars()
assert(not a.header:IsVisible() and b.dockRoot==a)
H.setArranging(true)
assert(a.header:IsVisible() and b.header:IsVisible() and a.titleDraggable and H.live.titleBars=="hidden")
assert(not a.arrangeFrame or not a.arrangeFrame:IsShown())
local grips=b.arrangeFrame.grips
for name,texture in pairs({TOPLEFT=nwse,BOTTOMRIGHT=nwse,TOPRIGHT=nesw,BOTTOMLEFT=nesw}) do
    local grip=grips[name]
    grip.scripts.OnEnter(grip); assert(cursorTexture==texture)
    grip.scripts.OnLeave(grip); assert(not cursorTexture)
end
local corner=grips.BOTTOMRIGHT
env.cursor={"spell",0,0,810}
corner.scripts.OnEnter(corner); assert(not cursorTexture and GetCursorInfo()=="spell")
ClearCursor(); env.event("CURSOR_CHANGED"); assert(cursorTexture==nwse)
env.cursor={"item",117}; env.event("CURSOR_CHANGED"); assert(not cursorTexture and GetCursorInfo()=="item")
ClearCursor(); env.event("CURSOR_CHANGED")
local r=begin(b)
corner.scripts.OnLeave(corner); assert(cursorTexture==nwse)
grips.TOPRIGHT.scripts.OnEnter(grips.TOPRIGHT); assert(cursorTexture==nwse)
grips.TOPRIGHT.scripts.OnLeave(grips.TOPRIGHT); assert(cursorTexture==nwse)
env.advanceTimers(43); assert(H.arranging)
move(r,.137)
near(a.barScale,1.137); near(b.barScale,a.barScale); near(H.viewScale(a.settings),1)
near(b.barX-b.root:GetWidth()*b.barScale/2,r.fixedX)
near(b.barY+(b.root:GetHeight()/2+20)*b.barScale,r.fixedY)
assert(r.grip.readout.text:GetText()=="Size 114%")
move(r,.137,true); near(a.barScale,1.15)
move(r,.137,false); near(a.barScale,1.137)
move(r,1,true); near(a.barScale,1.5)
move(r,-.8); near(a.barScale,.5)
move(r,.137,true); finish(r)
assert(not cursorTexture)
near(H.viewScale(b.settings),1.15); assert(b.dockRoot==a)
-- All four handles must preserve the opposite corner, even for a non-left anchor.
for _,c in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
    r=begin(b,c)
    assert(r.grip:GetFrameLevel()>b.moveSurface:GetFrameLevel() and r.grip:GetFrameLevel()<b.tiles[1].dropTarget:GetFrameLevel())
    local left=c:find("LEFT")
    local top=c:find("TOP")
    local dx,dy=left and -1 or 1,top and 1 or -1
    env.pointerX=r.x+dx*math.abs(r.width)*.05
    env.pointerY=r.y+dy*math.abs(r.height)*.05
    r.grip.scripts.OnUpdate(r.grip,.016)
    near(a.barScale,1.2)
    local endView=left and a or b
    near(endView.barX-dx*endView.root:GetWidth()*.6,r.fixedX)
    near(a.barY-(top and a.root:GetHeight()/2-a.foilOverhang or -a.root:GetHeight()/2-20)*1.2,r.fixedY)
    r.grip.scripts.OnEnter(r.grip)
    move(r,0,true); finish(r)
    assert(cursorTexture==r.grip.cursorTexture)
    r.grip.scripts.OnLeave(r.grip); assert(not cursorTexture)
end
-- Empty space moves the whole group, even when grabbed on a child.
local surface=a.moveSurface
assert(surface:IsVisible() and surface.mouseEnabled and surface.dragButton=="LeftButton")
assert(surface:GetFrameLevel()<a.tiles[1].dropTarget:GetFrameLevel() and surface:GetFrameLevel()<a.arrange:GetFrameLevel())
local x,y=a.barX,a.barY
env.pointerX,env.pointerY=x,y
surface.scripts.OnDragStart(surface)
env.advanceTimers(32)
assert(a.drag and H.arranging)
env.pointerX,env.pointerY=x+65,y+40
surface.scripts.OnUpdate(surface,.016)
surface.scripts.OnDragStop(surface)
near(a.barX,x+65); near(b.barY,y+40); assert(b.dockRoot==a and not a.drag)
local function moveByBackground(child,root)
    local area=child.moveSurface
    local oldX,oldY=root.barX,root.barY
    local dx,dy=child.barX-oldX,child.barY-oldY
    env.pointerX,env.pointerY=child.barX,child.barY
    area.scripts.OnDragStart(area)
    assert(root.drag and not child.drag and root.drag.surface==area)
    env.pointerX,env.pointerY=env.pointerX-50,env.pointerY+32
    env.mods=4
    area.scripts.OnUpdate(area,.016)
    assert(child.dockRoot==root)
    area.scripts.OnDragStop(area)
    env.mods=0
    assert(not root.drag and not area.scripts.OnUpdate and not area.dragOwner)
    H.positionBars()
    near(root.barX,oldX-50); near(root.barY,oldY+32)
    near(child.barX-root.barX,dx); near(child.barY-root.barY,dy)
    assert(child.dockRoot==root)
end
moveByBackground(b,a)
b.moveSurface.scripts.OnDragStart(b.moveSurface); H.setArranging(false)
assert(not a.drag and not b.moveSurface.scripts.OnUpdate and b.dockRoot==a)
H.setArranging(true)
a.tiles[1].dropTarget.scripts.OnDragStart(a.tiles[1].dropTarget)
assert(not a.drag and not H.editMode.resize)
H.cancelAbilityDrag()
env.advanceTimers(29); assert(H.arranging)
corner.scripts.OnEnter(corner); assert(cursorTexture==nwse)
env.advanceTimers(1); assert(not cursorTexture and not H.arranging and not surface:IsVisible() and not b.arrangeFrame:IsShown() and not b.header:IsVisible())
H.db.titleBars="hover"; assert(H.changeDevice("tartarusV2Pro","replace") and H.apply())
g=H.viewSettings(H.db.layout)
local base,thumb=view(g.widgets[1]),view(g.thumb)
near(base.barScale,1.15); near(thumb.barScale,1.15)
assert(not thumb.header:IsVisible())
H.setArranging(true)
assert(base.header:IsVisible() and thumb.header:IsVisible())
assert(not thumb.arrangeFrame or not thumb.arrangeFrame:IsShown())
assert(thumb.moveSurface:IsVisible())
local third=H.addWidget(H.db.layout)
H.toggleWidgetLayer(g,third,3); assert(H.apply())
local extra=view(third)
thumb=view(g.thumb)
assert(extra.moveSurface:IsVisible() and extra.moveSurface.point[1]=="BOTTOMRIGHT")
assert(extra.arrangeFrame:IsVisible() and extra.header:IsVisible())
r=begin(base,"TOPLEFT"); move(r,-.2); finish(r)
near(thumb.barScale,.95); near(base.barScale,.95)
H.saveViewPosition(base,580,360)
moveByBackground(thumb,base)
assert(H.thumbMode()=="attached")
-- Only the thumb title peels this bar off in Arrange.
env.pointerX,env.pointerY=thumb.barX,thumb.barY
thumb.header.scripts.OnDragStart(thumb.header)
env.pointerX,env.pointerY=1100,580
thumb.header.scripts.OnDragStop(thumb.header)
assert(H.thumbMode()=="detached" and thumb.dockRoot==thumb)
r=begin(thumb); move(r,.21); finish(r); near(thumb.barScale,1.21); near(base.barScale,.95)
-- Changing Edit Mode profiles must not commit the old drag to the new one.
r=begin(base); move(r,.4)
env.nativeLayout.layoutName="Raid"; H.layoutSwitched()
assert(not H.editMode.resize and not cursorTexture); near(base.barScale,1)
env.nativeLayout.layoutName="Solo"; H.layoutSwitched()
near(base.barScale,.95)
r=begin(base); move(r,.13); near(base.barScale,1.08)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not cursorTexture and not H.arranging and not H.editMode.resize and not base.arrangeFrame:IsShown())
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
near(base.barScale,.95); assert(not base.header:IsVisible())
print("Verified diagonal hover and resize cursors, four corners, background dragging, forced titles, continuous and Ctrl resizing, independent thumb bar, snapped anchors, idle lock, combat and profile interruption.")
