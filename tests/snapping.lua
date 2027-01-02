local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.nativeLayout={layoutName="Raid",layoutType=Enum.EditModeLayoutType.Account}
ChocolateBarsDB={layout="left"}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function bars() return H.viewSettings(H.db.layout) end
local function view(settings)
    for v in pairs(H.editMode.handles) do if v.root:IsShown() and v.settings==settings then return v end end
end
local function add(layer)
    local s=H.addWidget(H.db.layout); assert(s.scale==1)
    H.toggleWidgetLayer(bars(),s,layer); assert(H.apply()); return s
end
local function close(a,b) assert(math.abs(a-b)<.001, a.." ~= "..b) end
-- Measure from the actual deck anchor to the bottom of the molded body.
local function chocolateBottom(v)
    return v.barY+(v.root:GetHeight()/2+v.deck.point[5]-(v.showArtwork and H.moldHeight(v.layout) or v.layout.height)*v.units)*v.barScale
end
local function drag(bar,x,y)
    env.pointerX,env.pointerY=bar.barX,bar.barY
    bar.handle.scripts.OnDragStart(bar.handle)
    env.pointerX,env.pointerY=x,y; bar.handle.scripts.OnUpdate(bar.handle)
end
local function release(bar) bar.handle.scripts.OnDragStop(bar.handle) end
local baseSetting=bars().widgets[1]; local child=add(2); local third=add(3)
local base,side,tail=view(baseSetting),view(child),view(third)
assert(baseSetting.scale==1 and H.wrapSide()=="left")
assert(not base.tornLeft and base.tornRight and base.rightFlap.texCoord[3]==.5)
assert(base.rollLeft:IsShown() and base.rollLeft.texCoord[3]==.5)
assert(base.rollRight:IsShown() and base.rollRight.texCoord[3]==0)
close(base.rollBody.point[4]+base.rollBody:GetWidth(),base.rollRight.point[4])
close(base.rollRight.point[4]+base.rollRight:GetWidth(),(base.layout.keys[#base.layout.keys].x+base.layout.keys[#base.layout.keys].w-.2675)*base.units)
-- Keep long localized labels inside their own bar and expose the full name on hover.
local shiftName=H.layers[2].name
H.layers[2].name=string.rep("Long layer ",5); H.refreshHUD()
assert(side.title:GetText()==H.layers[2].name and side.title:GetWidth()<side.title:GetStringWidth())
local labelEnd=side.header.point[4]+side.title.point[4]+side.title:GetWidth()
local gearStart=side.arrange.point[4]-side.arrange:GetWidth()/2+side.settingsButton.point[4]-side.settingsButton:GetWidth()
assert(labelEnd<gearStart)
side.header.scripts.OnEnter(side.header)
assert(GameTooltip:GetText()==H.layers[2].name)
side.header.scripts.OnLeave(side.header)
H.layers[2].name=shiftName; H.refreshHUD()

H.openEditor(); local E=H.editor; E.widgetTab.scripts.OnClick()
E.widgetRows[2].scripts.OnClick(E.widgetRows[2]); E.globalTab.scripts.OnClick(); E.bg.scripts.OnClick(E.bg)
E.menuRows[3].scripts.OnClick(E.menuRows[3]); E.widgetTab.scripts.OnClick()
assert(H.db.wrapSide=="both" and side.wrappedLeft and side.wrappedRight and side.topHem:IsShown() and side.bottomHem:IsShown())
assert(not side.tornLeft and not side.tornRight and side.rollLeft:IsShown() and side.rollRight:IsShown())
assert(side.leftStamp:IsShown() and side.rightStamp:IsShown())
assert(E.previewArt.leftStamp:IsShown() and E.previewArt.rightStamp:IsShown())
-- Title dragging also works before Blizzard's Edit Mode selection handles exist.
H.setArranging(true)
local function titleDrag(v,x,y)
    env.pointerX,env.pointerY=v.barX,v.barY
    v.header.scripts.OnDragStart(v.header)
    assert(v.drag and v.drag.surface==v.header)
    env.pointerX,env.pointerY=x,y
    v.header.scripts.OnUpdate(v.header)
end
local function titleRelease(v) v.header.scripts.OnDragStop(v.header) end
local function sound(name)
    local last=env.sounds[#env.sounds]; assert(last.path==H.ui.media..name..".ogg" and last.channel=="SFX")
end
H.saveViewPosition(base,410,405); H.saveViewPosition(side,880,595)
local titlePitch=36*base.layout.dockPitch
local silent=#env.sounds
titleDrag(side,base.barX+titlePitch,base.barY)
assert(side.dockParent==base and not base.arrange:IsShown() and side.arrange:IsShown() and tail.arrange:IsShown())
titleRelease(side); sound("BarJoin-Foley02"); assert(#env.sounds==silent+1)
assert(not side.header.scripts.OnClick and not base.header.scripts.OnClick)
assert(not base.settingsButton:IsShown() and side.settingsButton:IsShown() and tail.settingsButton:IsShown())
local chosen,chosenBar; local openEditor=H.openEditor
H.openEditor=function(_,layer,bar) chosen,chosenBar=layer,bar end
side.settingsButton.scripts.OnClick(); assert(chosen==1 and chosenBar==base.settings)
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
side.settingsButton.scripts.OnClick(); assert(chosen==2 and chosenBar==side.settings)
env.mods=0; env.event("MODIFIER_STATE_CHANGED"); H.openEditor=openEditor
assert(base.header:GetWidth()>base.title:GetStringWidth()+60)
titleDrag(base,base.barX+43,base.barY+15); titleRelease(base)
close(side.barX-base.barX,titlePitch); assert(#env.sounds==silent+1)
-- Grab the child's background and join the pair to a third bar. The preview
-- changes the root, but the original anchor still owns the gesture at release.
do
    H.saveViewPosition(tail,308,632)
    local bg=side.moveSurface
    env.pointerX,env.pointerY=side.barX,side.barY
    bg.scripts.OnDragStart(bg)
    env.pointerX,env.pointerY=tail.barX+2*titlePitch,tail.barY
    bg.scripts.OnUpdate(bg)
    assert(side.dockRoot==tail and side.dockParent==base and base.drag)
    bg.scripts.OnDragStop(bg)
    assert(not base.drag and not bg.scripts.OnUpdate and H.viewPosition(base).dockTo==tail.settings.id)
    local before=#env.sounds
    local area=base.moveSurface
    env.pointerX,env.pointerY=base.barX,base.barY
    area.scripts.OnDragStart(area)
    env.pointerX,env.pointerY=base.barX+62,base.barY-85
    area.scripts.OnUpdate(area); area.scripts.OnDragStop(area)
    close(tail.barX,370); close(tail.barY,547)
    close(side.barX-tail.barX,2*titlePitch)
    assert(#env.sounds==before and base.dockParent==tail and side.dockParent==base)
    titleDrag(base,453,420); titleRelease(base)
    assert(not base.dockParent and side.dockParent==base and #env.sounds==before+1)
    silent=silent+2
end
titleDrag(side,side.barX+85,side.barY+65); titleRelease(side); sound("BarBreak-Foley01")
assert(side.settingsButton:IsShown() and base.settingsButton:IsShown())
assert(not side.dockParent and side.arrange:IsShown() and base.arrange:IsShown() and #env.sounds==silent+2)
-- Free placement uses the same body edge in both wrapper states and preserves
-- it when the HUD is rebuilt from the saved profile.
H.setViewScale(side.settings,1.25)
titleDrag(side,side.barX,-100); titleRelease(side)
close(chocolateBottom(side),0)
close(side.root.clampInsets[4],side.deck:GetHeight()-H.moldHeight(side.layout)*side.units)
assert(side.rollBody:IsShown() and side.root.clampInsets[4]>0)
env.setArtwork(H,"unwrapped"); assert(not side.rollBody:IsShown())
titleDrag(side,side.barX,50); titleRelease(side)
close(chocolateBottom(side),0)
assert(H.apply()); close(chocolateBottom(side),0)
env.setArtwork(H,"wrapped"); H.setViewScale(side.settings,1)
-- Ctrl overrides another bar's magnet, previews the native grid and saves that same point.
env.snap=false; env.mods=2
local step=EditModeManagerFrame.Grid.gridSpacing
titleDrag(side,base.barX+titlePitch+2,base.barY-2); env.event("MODIFIER_STATE_CHANGED")
local dx=(side.layout.wrapWidth-side.layout.width)*side.units*side.barScale/2
local dy=side.foilOverhang*side.barScale/2
local gx=720+math.floor((env.pointerX+dx-720)/step+.5)*step-dx
local gy=450+math.floor((env.pointerY+dy-450)/step+.5)*step-dy
assert(not side.dockParent); close(side.barX,gx); close(side.barY,gy)
titleRelease(side); close(H.viewPosition(side).x*1440,gx); close(H.viewPosition(side).y*900,gy)
-- The lowest reachable intersection can lie inside the former foil margin.
local minimum=side.barY-chocolateBottom(side)
local gridY=450+math.ceil((minimum+dy-450)/step)*step-dy
titleDrag(side,side.barX,-100); titleRelease(side)
close(side.barY,gridY); assert(chocolateBottom(side)>=0)
-- A hidden Blizzard grid can have its own origin and effective scale.
local grid=EditModeManagerFrame.Grid
grid.GetCenter=function() return 370,190 end
grid.GetEffectiveScale=function() return 2 end
titleDrag(side,1460,870); titleRelease(side)
close((side.barX+dx-740)/(2*step),math.floor((side.barX+dx-740)/(2*step)+.5))
close((side.barY+dy-380)/(2*step),math.floor((side.barY+dy-380)/(2*step)+.5))
assert(side.barX+side.root:GetWidth()/2+(side.layout.wrapWidth-side.layout.width)*36<=1440)
grid.GetCenter=nil; grid.GetEffectiveScale=nil
local priorAPI,priorEnum=C_EditMode,Enum.EditModeAccountSetting
EditModeManagerFrame.Grid=nil; Enum.EditModeAccountSetting={GridSpacing=9}
C_EditMode={GetAccountSettings=function() return {{setting=9,value=30}} end}
titleDrag(side,811,514); titleRelease(side); close(side.barX+dx,810); close(side.barY+dy,510)
C_EditMode=priorAPI; Enum.EditModeAccountSetting=priorEnum; EditModeManagerFrame.Grid=grid
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
titleDrag(side,975,700)
env.advanceTimers(45)
assert(H.arranging and side.drag)
titleRelease(side); env.advanceTimers(29)
assert(H.arranging and not side.drag)
env.advanceTimers(1)
assert(not H.arranging and not side.header.scripts.OnDragStart)
H.setArranging(true)
local saved=CopyTable(H.viewPosition(side))
titleDrag(side,930,701); H.setArranging(false)
assert(not side.drag and not side.header.scripts.OnDragStart and not side.header.scripts.OnUpdate)
close(H.viewPosition(side).x,saved.x); close(H.viewPosition(side).y,saved.y)
H.setArranging(true); titleDrag(side,900,660)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not side.drag and not H.arranging and not side.header.scripts.OnUpdate)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
close(H.viewPosition(side).x,saved.x); close(H.viewPosition(side).y,saved.y)

H.saveViewPosition(base,410,405); H.saveViewPosition(side,880,595); H.saveViewPosition(tail,1110,650)
H.setViewScale(child,.75); assert(side.barScale==.75)
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
-- Each real row ends as far inside the right sleeve as the opposite row begins on the left.
local leftKeys=H.layouts.left.keys
for row=0,3 do
    local last=leftKeys[row*5+5]
    local oppositeFirst=leftKeys[(3-row)*5+1]
    close(H.layouts.left.wrapWidth-last.x-last.w,oppositeFirst.x)
end
close(H.layouts.left.dockPitch,5)
local pitch=36*H.layouts.left.dockPitch
drag(side,base.barX+pitch+6,base.barY-4)
assert(side.dockParent==base and not H.viewPosition(side).dockTo)
assert(base.wrappedLeft and not base.wrappedRight and side.wrappedRight and not side.wrappedLeft)
assert(base.topHem:IsShown() and side.bottomHem:IsShown() and not side.cutLeft:IsShown())
assert(base.leftStamp:IsShown() and not base.rightStamp:IsShown())
assert(side.rightStamp:IsShown() and not side.leftStamp:IsShown())
assert(base.leftStamp.tex==side.rightStamp.tex)
H.selectLayerTheme(2,"mint"); assert(base.leftStamp:IsShown() and side.rightStamp:IsShown())
assert(base.leftStamp.tex~=side.rightStamp.tex)
H.selectLayerTheme(2,nil); assert(base.leftStamp:IsShown() and side.rightStamp:IsShown())
assert(base.leftStamp.tex==side.rightStamp.tex)
assert(base.rollBody:IsShown() and side.rollBody:IsShown())
assert(not base.tornRight and not side.tornLeft)
assert(not base.rollRight:IsShown() and not side.rollLeft:IsShown())
local overlap=base.rollBody.point[4]+base.rollBody:GetWidth()-side.rollBody.point[4]-pitch
close(overlap*base.deck:GetEffectiveScale(),1.1)
local rollY=-base.rollLeft.point[5]
local lastKey=base.layout.keys[#base.layout.keys]
assert(rollY>(lastKey.y+lastKey.h)*36)
close(rollY+base.rollLeft:GetHeight(),H.deviceHeight(base.layout)*36)
close(side.barX-base.barX,pitch); close(side.barScale,1); close(side.barY,base.barY)
release(side); assert(H.viewPosition(side).dockTo==baseSetting.id and H.viewPosition(side).dockSide==1)
-- A single artwork change removes or restores the outer edges across the row.
env.setArtwork(H,"unwrapped")
assert(not side.wrappedRight and not side.endRight:IsShown() and not base.topHem:IsShown())
assert(not side.rollBody:IsShown() and not base.rollRight:IsShown() and not side.rightStamp:IsShown())
env.setArtwork(H,"wrapped")
assert(base.topHem:IsShown() and side.rollBody:IsShown() and not base.tornRight)
drag(tail,side.barX+pitch,side.barY); release(tail)
assert(tail.dockParent==side and side.leftBar==base and side.rightBar==tail)
assert(tail.settingsButton:IsVisible() and not side.settingsButton:IsVisible() and not base.settingsButton:IsVisible())
H.openEditor("F",2); tail.settingsButton.scripts.OnClick()
assert(E.globalTab.selected and E.globalPages.appearance:IsVisible() and E.bg:IsVisible())
assert(not base.arrange:IsShown() and not side.arrange:IsShown() and tail.arrange:IsShown())
assert(not side.wrappedLeft and not side.wrappedRight and side.topHem:IsShown())
assert(side.printMark.point[2]==side.title)
assert(not side.leftStamp:IsShown() and not side.rightStamp:IsShown())
assert(side.headerPaper:IsShown() and not side.leftFlap:IsShown() and not side.rightFlap:IsShown())
assert(side.headerPaper.kind=="Texture" and #side.tiles==#side.layout.keys)
local tile=side.tiles[1]
local position,attrs=tile.point,CopyTable(tile.attrs)
env.combat=true; env.setArtwork(H,"unwrapped")
assert(H.pending and side.headerPaper:IsShown() and side.arrange.seal:IsShown())
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
assert(base.topHem:IsShown() and side.topHem:IsShown() and tail.bottomHem:IsShown())
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
assert(tile.point==position and tile.attrs.type==attrs.type)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not side.headerPaper:IsShown()); env.setArtwork(H,"wrapped")
drag(base,base.barX+54,base.barY+45); release(base)
close(tail.barX-base.barX,2*pitch); close(tail.barY,base.barY)
side.larger.scripts.OnClick(side.larger); close(base.barScale,1.05); close(tail.barX-base.barX,2*pitch*1.05)
side.undo.scripts.OnClick(side.undo); close(base.barScale,1)
drag(side,850,675); release(side)
assert(not side.dockParent and tail.dockParent==side and side.wrappedLeft)
close(side.barScale,.75); close(tail.barX-side.barX,pitch*.75)
side.undo.scripts.OnClick(side.undo); assert(side.dockParent==base and tail.dockRoot==base)
-- Snap from the opposite direction and bypass the magnet with Alt.
drag(tail,base.barX-pitch,base.barY); release(tail)
assert(tail.dockParent==base and base.leftBar==tail and H.viewPosition(tail).dockSide==-1)
env.mods=4; drag(tail,base.barX-pitch+3,base.barY); release(tail); env.mods=0
assert(not tail.dockParent and not H.viewPosition(tail).dockTo)
env.nativeLayout={layoutName="Solo",layoutType=Enum.EditModeLayoutType.Character}; env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(not base.rightBar and side.wrappedLeft and side.wrappedRight)
env.nativeLayout={layoutName="Raid",layoutType=Enum.EditModeLayoutType.Account}; env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(side.dockParent==base)
H.openDB(CopyTable(H.db),CopyTable(H.char)); assert(H.apply())
base,side=view(bars().widgets[1]),view(bars().widgets[2])
assert(side.dockParent==base and side.wrappedRight)
-- Temporarily emptying the anchor of a dependent bar restores the visible
-- end. Reassigning the layer reattaches it at its profile's stored pitch.
local tailSetting=bars().widgets[3]; tail=view(tailSetting)
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
drag(tail,side.barX+pitch,side.barY); release(tail)
local originalSide=side.settings
H.toggleWidgetLayer(bars(),originalSide,2); assert(H.apply())
tail=view(tailSetting); assert(tail and not view(originalSide) and not tail.dockParent)
H.toggleWidgetLayer(bars(),originalSide,2); assert(H.apply())
side,tail=view(originalSide),view(tailSetting); assert(tail.dockParent==side)
UIParent:SetSize(1700,1000); env.event("DISPLAY_SIZE_CHANGED")
close(tail.barX-base.barX,2*pitch)
env.combat=true; env.event("PLAYER_REGEN_DISABLED"); env.mods=1; env.event("MODIFIER_STATE_CHANGED")
close(side.barX-base.barX,pitch); assert(side.dockParent==base)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
H.removeWidget(bars(),2); assert(H.apply())
side=view(tailSetting)
assert(not side.dockParent and not H.viewPosition(side).dockTo)
H.resetEditPositions(); H.apply()
assert(not side.dockParent and side.topHem:IsShown())
for _,id in ipairs({"right","ansi","tartarus"}) do
    H.db.wrapSide=nil; H.db.layout=id; assert(H.apply())
    local a=view(bars().widgets[1]); local s=add(2); local b=view(s)
    assert(a.barScale==1 and b.barScale==1 and a.wrappedLeft and not a.wrappedRight)
    assert(a.headerPaper:IsShown() and a.arrange.seal:IsShown())
    assert(a.title:GetText()=="Base" and b.title:GetText()==shiftName)
    assert(a.headerPaper.texCoord[3]==0)
    assert(not a.tornLeft and a.tornRight==not a.thumbNeighbor)
    if id=="tartarus" then
        assert(not a.rightFlap:IsShown() and a.headerPaper.tex:match("SamplerThumbHeader%.blp$") and a.rollBody:IsShown())
    else
        assert(a.rollLeft:IsShown() and a.rollRight:IsShown())
        assert(a.rollLeft.texCoord[3]==.5)
        assert(a.rollRight.texCoord[3]==0)
    end
    H.db.barArtwork="keycaps"; assert(H.apply()); assert(not a.headerPaper:IsShown() and a.rail:IsShown())
    assert(a.title:GetText()=="Base" and b.title:GetText()==shiftName)
    H.db.barArtwork="wrapped"; assert(H.apply()); assert(a.headerPaper:IsShown() and not a.rail:IsShown())
    env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
    H.saveViewPosition(a,530,410)
    if id~="tartarus" then
        H.db.wrapSide="both"; assert(H.apply())
        assert(a.leftStamp:IsShown() and a.rightStamp:IsShown())
        for _,stamp in ipairs({a.leftStamp,a.rightStamp}) do
            local x,y=stamp.point[4]/a.units,-stamp.point[5]/a.units
            local w,h=stamp:GetWidth()/a.units,stamp:GetHeight()/a.units
            assert(w>=.8 and math.abs(w-h)<.001)
            if stamp==a.leftStamp then
                assert(x>=.32 and y>=3.28 and y+h<=H.moldHeight(a.layout)*.90-.06)
            else
                assert(x+w<=a.layout.wrapWidth-.29 and y>=.05 and y+h<=(a.layout.artID=="left" and .99 or .90))
            end
            for _,key in ipairs(a.layout.keys) do
                assert(x+w<=key.x or key.x+key.w<=x or y+h<=key.y or key.y+key.h<=y,
                    id.." wrapper logo overlaps "..key.id)
            end
        end
        -- Snap at first contact with the outside paper. The padding disappears,
        -- the row pitch stays the same and pulling away restores the chocolate.
        drag(b,a.barX+36*(a.layout.wrapWidth-.042),a.barY); release(b)
        assert(b.dockParent==a and not a.wrappedRight)
        assert(a.leftStamp:IsShown() and b.rightStamp:IsShown())
        assert(not a.rightStamp:IsShown() and not b.leftStamp:IsShown())
        close(b.barX-a.barX,36*a.layout.dockPitch)
        if id=="right" then
            -- Both hems meet the same straight edge on the outer bar of the group.
            for _,hem in ipairs({b.topHem,b.bottomHem}) do
                assert(hem:IsShown())
                close(hem.point[4]+hem:GetWidth(),(b.layout.wrapWidth-.021)*36)
            end
        end
        drag(b,b.barX+36,b.barY); release(b)
        assert(not b.dockParent and a.wrappedRight)
        assert(a.leftStamp:IsShown() and a.rightStamp:IsShown())
        assert(b.leftStamp:IsShown() and b.rightStamp:IsShown())
        close(a.rightFlap.point[4]+a.rightFlap:GetWidth(),(a.layout.wrapWidth-.021)*36)
        close(a.arrange.point[4]+a.arrange:GetWidth()/2,a.rightFlap.point[4]+a.rightFlap:GetWidth()-2)
        assert(#a.layout.keys==#a.tiles or not a.tiles[#a.layout.keys+1]:IsShown())
    end
    drag(b,a.barX+36*a.layout.dockPitch,a.barY); release(b)
    assert(b.dockParent==a and not b.wrappedLeft)
    assert(not a.endRight:IsShown(),"a snap never carries a second, flat inner sleeve")
    for _,tex in ipairs({a.shell,a.rightShell,a.endRight,b.cutLeft,b.topHem,b.bottomHem}) do
        assert(tex.snapToPixelGrid==false and tex.texelBias==0)
    end
    H.setViewScale(a.settings,.75)
    drag(a,a.barX,-100); release(a)
    close(chocolateBottom(a),0); close(chocolateBottom(b),0)
    if id=="tartarus" then close(chocolateBottom(view(bars().thumb)),0) end
    H.db.barArtwork="keycaps"; assert(H.apply())
    drag(a,a.barX,-100); release(a)
    close(chocolateBottom(a),0); close(a.root.clampInsets[4],0)
    H.db.barArtwork="wrapped"; assert(H.apply())
    H.removeWidget(bars(),2); assert(H.apply() and not a.rightBar)
    if id=="tartarus" then
        H.db.wrapSide="both"; assert(H.apply())
        assert(a.headerPaper:IsShown() and a.shell:IsShown() and a.rightShell:IsShown())
    end
end
print("Passed both snap directions, three-bar chains, scale matching, default size, hems, global artwork, undo, removal, Alt bypass, combat, profiles and reload on all devices.")
