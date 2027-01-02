-- Keep the same point as the Arrange guides, including asymmetric cuffs
-- and the thumb bar, regardless of which segment owns the saved anchor.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
UIParent:SetSize(3200,1600)
UIParent:SetScale(.78)
env.nativeLayout={layoutName="Center",layoutType=Enum.EditModeLayoutType.Account}
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local function view(w)
    for v in pairs(H.editMode.handles) do
        if v.settings==w and v.root:IsShown() then return v end
    end
    error("Missing bar "..w.id)
end
local function near(a,b)
    assert(math.abs(a-b)<.001,("%.5f expected %.5f"):format(a,b))
end
local function center(w)
    local first,last=view(w),view(w)
    while first.leftBar do first=first.leftBar end
    while last.rightBar do last=last.rightBar end
    last=last.thumbNeighbor or last
    local scale=first.barScale
    local l=first.barX-first.root:GetWidth()*scale/2
    local r=last.barX+last.root:GetWidth()*scale/2
    if first.wrappedLeft and not first.layout.rows then l=l-H.samplerCuff*first.units*scale end
    if last.wrappedRight then
        local endWidth=last.layout.rows and last.layout.wrapWidth-last.layout.width or H.samplerCuff
        r=r+endWidth*last.units*scale
    elseif last.showArtwork then
        r=r+(last.isThumb and .45 or last.layout.isRefill and .25 or last.layout.rows and .18 or 0)*last.units*scale
    end
    return (l+r)/2,first.barY+first.foilOverhang*scale/2
end
local function place(w,x,y)
    local v=view(w)
    local a,b=center(w)
    H.saveViewPosition(v,v.barX+x-a,v.barY+y-b)
end
local function check(w,x,y)
    local cx,cy=center(w)
    near(cx,x); near(cy,y)
end
local function add(id)
    local g=H.db.views[id]
    local anchor=g.widgets[1]
    for i=2,4 do
        local w=H.addWidget(id)
        H.toggleWidgetLayer(g,w,i)
        local p=H.editProfiles.placement(w,true)
        if i<4 then p.dockTo,p.dockSide=anchor.id,i==2 and -1 or 1 end
    end
    assert(H.apply())
    return anchor,g.widgets[4]
end
-- Reset wins even when the owner already has default coordinates.
local main,solo=add("left")
H.resetEditPositions()
assert(H.apply())
assert(not view(main).rightBar and H.viewPosition(view(main)).x==.5)
for i=2,3 do
    local p=H.editProfiles.placement(H.db.views.left.widgets[i],true)
    p.dockTo,p.dockSide=main.id,i==2 and -1 or 1
end
H.positionBars()
place(main,1600,800); place(solo,517,338)
local function verify()
    assert(H.apply())
    assert(view(main).leftBar and view(main).rightBar)
    check(main,1600,800); check(solo,517,338)
end
for _,style in ipairs({"right","both","left","actions","keycaps","unwrapped","outlined","left"}) do
    H.setArtwork(nil,nil,style)
    verify()
    for _,scale in ipairs({.53,1.37,1}) do
        H.setViewScale(view(main).leftBar.settings,scale)
        check(main,1600,800)
        H.setViewScale(solo,scale)
        check(solo,517,338)
    end
end
local outer=view(main).rightBar.settings
H.setArtwork(nil,nil,"right","left");verify()
H.setArtwork(outer,nil,"left");verify()
H.setArtwork(outer,3,"both");verify()
H.setArtwork(outer,3,nil);verify()
H.setArtwork(outer,nil,nil);verify()
H.setArtwork(nil,nil,nil,"left");verify()
-- Two independent groups on each device. The anchor stays in the middle.
assert(H.changeDevice("tartarus","add"))
local pad,other=add("tartarus")
place(pad,1407,633);place(other,2100,1200)
local function pads()
    verify()
    check(pad,1407,633);check(other,2100,1200)
end
H.db.views.tartarus.wheel=false;pads()
H.setThumbMode("hidden");pads()
H.setThumbMode("attached");pads()
H.setThumbMode("detached");pads()
local thumb=H.db.views.tartarus.thumb
place(thumb,860,500)
H.setArtwork(nil,nil,"right");pads();check(thumb,860,500)
H.setThumbMode("attached");pads()
-- Combat defers all geometry changes. The final choices take effect together.
local before=view(pad).root:GetWidth()
env.combat=true;env.event("PLAYER_REGEN_DISABLED")
H.db.views.tartarus.wheel=true
H.setArtwork(nil,nil,"actions")
H.setViewScale(pad,1.22)
H.changed()
assert(H.pending and view(pad).root:GetWidth()==before)
check(pad,1407,633)
env.combat=false;env.event("PLAYER_REGEN_ENABLED")
assert(view(pad).root:GetWidth()>before)
pads()
assert(H.changeDevice("mouse3","add") and H.apply())
local mouse=H.db.views.mouse3.widgets[1]
place(mouse,1963,350)
H.db.views.mouse3.extras=true;pads();check(mouse,1963,350)
H.db.titleBars="hidden";pads();check(mouse,1963,350)
H.db.titleBars="always";pads();check(mouse,1963,350)
assert(H.changeDevice("mouse12","replace"));pads();check(mouse,1963,350)
for _,art in ipairs({"left","right","both","unwrapped","actions","left"}) do
    H.setArtwork(nil,nil,art);pads();check(mouse,1963,350)
end
-- The two hand views keep the same footprint across keyboard layouts.
assert(H.changeDevice("right","add") and H.apply())
local hand=H.db.views.right.widgets[1]
place(hand,2640,928)
for _,layout in ipairs({"AZERTY","QWERTY"}) do
    H.db.keyboardLayout=H.useKeyboardLayout(layout)
    pads();check(hand,2640,928)
end
-- Adding the two end columns should never walk an existing group
-- across the screen. Check both an off-center hand and a snapped set.
for _,id in ipairs({"right","ansi"}) do
    if id=="ansi" then assert(H.changeDevice(id,"add") and H.apply()) end
    local bar,loose=add(id)
    place(bar,1600,800);place(loose,819,443)
    for _,enabled in ipairs({true,false,true}) do
        H.db.views[id].extendedKeys=enabled
        H.useKeyboardLayout(H.db.keyboardLayout)
        assert(H.apply())
        assert(view(bar).leftBar and view(bar).rightBar)
        check(bar,1600,800);check(loose,819,443)
    end
end
-- A reload uses the adjusted profile position exactly once.
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
main,solo=H.db.views.left.widgets[1],H.db.views.left.widgets[4]
pad,other=H.db.views.tartarus.widgets[1],H.db.views.tartarus.widgets[4]
mouse=H.db.views.mouse12.widgets[1]
pads();check(mouse,1963,350)
-- At a screen edge stop at the legal boundary and retain the other axis.
H.saveViewPosition(view(solo),3199,355)
H.setViewScale(solo,1.5)
local v=view(solo)
near(v.barX+(v.root:GetWidth()/2+.18*v.units)*1.5,3200)
near(select(2,center(solo)),355+v.foilOverhang/2)
check(main,1600,800)
print("Preserved settings centers on mixed devices, snapped groups, detached bars, combat, reload and screen edges.")
