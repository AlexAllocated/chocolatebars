-- Run the shipped animation drivers, without advancing combat-protected buttons.
local env=dofile("tests/runtime.lua")
local H,carton,paper={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
    if file=="UI/Components/Confectionery.lua" then carton=env.frames[#env.frames] end
    if file=="UI/Components/WrapperPeel.lua" then paper=env.frames[#env.frames] end
end
local function tick(driver,n)
    for _=1,n do
        if driver.scripts.OnUpdate then driver.scripts.OnUpdate(driver,.05) end
    end
end
ChocolateBarsDB={layout="mouse12",wrapSide="both",hudOpacity=.51,titleBars="hidden"}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local group=H.db.views.mouse12
local function view(w)
    for v in pairs(H.editMode.handles) do if v.root:IsShown() and v.settings==w then return v end end
end
local main=view(group.widgets[1])
assert(main and main.sculpture.liner:IsShown())
local function tools(v)
    assert(v.arrange.point[4]+v.arrange:GetWidth()/2 < v.layout.width*v.units)
    assert(v.settingsButton.point[4]==-2 and v.flavorButton.point[4]==-2)
end
assert(main.wrappedRight)
tools(main)
assert(env.screenAlpha(main.root)==.51)
env.event("PLAYER_ENTERING_WORLD",false,true)
assert(main.header:IsVisible())
assert(env.screenAlpha(main.root)==.51)
tick(paper,8)
assert(H.hasCartons() and not main.peeling and main.carton.frame:IsVisible())
assert(env.screenAlpha(main.root)==.51)
local lid=main.carton
assert(main.header:IsVisible())
local top,left=lid.frame.point[5],lid.frame.point[4]
local closed=lid.cover:GetHeight()
local function checkHinge()
    assert(env.screenAlpha(lid.frame)==.51)
    local h=(lid.cover:IsShown() and lid.cover or lid.inside):GetHeight()
    local y=-lid.seal.point[5]
    assert(y>h*692/816 and y+lid.seal:GetHeight()<h*789/816)
    assert(lid.seal.point[4]+lid.seal:GetWidth()<(lid.cover:GetWidth()-lid.name:GetWidth())/2+lid.name.point[4])
    assert(lid.frame.point[5]==top and lid.frame.point[4]==left)
    assert(lid.cover.point[1]=="TOPLEFT" and lid.cover.point[3]=="TOPLEFT" and lid.cover.point[5]==0)
    assert(lid.inside.point[1]=="BOTTOMLEFT" and lid.inside.point[3]=="TOPLEFT" and lid.inside.point[5]==0)
end
checkHinge()
tick(carton,18)
assert(#env.sounds==0 and lid.cover:GetHeight()==closed)
tick(carton,3)
checkHinge()
assert(lid.cover:GetHeight()<closed)
tick(carton,9)
checkHinge()
assert(lid.cover:GetHeight()<closed*.85)
tick(carton,6)
checkHinge()
assert(lid.inside:IsShown() and not lid.cover:IsShown())
assert(#env.sounds==1 and env.sounds[1].path:match("Unbox%-Cardboard02%-V25%.ogg$"))
tick(carton,15)
assert(not H.hasCartons() and not main.carton.frame:IsShown() and env.screenAlpha(main.root)==.51)
assert(not main.header:IsVisible() and not main.titleOwner)
group.follow=true
local child=H.addWidget("mouse12")
H.toggleWidgetLayer(group,child,2)
local place=H.editProfiles.placement(child,true)
place.dockTo=main.settings.id; place.dockSide=1
child.theme="mint"
assert(H.apply())
H.openEditor()
local E=H.editor
E.deviceTab.scripts.OnClick(E.deviceTab)
E.studio.buttons.replay.scripts.OnClick(E.studio.buttons.replay)
local side=assert(view(child))
assert(main.rightBar==side and side.leftBar==main)
assert(side.carton.cover.tex~=main.carton.cover.tex)
assert(math.abs(main.carton.x+main.carton.w-main.layout.width-side.carton.x)<.001)
assert(not side.sculpture[1]:IsShown() and not main.sculpture[2]:IsShown())
tick(carton,21)
assert(#env.sounds==2)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not H.hasCartons() and not main.carton.frame:IsShown() and not side.carton.frame:IsShown())
env.combat=false;env.event("PLAYER_REGEN_ENABLED")
H.setBarVolume("tear",0)
E.studio.buttons.replay.scripts.OnClick(E.studio.buttons.replay);tick(carton,50)
assert(#env.sounds==2)
H.setBarVolume("tear",.5)
H.setBarSounds(false)
E.studio.buttons.replay.scripts.OnClick(E.studio.buttons.replay);tick(carton,50)
assert(#env.sounds==2)
H.setBarSounds(true)
H.setWrapperAnimations(false)
H.selectTheme("espresso")
assert(not H.hasCartons())
E.studio.buttons.replay.scripts.OnClick(E.studio.buttons.replay)
tick(carton,24)
assert(H.hasCartons() and #env.sounds==3)
H.setWrapperAnimations(false)
assert(not H.hasCartons() and env.sounds[3].stopFade)
for _,plate in ipairs(H.mouseOrder) do
    H.changeDevice(plate,"replace")
    assert(H.apply())
    local v=assert(view(H.db.views[plate].widgets[1]))
    tools(v)
    for _,p in ipairs(H.ui.themeOrder) do
        H.selectTheme(p.id)
        H.carton(v,"replay")
        assert(v.sculpture.mouse.tex==H.ui.media..p.artwork.."Mouse"..v.layout.mouse..".blp")
        assert(v.carton.cover.tex==H.ui.media..p.artwork.."Box.blp")
        assert(v.carton.name.text==p.name)
        for i=1,3 do
            assert(v.carton.foil.tint[i]==p.foilColor[i])
            assert(v.sculpture.liner.tint[i]==p.foilColor[i])
        end
        if p.id=="neapolitan" then
            for i,k in ipairs(v.layout.keys) do
                local b=v.tiles[i]
                local band=H.ui.keyBand(k.id,k.row)
                assert(b.band==band)
                assert(b.pressedCap.tex==H.ui.media.."NeapolitanPieces.blp")
                local uv=b.pressedCap.texCoord
                local cell=math.floor(math.min(uv[1],uv[2])*8)+8*math.floor((uv[3]-.5)*8)
                assert(cell==(band=="Strawberry" and 24 or band=="Vanilla" and 25 or 0))
                if plate=="mouse12" then
                    assert((band or "Cocoa")==({"Cocoa","Vanilla","Strawberry"})[(i-1)%3+1])
                end
            end
        end
    end
end
-- Style selections must play while arranging just like paper peels. A new
-- choice during takeoff replaces the whole box and starts from a closed lid.
H.changeDevice("mouse3","replace")
local g=H.db.views.mouse3
local v=assert(view(g.widgets[1]))
H.setWrapperAnimations(true)
H.setArranging(true)
H.selectTheme("peppermintbark")
H.refreshEditor("style")
local c=v.carton
assert(H.hasCartons() and c.frame:IsShown() and c.cover.tex:find("PeppermintBarkBox",1,true))
c.cover.loading=true
tick(carton,24)
assert(c.t==0 and c.cover:GetHeight()==c.frame:GetHeight() and not c.heard)
c.cover.loading=false
tick(carton,31)
assert(c.t>1.5 and c.cover:GetHeight()<c.frame:GetHeight())
H.setFlavor(nil,nil,"cherry","mouse3")
assert(c.t==0 and c.cover:GetHeight()==c.frame:GetHeight())
assert(c.cover.tex:find("ChocolateCherryBox",1,true))
tick(carton,40)
assert(c.sides[1].tip:IsVisible() and c.sides[2].tip:IsVisible() and c.tab:GetAlpha()==0)
assert(c.sides[1].tip.point[4]+c.sides[1].tip:GetWidth()<c.sides[2].tip.point[4])
H.setArranging(false)
H.finishWrapperPeels()

local function clean()
    assert(not c.frame:IsShown() and not H.hasCartons())
    for _,t in ipairs(c.loose) do assert(not t:IsShown()) end
end
clean()
-- Joined segments release only their exposed sides, with one shared snap.
H.setArtwork(nil,nil,"unwrapped","mouse3")
assert(H.apply())
local neighbor=assert(v.rightBar)
local n=#env.sounds
H.carton(v,"replay")
H.carton(neighbor,"replay")
assert(c.sides[1].release and not c.sides[2].release)
assert(not neighbor.carton.sides[1].release and neighbor.carton.sides[2].release)
neighbor.carton.foil.loading=true
tick(carton,26)
assert(c.t==0 and neighbor.carton.t==0 and #env.sounds==n)
neighbor.carton.foil.loading=false
tick(carton,46)
assert(#env.sounds==n+2)
H.finishWrapperPeels()
clean()
local function checkMarks()
    for i,side in ipairs(c.sides) do
        local plate=side.release and side.cuff or v.sculpture[i]
        local mark=side.release and side.logo or v.sculpture["logo"..i]
        local x=(mark.point[4]-plate.point[4])/plate:GetWidth()
        local width=mark:GetWidth()/plate:GetWidth()
        local y=(plate.point[5]-mark.point[5])/plate:GetHeight()
        assert(x>.1 and x+width<.9 and width>.55)
        assert(y>.40 and y+mark:GetHeight()/plate:GetHeight()<.60)
    end
end
g.follow=false
for _,choice in ipairs({"both","left","right","unwrapped","keycaps","outlined","actions"}) do
    for _,reverse in ipairs({false,true}) do
        for _,extras in ipairs({false,true}) do
            g.mirror,g.extras=reverse,extras
            H.setArtwork(nil,nil,choice,"mouse3")
            assert(H.apply())
            assert(view(g.widgets[1])==v and v.carton==c)
            local x,y=v.tiles[1].point[4],v.tiles[1].point[5]
            local s=#env.sounds
            H.carton(v,"replay")
            assert(c.t==0 and c.frame:IsVisible() and c.cover:IsShown())
            assert(c.sides[1].cuff:IsShown()==not v.wrappedLeft)
            assert(c.sides[2].cuff:IsShown()==not v.wrappedRight)
            assert(c.foil:IsShown()==not v.wrapped and c.board:IsShown()==not v.wrapped)
            assert(c.preview:IsShown()==not v.showArtwork)
            checkMarks()
            if not v.showArtwork then
                local mold=reverse and H.layouts.mouse3.reverse or H.layouts.mouse3
                assert(math.abs(c.a+mold.keys[1].x-v.layout.keys[1].x)<.001)
                assert(math.abs(c.oy+mold.keys[1].y-v.layout.keys[1].y)<.001)
            end
            tick(carton,34)
            assert(c.frame:IsVisible() and #env.sounds==s+1)
            local a,b=c.sides[1].cuff.point,c.sides[2].cuff.point
            tick(carton,12)
            checkMarks()
            if not v.wrappedLeft then assert(c.sides[1].cuff.point[4]<a[4]) end
            if not v.wrappedRight then assert(c.sides[2].cuff.point[4]>b[4]) end
            if choice=="both" then assert(#env.sounds==s+1)
            else assert(#env.sounds==s+2 and env.sounds[s+2].path:find("BarBreak",1,true)) end
            if not v.wrapped then
                local y1=c.foil.point[5]
                tick(carton,6)
                assert(c.foil.point[5]<y1 and c.foil:GetAlpha()<1 and c.rail:GetAlpha()==0)
            end
            assert(v.tiles[1].point[4]==x and v.tiles[1].point[5]==y)
            tick(carton,24)
            clean()
        end
    end
end
print("Carton playback, Arrange theme changes, shared cues, combat, 28 presentation cases and 192 casts passed.")
