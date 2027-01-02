local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
UIParent:SetSize(2000,1200)
UIParent:SetScale(.8)
env.nativeLayout={layoutName="Alignment",layoutType=Enum.EditModeLayoutType.Account}
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local edit=H.editMode
local function close(a,b) assert(math.abs(a-b)<.001,a.." ~= "..b) end
local function view(settings)
    for v in pairs(edit.handles) do if v.settings==settings and v.root:IsVisible() then return v end end
end
local function bars(device)
    H.db.layout=device
    local g=H.viewSettings(device)
    for i=2,3 do H.toggleWidgetLayer(g,H.addWidget(device),i) end
    assert(H.apply())
    return view(g.widgets[1]),view(g.widgets[2]),view(g.widgets[3])
end
local surface
local function point(x,y)
    local s=UIParent:GetEffectiveScale()
    env.pointerX,env.pointerY=(x+13)*s,(y-6)*s
end
local function start(v)
    surface=edit.active and v.handle or v.moveSurface
    point(v.barX,v.barY)
    surface.scripts.OnDragStart(surface)
    assert(v.drag)
end
local function move(x,y)
    point(x,y)
    surface.scripts.OnUpdate(surface,.016)
end
local function guides(x,y)
    for _,axis in ipairs({"x","y"}) do
        local line=edit[axis.."Guide"]
        local at
        if axis=="x" then at=x else at=y end
        if at then
            assert(line and line:IsVisible() and not line.mouseEnabled,axis)
            close(line.point[axis=="x" and 4 or 5],at)
        else assert(not line or not line:IsVisible(),axis) end
    end
end
local function drop()
    surface.scripts.OnDragStop(surface)
    guides()
end
H.db.barArtwork="outlined"
local a,b,c=bars("left")
local function cy(v) return v.barY+v.foilOverhang*v.barScale/2 end
H.saveViewPosition(a,401,269); H.saveViewPosition(b,1194,487); H.saveViewPosition(c,755,945)
H.setArranging(true)
-- A column and row from two different bars can engage independently. A small
-- wobble holds the guide. Pulling farther or holding Alt releases it.
start(c)
move(408,480); close(c.barX,401); close(c.barY,487); guides(401,cy(b))
assert(edit.xGuide:GetHeight()>c.barY-a.barY and edit.yGuide:GetWidth()>b.barX-c.barX)
move(411,497); close(c.barX,401); close(c.barY,487); guides(401,cy(b))
move(413,497); close(c.barX,413); close(c.barY,487); guides(nil,cy(b))
env.mods=4; move(405,489); close(c.barX,405); close(c.barY,489); guides()
env.mods=0; move(405,489); drop()
H.positionBars(); close(c.barX,401); close(c.barY,487); assert(not c.dockParent)
-- A grid drag takes precedence over a nearby off-grid alignment.
env.mods=2; start(c); move(402,488)
close(c.barX,400); close(cy(c),math.floor(cy(c)/20+.5)*20); guides()
drop(); env.mods=0
-- With unequal scales each outer edge and the center can be aligned.
H.setViewScale(c.settings,.65)
local function edges(v)
    local w=v.root:GetWidth()*v.barScale/2
    local h=(v.root:GetHeight()-v.foilOverhang)*v.barScale/2
    return w,h
end
local aw,ah=edges(a)
local cw,ch=edges(c)
for _,sign in ipairs({-1,0,1}) do
    local x,y=a.barX+sign*(aw-cw),cy(b)+sign*(ah-ch)-c.foilOverhang*c.barScale/2
    start(c); move(x-4,y+5)
    close(c.barX,x); close(c.barY,y); guides(a.barX+sign*aw,cy(b)+sign*ah)
    drop(); close(c.barX,x); close(c.barY,y)
end
-- The existing screen guide wins over a nearby column and isn't drawn twice.
H.saveViewPosition(a,1004,200); start(c); move(1006,890)
close(c.barX,1000); assert(edit.centerGuide:IsVisible()); guides()
move(1000,890); drop(); assert(not edit.centerGuide:IsVisible())
-- Edit Mode uses the same guides. Docking still wins at an actual seam.
H.setArranging(false)
env.editActive,env.snap=true,false; EventRegistry.callbacks["EditMode.Enter"]()
H.setViewScale(c.settings,1)
H.saveViewPosition(a,352,300)
start(c); move(359,840); close(c.barX,352); guides(352); drop()
start(c); move(a.barX+a.layout.dockPitch*a.units+4,305); drop()
assert(c.dockParent==a)
-- Moving an attached pair uses its outer span, never a segment inside it.
local half=(c.barX-a.barX)/2
start(a); move(b.barX-half+6,964)
close((a.barX+c.barX)/2,b.barX); guides(b.barX)
drop(); assert(c.dockParent==a)
-- A released segment can align with its former group on the very first frame.
start(c); move(a.barX-6,328)
assert(not c.dockParent); close(c.barX,a.barX); guides(a.barX)
drop(); close(c.barX,a.barX)
-- Native Edit Mode snapping still allows bar alignment. Ctrl forces the grid.
env.snap=true
start(c); move(a.barX+6,248); close(c.barX,a.barX); guides(a.barX)
env.mods=2; move(a.barX+6,248); close(c.barX,1000+math.floor((a.barX+6-1000)/20+.5)*20); guides()
drop(); env.mods=0
env.editActive=false; EventRegistry.callbacks["EditMode.Exit"]()
-- The left wrapper and the attached thumb bar contribute to both axes.
H.db.barArtwork="wrapped"
a,b,c=bars("tartarusV2Pro")
H.setViewScale(a.settings,.75)
H.saveViewPosition(a,545,244); H.saveViewPosition(b,1194,863); H.saveViewPosition(c,1640,360)
H.setArranging(true)
local thumb=assert(a.thumbNeighbor)
local left=a.barX-(a.root:GetWidth()/2+H.samplerCuff*a.units)*a.barScale
local right=thumb.barX+(thumb.root:GetWidth()/2+.45*thumb.units)*thumb.barScale
local center=(left+right)/2
-- The moving finger bar has a left wrapper and a bare right wall.
assert(b.layout.isRefill and b.wrappedLeft and not b.wrappedRight)
local offset=(H.samplerCuff-H.refillOverhang)*b.units*b.barScale/2
start(b); move(center+offset+5,907)
close(b.barX-offset,center); guides(center)
H.setArranging(false); guides()
H.setArranging(true); start(b); move(center+offset-4,905); guides(center)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not b.drag); guides()
print("Verified magnetic row and column guides, edge and center alignment, groups, grid, drag cancellation and combat.")
