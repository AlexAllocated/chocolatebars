local env=dofile("tests/runtime.lua")
local H={}
for f in io.lines("chocolatebars.toc") do
    if f:match("%.lua$") then assert(loadfile(f))("chocolatebars",H) end
end
env.nativeLayout={layoutName="Center",layoutType=Enum.EditModeLayoutType.Account}
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
env.editActive,env.snap=true,true
EventRegistry.callbacks["EditMode.Enter"]()
local function close(a,b) assert(math.abs(a-b)<.001,a.." ~= "..b) end
local function view(s)
    for v in pairs(H.editMode.handles) do if v.settings==s and v.root:IsVisible() then return v end end
end
local function move(v,x,y)
    local unit=UIParent:GetEffectiveScale()
    local b=v.handle
    env.pointerX,env.pointerY=(v.barX-17)*unit,(v.barY+3)*unit
    b.scripts.OnDragStart(b)
    env.pointerX,env.pointerY=(x-17)*unit,(y+3)*unit
    b.scripts.OnUpdate(b,.016)
end
local function center(v)
    local left,right=v,v
    while left.leftBar do left=left.leftBar end
    while right.rightBar do right=right.rightBar end
    right=right.thumbNeighbor or right
    local l,r=left.root:GetWidth()/2,right.root:GetWidth()/2
    if left.layout.family=="tartarus" then
        if left.wrappedLeft then l=l+H.samplerCuff*left.units end
        if right.wrappedRight then r=r+H.samplerCuff*right.units
        elseif right.layout.isThumb then r=r+.45*right.units end
    elseif right.wrappedRight then r=r+(right.layout.wrapWidth-right.layout.width)*right.units
    else r=r+.18*right.units end
    return (left.barX-l*left.barScale+right.barX+r*right.barScale)/2,v.barY+v.foilOverhang*v.barScale/2
end
local function verify(v,x,y)
    local cx,cy=center(v)
    close(cx,x); close(cy,y)
end
local function guideShown()
    local line=H.editMode.centerGuide
    return line and line:IsVisible() or false
end
local function check(v,x,y)
    local cx,cy=center(v)
    move(v,v.barX+x-cx+3,v.barY+y-cy-3)
    verify(v,x,y)
    assert(guideShown()==(x==UIParent:GetWidth()/2))
    v.handle.scripts.OnDragStop(v.handle)
    assert(not guideShown())
    H.positionBars()
    verify(v,x,y)
end
local w,h=UIParent:GetWidth()/2,UIParent:GetHeight()/2
for _,id in ipairs({"left","tartarusV2Pro"}) do
    H.db.layout=id
    local g=H.viewSettings(id)
    assert(H.apply())
    local v=view(g.widgets[1])
    for _,wrap in ipairs({"left","right","both"}) do
        H.db.wrapSide=wrap; assert(H.apply())
        for _,scale in ipairs({.5,.75,1,1.35,1.5}) do
            H.setViewScale(v.settings,scale)
            check(v,w,h)
            check(v,w+100,h-80)
        end
    end
    local side=H.addWidget(id)
    H.toggleWidgetLayer(g,side,2); assert(H.apply())
    local p=H.viewPosition(view(side))
    p.dockTo,p.dockSide=v.settings.id,-1
    H.positionBars()
    v.smaller.scripts.OnClick(v.smaller)
    close(v.barScale,1.45)
    check(v,w,h)
    check(v,w-100,h+80)
    -- An offset grid must still admit the screen midpoint.
    local grid=EditModeManagerFrame.Grid
    grid.GetEffectiveScale=function() return UIParent:GetEffectiveScale() end
    grid.GetCenter=function() return w+8,h-9 end
    check(v,w,h)
    grid.GetCenter=nil
    -- A real snap to the screen guide stays centered through settings edits.
    for _,side in ipairs({"right","left","both"}) do
        H.setArtwork(nil,nil,side);assert(H.apply())
        verify(v,w,h)
    end
    H.setViewScale(side,.85)
    verify(v,w,h)
    assert(H.apply())
    verify(view(g.widgets[1]),w,h)
end
-- Drag a scaled, offset group from empty space without the grid. The guide
-- belongs to the group's actual midpoint and follows neither cursor nor anchor.
env.editActive,env.snap=false,false
EventRegistry.callbacks["EditMode.Exit"]()
H.setArranging(true)
local v=view(H.viewSettings(H.db.layout).widgets[1])
assert(v.leftBar and v.thumbNeighbor and v.barScale~=1)
local surface=v.moveSurface
local function begin()
    env.pointerX,env.pointerY=v.barX+21,v.barY-33
    surface.scripts.OnDragStart(surface)
    local cx,cy=center(v)
    return function(offset,rise,expected)
        env.pointerX,env.pointerY=v.barX+21+w+offset-cx,v.barY-33+h+rise-cy
        surface.scripts.OnUpdate(surface,.016)
        verify(v,w+expected,h+rise)
        assert(guideShown()==(expected==0))
        cx,cy=center(v)
    end
end
local slide=begin()
local line=H.editMode.centerGuide
assert(guideShown() and line:GetParent()==UIParent and line.mouseEnabled==false)
assert(line.points[1][1]=="TOP" and line.points[2][1]=="BOTTOM")
slide(-20,48,-20)
slide(-9,53,-9)
slide(-7,60,0)
slide(10,76,0)
slide(12,84,12)
slide(7,91,0)
env.mods=4
slide(3,95,3)
env.mods=0
slide(3,97,0)
surface.scripts.OnDragStop(surface)
assert(not guideShown())
H.positionBars(); verify(v,w,h+97)
slide=begin(); slide(5,80,0)
H.setArranging(false); assert(not guideShown())
H.setArranging(true)
slide=begin(); slide(-7,100,0)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not guideShown() and not v.drag)
print("Verified centered guide in Edit Mode and Arrange, scaled group magnet, vertical motion, Alt bypass, release, lock and combat.")
