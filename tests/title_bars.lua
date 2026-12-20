local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
HandCasterDB={layout="left",titleBars="old-value",wrapped=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.db.titleBars=="always" and H.live.titleBars=="always")
local function view(settings)
    for v in pairs(H.editMode.handles) do
        if v.root:IsShown() and v.settings==settings then return v end
    end
end
local function click(button) button.scripts.OnClick(button) end
local function tick()
    for _,f in ipairs(env.frames) do
        if f:IsVisible() and f.scripts.OnUpdate then f.scripts.OnUpdate(f,.05) end
    end
end
local group=H.viewSettings("left")
local second,third=H.addWidget("left"),H.addWidget("left")
H.toggleWidgetLayer(group,second,2); H.toggleWidgetLayer(group,third,3)
assert(H.apply())
local base,shift,ctrl=view(group.widgets[1]),view(second),view(third)
local pos=H.viewPosition(shift)
pos.dockTo,pos.dockSide=base.settings.id,1; H.positionBars()
local height=base.root:GetHeight()
assert(height>base.deck:GetHeight() and shift.settingsButton:IsVisible() and ctrl.settingsButton:IsVisible())
H.openGlobalSettings(); H.editor.globalTab.scripts.OnClick(H.editor.globalTab)
local E=H.editor
local function choose(field,row)
    click(E.globalTab); click(field); click(E.menuRows[row])
end
choose(E.titleBars,2)
assert(H.live.titleBars=="hover" and not base.header:IsVisible() and not ctrl.arrange:IsVisible())
local function checkLowTab(v)
    local key=v.layout.keys[1]
    local point=v.foilStop.point
    assert(v.foilTab:IsVisible() and not v.header:IsVisible())
    assert(point[1]=="BOTTOM" and point[2]==v.deck and point[3]=="TOPLEFT")
    assert(point[4]==(key.x+key.w/2)*v.units and point[5]<-key.y*v.units)
    assert(v.foilStop:GetFrameLevel()>v.tiles[1].activeGlow:GetFrameLevel())
end
checkLowTab(base)
base.hoverArea.mouseOver=true; tick()
assert(base.foilTab:IsVisible() and base.foilStop.point[2]==base.header)
base.hoverArea.mouseOver=false; tick()
checkLowTab(base)
env.event("PLAYER_ENTERING_WORLD",false,true)
assert(base.header:IsVisible() and shift.header:IsVisible() and ctrl.header:IsVisible())
for i=1,7 do tick() end
local p=assert(base.peeling)
assert(not base.foilTab:IsVisible())
assert(p.stock and p.stock.headerPaper:IsVisible() and not base.peelRegions.clip.clipsChildren)
assert(p.stock.shell:IsVisible() and p.frame:IsVisible() and base.tiles[1]:IsVisible())
base.hoverArea.mouseOver=true; tick()
assert(base.header:IsVisible() and shift.settingsButton:IsVisible() and ctrl.header:IsVisible())
assert(base.peeling==p and p.stock.headerPaper:IsVisible() and not base.peelRegions.clip.clipsChildren)
assert(base.root:GetHeight()==height)
click(shift.settingsButton); assert(E.tab=="bars")
local openMenu={}
Menu={GetManager=function() return {GetOpenMenu=function() return openMenu end,OpenMenu=function() return openMenu end} end,
    PopulateDescription=function() end}
MenuUtil={CreateRootMenuDescription=function() return {} end}
MenuVariants={GetDefaultContextMenuMixin=function() end}
AnchorUtil={CreateAnchor=function() end}
click(shift.flavorButton)
base.hoverArea.mouseOver=false; tick()
assert(shift.flavorButton:IsVisible(), "keep the menu owner visible while choosing a flavor")
openMenu=nil; tick()
assert(shift.flavorButton:IsVisible() and p.stock.headerPaper:IsVisible() and not base.peelRegions.clip.clipsChildren)
ctrl.hoverArea.mouseOver=true; tick(); assert(ctrl.header:IsVisible() and base.header:IsVisible())
ctrl.hoverArea.mouseOver=false
-- Changing hover during the tear must preserve the fold, the break sound and
-- the fading cuffs. The clip stays anchored to the fixed deck as they leave.
for i=1,90 do
    if p.run.fractured then break end
    tick()
end
assert(base.peeling==p and p.run.fractured and p.stock.leftAnchor.point[4]<0)
local sounds=#env.sounds
base.hoverArea.mouseOver=true; tick()
assert(p.stock.headerPaper:IsVisible() and not base.peelRegions.clip.clipsChildren)
base.hoverArea.mouseOver=false; tick()
assert(p.stock.headerPaper:IsVisible() and not base.peelRegions.clip.clipsChildren)
for i=1,4 do tick() end
assert(p.stock.shell:IsVisible() and p.frame:GetAlpha()<1 and #env.sounds==sounds)
for i=1,20 do tick() end
assert(not base.peeling and not p.frame:IsVisible() and not base.header:IsVisible())
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
choose(E.titleBars,3)
assert(H.pending and H.db.titleBars=="hidden" and H.live.titleBars=="hover")
base.hoverArea.mouseOver=true; tick(); assert(shift.header:IsVisible())
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(H.live.titleBars=="hidden" and not shift.header:IsVisible() and not base.settingsButton:IsVisible())
assert(base.root:GetHeight()==base.deck:GetHeight())
checkLowTab(base)
base.foilStop.left,shift.foilStop.left=70,280
base.foilStop.top,shift.foilStop.top=100,100
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
checkLowTab(shift); assert(not base.foilTab:IsVisible())
assert(shift.foilStop.scripts.OnUpdate and shift.foilTab.point[4]==-210)
tick(); assert(shift.foilTab.point[4]>-210 and shift.foilTab.point[4]<0)
for i=1,5 do tick() end
assert(shift.foilTab.point[4]==0 and not shift.foilStop.scripts.OnUpdate)
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
-- Hidden applies once the whole peel has finished. Only the end of the
-- snapped pair carries the controls, just as it does with titles always on.
env.setArtwork(H,"wrapped")
assert(base.peeling and shift.peeling and base.root:GetHeight()==height and shift.root:GetHeight()==height)
for _,v in ipairs({base,shift}) do
    assert(v.headerPaper:IsVisible() and v.header:IsVisible())
    assert(v.settingsButton:IsVisible()==(v==shift) and not v.peelRegions.clip.clipsChildren)
end
for i=1,80 do tick() end
assert(not base.header:IsVisible() and not shift.header:IsVisible() and not base.titleOwner)
local function checkWrapperTab(v)
    local point=v.foilStop.point
    assert(v.headerPaper:IsVisible() and v.foilTab:IsVisible())
    assert(point[1]=="TOPLEFT" and point[2]==v.header and point[3]=="TOPLEFT" and point[5]==6,
        "The active foil tab belongs on the visible top wrapper")
end
checkWrapperTab(base)
local wrappedX=base.foilStop.point[4]
choose(E.titleBars,2)
base.hoverArea.mouseOver=false; tick()
assert(base.headerPaper:IsVisible() and not base.header:IsVisible())
base.hoverArea.mouseOver=true; tick()
assert(base.headerPaper:IsVisible() and base.header:IsVisible())
checkWrapperTab(base)
assert(base.foilStop.point[4]==wrappedX)
base.hoverArea.mouseOver=false; tick()
checkWrapperTab(base)
assert(base.foilStop.point[4]==wrappedX)
choose(E.titleBars,3)
env.setArtwork(H,"unwrapped")
H.finishWrapperPeels()
checkLowTab(base)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
local reserved=base.root:GetHeight()
env.mods=4; env.event("MODIFIER_STATE_CHANGED")
assert(base.displayLayer==5 and not base.headerPaper:IsVisible() and not base.header:IsVisible())
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
assert(base.root:GetHeight()==reserved)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
H.finishWrapperPeels()
assert(base.root:GetHeight()==base.deck:GetHeight())
SlashCmdList.HANDCASTER("arrange"); assert(H.arranging and shift.arrange:IsVisible() and shift.titleDraggable)
SlashCmdList.HANDCASTER("arrange"); assert(not H.arranging and not shift.header:IsVisible())
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
assert(base.handle:IsVisible() and not base.header:IsVisible())
env.editActive=false; EventRegistry.callbacks["EditMode.Exit"]()

H.db.layout="tartarus"; H.viewSettings("tartarus").wheel=false; assert(H.apply())
group=H.viewSettings("tartarus")
base=view(group.widgets[1]); local thumb=view(group.thumb)
p=assert(base.peeling)
assert(p.removing and p.stock.thumbPaper:IsShown() and p.stock.thumbPaper:IsVisible())
assert(math.abs(p.frame:GetWidth()-base.deck:GetWidth()-thumb.deck:GetWidth())<.001 and not base.peelRegions.clip.clipsChildren)
base.hoverArea.mouseOver=false
choose(E.titleBars,2)
thumb.hoverArea.mouseOver=true; tick()
assert(base.header:IsVisible() and thumb.header:IsVisible() and p.stock.thumbPaper:IsVisible())
assert(base.peeling==p and not base.peelRegions.clip.clipsChildren)
thumb.hoverArea.mouseOver=false; tick()
assert(thumb.header:IsVisible() and not base.peelRegions.clip.clipsChildren)
H.viewSettings("tartarus").wheel=true; assert(H.apply())
assert(base.peeling~=p and math.abs(base.peeling.frame:GetWidth()-base.deck:GetWidth()-thumb.deck:GetWidth())<.001)
H.setThumbMode("detached"); thumb.hoverArea.mouseOver=true; tick()
assert(thumb.settingsButton:IsVisible() and not base.peeling and not base.header:IsVisible())

H.openGlobalSettings(); H.editor.globalTab.scripts.OnClick(H.editor.globalTab)
H.selectTheme("mint"); H.refreshEditor("style")
assert(E.previewArt.peeling and not E.previewArt.headerPaper:IsVisible())
E.previewBox.scripts.OnEnter(E.previewBox)
assert(E.previewArt.titleGroup:IsVisible() and not E.previewArt.peelRegions.clip.clipsChildren)
E.previewBox.scripts.OnLeave(E.previewBox)
assert(E.previewArt.titleGroup:IsVisible() and not E.previewArt.peelRegions.clip.clipsChildren)
choose(E.titleBars,3)
H.setThumbMode("attached")
env.setArtwork(H,"wrapped")
H.openGlobalSettings(); H.editor.globalTab.scripts.OnClick(H.editor.globalTab)
assert(not E.previewArt.peeling and not E.previewCaption:IsVisible() and not E.previewThumbTitle:IsVisible())
click(E.previewReplay)
assert(E.previewArt.peeling)
assert(E.previewArt.headerPaper:IsVisible() and E.previewCaption:IsVisible())
assert(E.previewThumb.headerPaper:IsVisible() and E.previewThumbTitle:IsVisible())
assert(base.headerPaper:IsVisible() and thumb.headerPaper:IsVisible() and thumb.title:IsVisible())
H.finishWrapperPeels()
assert(not E.previewCaption:IsVisible() and not E.previewThumbTitle:IsVisible())
assert(not base.header:IsVisible() and not thumb.header:IsVisible())
H.setThumbMode("detached")
env.setArtwork(H,"unwrapped")
choose(E.titleBars,3)
env.setArtwork(H,"wrapped")
for _,row in ipairs({5,6,7}) do
    if row==5 then H.setArranging(true) end
    choose(E.bg,row)
    local p=assert(base.peeling)
    if row==5 then assert(H.arranging); tick(); assert(base.peeling==p); H.setArranging(false) end
    assert(not H.hasChocolateArtwork() and p.removing and thumb.peeling.removing and base.header:IsVisible())
    assert(p.stock and not base.peelRegions.clip.clipsChildren and p.stock.headerPaper:IsVisible())
    choose(E.bg,row); assert(base.peeling==p)
    assert(base.root:GetHeight()==base.layout.height*base.units)
    assert(base.tiles[1]:IsVisible())
    H.selectTheme(row==5 and "ruby" or "caramel")
    assert(base.peeling.removing and thumb.peeling.removing)
    for i=1,80 do tick() end
    assert(not base.peeling and not thumb.peeling and not thumb.rollBody:IsVisible())
    assert(not base.header:IsVisible() and not thumb.header:IsVisible())
end
choose(E.titleBars,1); assert(thumb.settingsButton:IsVisible() and base.rail:IsVisible())
H.setHUDOpacity(.55)
choose(E.bg,1)
assert(base.peeling and thumb.peeling and env.screenAlpha(base.root)==.55 and env.screenAlpha(thumb.root)==.55)
assert(not base.peelRegions.clip.clipsChildren)
choose(E.bg,5)
assert(base.peeling.removing and thumb.peeling.removing and env.screenAlpha(base.root)==.55 and env.screenAlpha(thumb.root)==.55)
H.setWrapperAnimations(false)
assert(not base.peeling and not thumb.peeling and env.screenAlpha(base.root)==.55)
-- Mapping titles identify the edited layer even when the HUD title is hidden.
local function checkMappingTitle(title,art,name)
    assert(title:IsVisible() and title:GetText()==name and title.onPaper==art.paperHeader)
    local ink=H.ui.paletteFor(title)[art.paperHeader and "wrapperInk" or "hudInk"]
    for i=1,3 do assert(title.textColor[i]==ink[i]) end
    assert(title.point[2]==art.deck and title.point[3]=="TOPLEFT")
    local scale=title:GetScale()
    assert(title.point[5]*scale>=title:GetHeight()*scale/2-.001,"Title overlaps the mapping grid")
end
for _,device in ipairs(H.layoutOrder) do
    assert(H.openDB({layout=device,wrapperAnimations=false},{}))
    local layout=H.layouts[device]
    local settings=H.viewSettings(device)
    local second=H.addWidget(device); H.toggleWidgetLayer(settings,second,2); assert(H.apply())
    H.openEditor(layout.keys[1].id,2)
    for _,mode in ipairs({"always","hover","hidden"}) do
        H.db.titleBars=mode
        for _,artwork in ipairs({"wrapped","unwrapped","keycaps","outlined","actions"}) do
            env.setArtwork(H,artwork)
            checkMappingTitle(E.mappingTitle,E.art,"Shift (Bar 2)")
            assert(E.mappingThumbTitle:IsVisible()==(H.layouts[device].refill~=nil))
            if H.layouts[device].refill~=nil then checkMappingTitle(E.mappingThumbTitle,E.thumbArt,"Thumb bar") end
            local head=E.art.paperHeader and H.wrapperHeaderHeight*E.art.units or 20
            assert(math.abs(E.deck.point[5]+head/2)<.001 and E.keys[1]:IsVisible())
        end
    end
    if H.layouts[device].refill~=nil then
        H.openEditor(layout.thumbBar.keys[1].id,2)
        checkMappingTitle(E.mappingTitle,E.art,"Shift (Bar 2)")
        checkMappingTitle(E.mappingThumbTitle,E.thumbArt,"Thumb bar")
        assert(E.layerChoice.caption:GetText()=="Thumb (all layers)")
    end
    H.openEditor(layout.keys[1].id,2)
    H.toggleWidgetLayer(settings,second,2); assert(H.apply()); H.refreshEditor()
    checkMappingTitle(E.mappingTitle,E.art,"Shift (Base bar)")
end
print("Verified title preferences, snapped hover controls, combat staging, editing, transparent slots, and full-height keyboard, compact keypad, thumb and preview animations.")
