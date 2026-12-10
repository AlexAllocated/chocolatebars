local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.nativeLayout={layoutName="Raid",layoutType=Enum.EditModeLayoutType.Account}
HandCasterDB={layout="left"}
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
local function drag(bar,x,y)
    env.pointerX,env.pointerY=bar.barX,bar.barY
    bar.handle.scripts.OnDragStart(bar.handle)
    env.pointerX,env.pointerY=x,y; bar.handle.scripts.OnUpdate(bar.handle)
end
local function release(bar) bar.handle.scripts.OnDragStop(bar.handle) end
local baseSetting=bars().widgets[1]; local child=add(2); local third=add(3)
local base,side,tail=view(baseSetting),view(child),view(third)
assert(baseSetting.scale==1 and H.wrapSide(baseSetting,"left")=="left")
-- Keep long localized labels inside their own bar and expose the full name on hover.
local shiftName=H.layers[2].name
H.layers[2].name=string.rep("Long layer ",5); H.refreshHUD()
assert(side.title:GetText()==H.layers[2].name and side.title:GetWidth()<side.title:GetStringWidth())
side.header.scripts.OnEnter(side.header)
assert(GameTooltip:GetText()==H.layers[2].name)
side.header.scripts.OnLeave(side.header)
H.layers[2].name=shiftName; H.refreshHUD()

H.openEditor(); local E=H.editor; E.widgetTab.scripts.OnClick()
E.widgetRows[2].scripts.OnClick(E.widgetRows[2]); E.wrapSide.scripts.OnClick(E.wrapSide)
E.menuRows[3].scripts.OnClick(E.menuRows[3])
assert(child.wrapSide=="both" and side.wrappedLeft and side.wrappedRight and side.topHem:IsShown() and side.bottomHem:IsShown())
H.saveViewPosition(base,410,405); H.saveViewPosition(side,880,595); H.saveViewPosition(tail,1110,650)
H.setViewScale(child,.75); assert(side.barScale==.75)
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
local pitch=36*H.layouts.left.dockPitch
drag(side,base.barX+pitch+6,base.barY-4)
assert(side.dockParent==base and not H.viewPosition(side).dockTo)
assert(base.wrappedLeft and not base.wrappedRight and side.wrappedRight and not side.wrappedLeft)
assert(base.topHem:IsShown() and side.bottomHem:IsShown() and side.cutLeft:IsShown())
close(side.barX-base.barX,pitch); close(side.barScale,1); close(side.barY,base.barY)
release(side); assert(H.viewPosition(side).dockTo==baseSetting.id and H.viewPosition(side).dockSide==1)
-- Replacing the visible layer with an unwrapped one also breaks the outer hems.
H.selectWrapper(false,2)
assert(not side.wrappedRight and not side.endRight:IsShown() and not base.topHem:IsShown())
H.selectWrapper(true,2); assert(base.topHem:IsShown())
third.wrapSide="right"; assert(H.apply())
drag(tail,side.barX+pitch,side.barY); release(tail)
assert(tail.dockParent==side and side.leftBar==base and side.rightBar==tail)
assert(not side.wrappedLeft and not side.wrappedRight and side.topHem:IsShown())
assert(side.headerPaper:IsShown() and not side.leftFlap:IsShown() and not side.rightFlap:IsShown())
assert(side.headerPaper.kind=="Texture" and #side.tiles==#side.layout.keys)
local tile=side.tiles[1]
local position,attrs=tile.point,CopyTable(tile.attrs)
env.combat=true; H.selectWrapper(false,2)
assert(not side.headerPaper:IsShown() and side.arrange.rail:IsShown() and not side.arrange.seal:IsShown())
H.selectWrapper(true,2); assert(side.headerPaper:IsShown() and side.arrange.seal:IsShown())
assert(tile.point==position and tile.attrs.type==attrs.type)
env.combat=false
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
tailSetting.wrapSide="both"; H.resetEditPositions(); H.apply()
assert(not side.dockParent and side.topHem:IsShown())
for _,id in ipairs({"right","ansi","tartarus"}) do
    H.db.layout=id; assert(H.apply())
    local a=view(bars().widgets[1]); local s=add(2); local b=view(s)
    assert(a.barScale==1 and b.barScale==1 and a.wrappedRight==(id=="right"))
    assert(a.headerPaper:IsShown() and a.arrange.seal:IsShown())
    assert(a.title:GetText()=="Base" and b.title:GetText()==shiftName)
    assert(a.headerPaper.texCoord[3]==(id=="tartarus" and .5 or 0))
    H.db.artwork=false; assert(H.apply()); assert(not a.headerPaper:IsShown() and a.rail:IsShown())
    assert(a.title:GetText()=="Base" and b.title:GetText()==shiftName)
    H.db.artwork=true; assert(H.apply()); assert(a.headerPaper:IsShown() and not a.rail:IsShown())
    env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
    H.saveViewPosition(a,530,410); drag(b,a.barX+36*a.layout.dockPitch,a.barY); release(b)
    assert(b.dockParent==a and not b.wrappedLeft and a.endRight:IsShown())
    H.removeWidget(bars(),2); assert(H.apply() and not a.rightBar)
    if id=="tartarus" then
        a.settings.wrapSide="both"; H.db.palm=true; assert(H.apply())
        assert(a.topHem:IsShown() and a.bottomHem.tex:match("TartarusPalmHems$"))
        H.db.palm=false; assert(H.apply())
        assert(a.bottomHem:IsShown() and a.bottomHem.tex:match("TartarusV2Ends$"))
    end
end
print("Passed both snap directions, three-bar chains, scale matching, default size, hems, wrapper overrides, undo, removal, Alt bypass, combat, profiles and reload on all devices.")
