local env=dofile("tests/runtime.lua")
local H={}
for f in io.lines("chocolatebars.toc") do if f:match("%.lua$") then assert(loadfile(f))("chocolatebars",H) end end
env.nativeLayout={layoutName="Raid",layoutType=1}
ChocolateBarsDB={layout="tartarus"}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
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
assert(not env.slots[12] and H.record("K1")[1].id==810 and not env.cursor)
assert(not first.dropTarget:IsShown())
env.slots[12]=raw; env.pick(12,{"action",12}) -- source slot temporarily emptied by the native pickup
press(tile("K2",1),"OnReceiveDrag")
assert(not env.slots[12] and H.record("K2")[1].id==810)
env.slots[12]=raw; env.pick(12,{"spell",0,"spell"}) -- incomplete cursor metadata, restore and resolve the explicit source
press(tile("K3",1).dropTarget)
assert(not env.slots[12] and H.record("K3")[1].id==810)
env.slots[12]=raw; env.pick(12,{"action",12},true)
press(tile("K4",1).dropTarget)
assert(env.slots[12]==raw and H.record("K4")[1].id==810)
env.pick(12,{"spell",0,0,810}); env.slots[12]={kind="item",id=45}
press(tile("K5",1).dropTarget)
assert(env.cursor and env.slots[12].id==45 and not H.record("K5")[1])
env.cursor=nil; env.event("CURSOR_CHANGED")
env.widgetLayout(H,true); H.changed()
env.cursor={"spell",1,0,810}; env.event("CURSOR_CHANGED")
press(tile("K1",2).dropTarget)
assert(H.record("K1")[2].id==810)
-- The window can receive a pending size change while
-- SetBackdrop is still constructing the canvas on the very first open.
local panel=H.editor.panel
local function resizePanel(width,height)
    panel:SetSize(width,height)
    panel.scripts.OnSizeChanged(panel,width,height)
end
local surfaceFrame=H.ui.surfaceFrame
local resizedDuringBuild=false
H.ui.surfaceFrame=function(frame,color)
    if frame.parent==H.editor.controls and not H.editor.canvas then
        resizedDuringBuild=true
        resizePanel(608,430)
        H.refreshEditor()
    end
    surfaceFrame(frame,color)
end
local hudKey=tile("K6",1)
hudKey.scripts.OnClick(hudKey,"RightButton",false)
assert(not resizedDuringBuild and not panel:IsShown())
H.setArranging(true)
assert(hudKey.dropTarget:IsVisible())
hudKey.dropTarget.scripts.OnClick(hudKey.dropTarget,"RightButton")
H.setArranging(false)
H.ui.surfaceFrame=surfaceFrame
assert(resizedDuringBuild and H.editor.id=="K6" and H.editor.layer==1)
local body,firstKey=H.editor.body,H.editor.keys[1]
assert(body.scale==math.min((608-8)/body:GetWidth(),(430-8)/body:GetHeight()) and #H.editor.keys==32)
resizePanel(800,568)
assert(body.scale==math.min((800-8)/body:GetWidth(),(568-8)/body:GetHeight()))
panel:Hide(); SettingsPanel:Hide()
Settings.OpenToCategory(H.editor.category:GetID())
assert(H.editor.body==body and H.editor.keys[1]==firstKey and H.editor.id=="K6")
assert(env.categoryName=="ChocolateBars" and H.editor.body.parent==panel and SettingsPanel:IsShown())
assert(H.editor.launch.parent==env.panel and not panel:IsVisible())
press(H.editor.launch)
assert(panel:IsVisible() and not SettingsPanel:IsShown() and not env.gameMenu)
assert(H.editor.device.caption:GetText()=="Tartarus V2 / Pro" and H.editor.layerChoice.caption:GetText()=="Base")
for _,button in ipairs({H.editor.device,H.editor.layerChoice}) do
    assert(button.caret.tex==H.ui.media.."DropdownCaret")
end
H.openMappingPicker()
assert(#H.editor.catalog==2 and H.editor.catalog[1].name=="Flame")
H.editor.search:SetText("ice"); H.editor.search.scripts.OnTextChanged(H.editor.search)
assert(H.editor.mappingRows[1].option.id==812 and not H.editor.mappingRows[2]:IsShown())
press(H.editor.mappingRows[1])
assert(H.record("K6")[1].id==812 and not H.editor.picker:IsShown())
env.cursor={"spell",1,0,0}; press(H.editor.drop,"OnReceiveDrag")
assert(H.record("K6")[1].id==810 and not env.cursor)
local E=H.editor
press(E.globalTab); assert(E.global:IsShown() and not E.controls:IsShown())
assert(not E.controlSelectors:IsVisible() and E.bg:IsVisible())
assert(E.bg:GetParent()~=E.scope:GetParent())
-- Check the actual hitboxes and sibling labels, including the opacity slider.
local function checkPanelLayout(panel)
    local children={}
    for _,region in ipairs(env.all) do
        if region:GetParent()==panel and region:IsVisible() then
            local point=region.point
            local x,offsetY=point[#point-1],point[#point]
            local y=-offsetY
            local right,bottom=x+region:GetWidth(),y+region:GetHeight()
            assert(x>=0 and y>=0 and right<=panel:GetWidth() and bottom<=panel:GetHeight())
            children[#children+1]={region=region,x=x,y=y,right=right,bottom=bottom}
        end
    end
    for _,a in ipairs(children) do
        if a.region.kind=="Button" or a.region.kind=="Slider" then
            for _,b in ipairs(children) do
                assert(a==b or a.right<=b.x or b.right<=a.x or a.bottom<=b.y or b.bottom<=a.y,
                     "Appearance control overlaps "..(b.region.text or b.region.kind))
            end
        end
    end
end
checkPanelLayout(E.bg:GetParent())
for _,id in ipairs({"actions","cues","effects"}) do
    press(E.sectionButtons[id]); checkPanelLayout(E.globalPages[id])
    assert(E.previewBox:IsVisible())
end
local tearSlider,breakSlider,crunchSlider
for _,f in ipairs(env.all) do
    if f.kind=="Slider" and f:GetParent()==E.soundsToggle:GetParent() then
        if f.helpTitle=="Tear and unbox volume" then tearSlider=f
        elseif f.helpTitle=="Break and snap volume" then breakSlider=f
        elseif f.helpTitle=="Crunch volume" then crunchSlider=f end
    end
end
assert(tearSlider.value==.5 and breakSlider.value==1 and crunchSlider.value==.80)
local before=#env.sounds
tearSlider:SetValue(.5); breakSlider:SetValue(.7)
assert(H.db.tearVolume==.25 and H.db.breakVolume==.7 and #env.sounds==before)
tearSlider.scripts.OnMouseUp(tearSlider,"LeftButton")
assert(env.sounds[#env.sounds].path==H.ui.media.."WrapperTear-Paper01-V25.ogg")
breakSlider.scripts.OnMouseUp(breakSlider,"LeftButton")
assert(env.sounds[#env.sounds].path==H.ui.media.."BarBreak-Foley01-V70.ogg")
crunchSlider:SetValue(.4)
assert(#env.sounds==before+2 and H.db.crunchVolume==.4 and H.db.breakVolume==.7 and H.db.tearVolume==.25)
crunchSlider.scripts.OnMouseUp(crunchSlider,"LeftButton")
assert(env.sounds[#env.sounds].path==H.ui.media.."BarCrunch04-V40.ogg")
assert(H.db.bites and E.biteToggle:IsVisible())
press(E.biteToggle)
assert(not H.db.bites and not H.playBarSound("crunch") and not crunchSlider:IsEnabled())
assert(env.sounds[#env.sounds].stopFade and tearSlider:IsEnabled() and breakSlider:IsEnabled())
press(E.biteToggle)
assert(H.db.bites and crunchSlider:IsEnabled() and crunchSlider.value==.4)
press(E.soundsToggle)
assert(not crunchSlider:IsEnabled() and env.sounds[#env.sounds].stopFade)
crunchSlider.scripts.OnMouseUp(crunchSlider,"LeftButton")
assert(not H.playBarSound("crunch"))
assert(not H.db.soundEffects and not tearSlider:IsEnabled() and not breakSlider:IsEnabled())
assert(env.sounds[before+1].stopFade and env.sounds[before+2].stopFade)
H.playBarSound("snap"); breakSlider.scripts.OnMouseUp(breakSlider,"LeftButton")
assert(#env.sounds==before+3)
press(E.peelToggle); press(E.soundsToggle)
assert(not crunchSlider:IsEnabled() and crunchSlider.value==.4)
assert(not H.db.wrapperAnimations and not tearSlider:IsEnabled() and breakSlider:IsEnabled())
assert(tearSlider.value==.5 and breakSlider.value==.7)
H.playBarSound("snap"); assert(env.sounds[#env.sounds].path==H.ui.media.."BarJoin-Foley02-V70.ogg")
breakSlider:SetValue(0)
assert(env.sounds[#env.sounds].stopFade)
breakSlider.scripts.OnMouseUp(breakSlider,"LeftButton")
assert(not H.playBarSound("snap") and #env.sounds==before+4)
press(E.peelToggle)
assert(crunchSlider:IsEnabled() and crunchSlider.value==.4)
for i=1,20 do
    crunchSlider:SetValue(i/20)
    assert(H.playBarSound("crunch") and H.db.breakVolume==0 and H.db.tearVolume==.25)
    local suffix=(i<20 and ("-V%02d"):format(i*5) or "")..".ogg"
    assert(env.sounds[#env.sounds].path==H.ui.media.."BarCrunch04"..suffix)
    assert(io.open("Media/BarCrunch04"..suffix,"rb")):close()
    assert(H.playBarSound("crunch","Smores"))
    assert(env.sounds[#env.sounds].path==H.ui.media.."BarCrunchSmores"..suffix)
    assert(io.open("Media/BarCrunchSmores"..suffix,"rb")):close()
end
local initial=H.db.theme
H.selectTheme("smores")
crunchSlider.scripts.OnMouseUp(crunchSlider,"LeftButton")
assert(env.sounds[#env.sounds].path==H.ui.media.."BarCrunchSmores.ogg")
H.selectTheme(initial)
crunchSlider:SetValue(0)
assert(env.sounds[#env.sounds].stopFade and not H.playBarSound("crunch"))
assert(tearSlider:IsEnabled() and tearSlider.value==.5)
-- Every fader detent has its own audible recording. Halfway selects the
-- existing quarter-gain file and the endpoints still mute or play the master.
local tearClips={"V02p5","V05","V07p5","V10","V12p5","V15","V17p5","V20","V22p5","V25",
    "V30","V35","V40","V45","V50","V60","V70","V80","V90",""}
tearSlider:SetValue(0)
assert(not H.playBarSound("tear"))
for step,suffix in ipairs(tearClips) do
    tearSlider:SetValue(step/20)
    assert(math.abs(H.tearSliderValue()-step/20)<.000001)
    assert(H.playBarSound("tear") and H.db.breakVolume==0)
    local file="WrapperTear-Paper01"..(suffix~="" and "-"..suffix or "")..".ogg"
    assert(env.sounds[#env.sounds].path==H.ui.media..file)
    assert(io.open("Media/"..file,"rb")):close()
end
tearSlider:SetValue(.5)
local function menuChoice(button,index)
    press(button); press(E.menuRows[index])
end
press(E.widgetTab); press(E.widgetRows[2]); press(E.layoutPage); checkPanelLayout(E.widgetDetails)
local viewSliders={}
for _,f in ipairs(env.all) do if f.kind=="Slider" and f:GetParent()==E.viewSliders then viewSliders[#viewSliders+1]=f end end
viewSliders[2]:SetValue(.65)
local deviceSettings=H.viewSettings("tartarus")
assert(deviceSettings.widgets[2].opacity==.65 and deviceSettings.widgets[1].opacity==1)
press(E.widgetLayers[2]); assert(not deviceSettings.owners[2]); press(E.widgetLayers[2]); assert(deviceSettings.owners[2]==2)
press(E.widgetRows[1]); press(E.layoutPage); assert(viewSliders[2].value==1); press(E.widgetRows[2]); press(E.layoutPage); assert(viewSliders[2].value==.65)
press(E.globalTab); press(E.sectionButtons.appearance)
menuChoice(E.bg,5)
assert(not H.hasChocolateArtwork() and not tile("K1",1).baked and not tile("K1",2).baked)
press(E.controlTab)
assert(E.controlSelectors:IsVisible() and not E.art.shell:IsShown() and not E.keys[1].baked)
press(E.globalTab); menuChoice(E.device,1)
checkPanelLayout(E.bg:GetParent())
checkPanelLayout(E.nativeBars:GetParent())
assert(E.global:IsVisible() and E.bg:IsVisible())
assert(not tile("1",1).baked and H.presentation("tartarus")=="keycaps")
menuChoice(E.bg,5)
assert(not tile("1",1).baked and E.bg.caption:GetText()=="Keycaps only")
menuChoice(E.bg,1); assert(H.hasChocolateArtwork() and tile("1",1).baked)
press(E.globalTab); menuChoice(E.device,4)
assert(tile("K1",1).baked and E.bg.caption:GetText()=="Left wrapped")
menuChoice(E.bg,1)
assert(tile("K1",1).baked and tile("K1",2).baked)
env.combat=true; env.event("PLAYER_REGEN_DISABLED"); menuChoice(E.bg,5)
assert(H.pending and not H.hasChocolateArtwork() and tile("K1",1).baked and tile("K1",2).baked)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not tile("K1",1).baked and not tile("K1",2).baked)
menuChoice(E.bg,1)
env.editActive=true; env.snap=true
EventRegistry.callbacks["EditMode.Enter"]()
local base,shift
for v in pairs(H.editMode.handles) do if env.legacyWidgetID(v)==1 then base=v elseif env.legacyWidgetID(v)==2 then shift=v end end
assert(base.handle:IsShown() and shift.handle:IsShown())
-- Edit each fixed view independently and keep the same center, regardless of scale.
local size=base.root:GetScale()
press(base.handle,"OnDragStart"); press(base.handle,"OnDragStop")
press(base.larger); assert(base.root:GetScale()==size+.05 and shift.root:GetScale()==size)
assert(base.sizeLabel:GetText()=="Size 105%" and base.tools:GetScale()==1/1.05)
press(base.undo); assert(base.root:GetScale()==size and not base.undo.enabled)
press(base.smaller); local smaller=base.root:GetScale()
assert(math.abs(smaller-(size-.05))<.00001)
H.saveViewPosition(base,420,330); assert(H.viewPosition(base).scale==smaller)
assert(base.root.point[4]==420/smaller and base.root.point[5]==330/smaller)
H.resetEditPositions(); assert(H.viewPosition(base).scale==smaller)
env.hooks.RevertAllChanges(); assert(base.root:GetScale()==size)
local prior=CopyTable(H.viewPosition(base)); local other=CopyTable(H.viewPosition(shift))
env.pointerX=prior.x*1440; env.pointerY=prior.y*900
press(base.handle,"OnDragStart"); env.pointerX=env.pointerX+107; env.pointerY=env.pointerY+62
press(base.handle,"OnUpdate"); press(base.handle,"OnDragStop")
local moved=H.viewPosition(base)
assert(moved.x~=prior.x and moved.y~=prior.y and other.x==H.viewPosition(shift).x)
-- The centered footprint includes the left wrapper and the thumb bar on the right.
local groupX=moved.x*1440+(base.thumbNeighbor.root:GetWidth()+base.units*(.45-H.samplerCuff))*base.barScale/2
assert(math.abs((groupX-720)/20-math.floor((groupX-720)/20+.5))<.00001)
env.hooks.RevertAllChanges(); assert(H.viewPosition(base).x==prior.x)
press(base.larger); H.saveViewPosition(base,320,287); EventRegistry.callbacks["EditMode.SavedLayouts"]()
press(base.smaller); H.saveViewPosition(base,405,395); env.hooks.RevertAllChanges()
assert(H.viewPosition(base).x==320/1440 and base.root:GetScale()==size+.05)
env.editActive=false; EventRegistry.callbacks["EditMode.Exit"](); assert(not base.handle:IsShown())
assert(not shift.header.scripts.OnDragStart and not shift.header.scripts.OnDragStop)
assert(shift.header:GetWidth()>shift.title:GetStringWidth()+16)
assert(not shift.header.scripts.OnClick)
press(shift.settingsButton); assert(E.tab=="bars" and E.styleLayer==2 and E.widgetIndex==2 and panel:IsVisible() and not SettingsPanel:IsShown())
env.nativeLayout={layoutName="Solo",layoutType=1}; env.event("EDIT_MODE_LAYOUTS_UPDATED")
-- Solo starts at the device default, independent of artwork changes in Raid.
assert(H.viewPosition(base).x==base.settings.x and base.root:GetScale()==size)
env.nativeLayout={layoutName="Raid",layoutType=1}; env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(H.viewPosition(base).x==320/1440 and base.root:GetScale()==size+.05)
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
press(shift.handle,"OnDragStart"); env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not shift.drag and H.pending and not shift.handle:IsShown())
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
-- Old layouts have position-only entries. The Appearance slider and Edit Mode
-- should edit the same view while the other hand/layer retains its own scale.
env.editActive=false; EventRegistry.callbacks["EditMode.Exit"]()
env.widgetLayout(H,false); assert(H.changeDevice("left","replace") and H.apply())
H.db.positions.Raid["left:dynamic"]={x=.48,y=.28}
env.event("EDIT_MODE_LAYOUTS_UPDATED")
local dynamic
for v in pairs(H.editMode.handles) do if v.root:IsShown() and not env.legacyWidgetID(v) then dynamic=v end end
assert(dynamic.root:GetScale()==dynamic.settings.scale)
H.openEditor("F",1); H.editor.widgetTab.scripts.OnClick(); press(E.layoutPage)
local sizeSlider
for _,frame in ipairs(env.all) do if frame.kind=="Slider" and frame:GetParent()==E.viewSliders then sizeSlider=frame; break end end
sizeSlider:SetValue(1.15); assert(dynamic.root:GetScale()==1.15)
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
dynamic.handle.scripts.OnMouseDown(dynamic.handle,"LeftButton"); press(dynamic.larger)
local overhang=.18*dynamic.units/2
assert(dynamic.root:GetScale()==1.2)
assert(math.abs(dynamic.barX+overhang*1.2-(.48*1440+overhang))<.001)
H.refreshEditor(); assert(sizeSlider.value==1.2)
H.setViewScale(dynamic.settings,2); assert(not dynamic.larger.enabled and dynamic.root:GetScale()==1.5)
H.setViewScale(dynamic.settings,.2); assert(not dynamic.smaller.enabled and dynamic.root:GetScale()==.5)
env.hooks.RevertAllChanges(); assert(dynamic.root:GetScale()==1.15)
env.nativeLayout=nil; env.event("EDIT_MODE_LAYOUTS_UPDATED")
press(dynamic.larger); assert(dynamic.settings.scale==1.05)
env.hooks.RevertAllChanges(); assert(dynamic.root:GetScale()==1 and dynamic.settings.scale==1)
env.editActive=false; EventRegistry.callbacks["EditMode.Exit"]()
-- A saved spellbook drop from the old version has a spell but no captured input.
local account={layout="ansi"}
local character={assignments={keyboard={F={[1]={kind="spell",id=810}}}}}
assert(H.openDB(account,character)); assert(H.apply())
assert(env.overrides.F.target.attrs["*spell1"]==810 and H.boundCount==8)
assert(not env.overrides.G and not account.inputs.keyboard.F)
H.openEditor("F",1)
assert(H.editor.mapping.caption:GetText()=="Rebind / F")
assert(H.put("F",1,nil)); H.changed()
assert(not env.overrides.F)

-- Spellbook -> the actual HUD key -> keyboard overrides, without capturing an input.
env.cursor={"spell",1,"spell"}; env.event("CURSOR_CHANGED")
assert(tile("F",1).dropTarget:IsShown())
press(tile("F",1).dropTarget,"OnReceiveDrag")
assert(not env.cursor and H.record("F")[1].id==810 and env.overrides.F.target.attrs["*spell1"]==810)
H.db.layout="left"; assert(H.apply()); assert(env.overrides.F)
H.db.layout="right"; assert(H.apply()); assert(not env.overrides.F)
H.db.layout="ansi"; assert(H.apply())

-- An automatic input is character-specific. A custom input or an explicit unbind persists.
assert(H.openDB(account,{})); assert(H.apply()); assert(not env.overrides.F)
assert(H.openDB(account,character)); assert(H.apply()); assert(env.overrides.F)
assert(not H.map("G","F")); assert(H.map("F","F9")); H.changed()
env.cursor={"spell",3,0,812}; env.event("CURSOR_CHANGED"); press(tile("F",1).dropTarget,"OnReceiveDrag")
assert(not env.overrides.F and env.overrides.F9.target.attrs["*spell1"]==812)
assert(H.map("F",nil)); assert(H.openDB(account,character)); assert(H.apply())
assert(not env.overrides.F and not env.overrides.F9 and H.record("F")[1].id==812)

-- A ChocolateBars custom mapping wins over another control's automatic input.
assert(H.map("G","F")); assert(H.put("G",1,{kind="spell",id=812}))
account.inputs.keyboard.F=nil
assert(H.apply()); assert(env.overrides.F.target.attrs["*spell1"]==812)
env.cursor={"spell",1,0,810}; env.event("CURSOR_CHANGED"); press(tile("F",1).dropTarget,"OnReceiveDrag")
assert(env.cursor and H.record("F")[1].id==812)
assert(H.editor.notice:find("already mapped to G",1,true))
ClearCursor()

-- Settings diagram, assignment card and spell picker use the same keyboard rules.
H.openEditor("7",2)
env.cursor={"spell",1,0,810}
for _,key in ipairs(H.editor.keys) do
    if key:IsShown() and key.key.id=="7" then press(key,"OnReceiveDrag"); break end
end
assert(not env.cursor and env.overrides["SHIFT-7"].target.attrs["*spell1"]==810)
H.openEditor("J",1); env.cursor={"spell",3,0,812}; press(H.editor.drop,"OnReceiveDrag")
assert(env.overrides.J.target.attrs["*spell1"]==812)
H.openEditor("L",1); H.openMappingPicker(); press(H.editor.mappingRows[1])
assert(env.overrides.L.target.attrs["*spell1"]==H.editor.mappingRows[1].option.id)
assert(H.map("G",nil)); assert(H.put("F",1,nil)); assert(H.apply()); assert(not env.overrides.F)
H.db.layout="tartarus"; assert(H.put("K1",1,{kind="spell",id=810})); assert(H.apply()); assert(env.overrides["1"].target.attrs["*spell1"]==810)
-- Punctuation follows visible keys. Old assignments remain stored without
-- taking over the native binding for a key outside the new layout.
env.movementBindings.OPENCHATSLASH={"/"}
env.movementBindings.ACTIONBUTTON11={"-"}
local prior={assignments={keyboard={["-"]={{kind="spell",id=810}}}}}
assert(H.openDB({layout="ansi",inputs={keyboard={["-"]="-"}}},prior))
env.mods=0; env.event("UPDATE_BINDINGS"); assert(H.apply())
assert(H.char.assignments.keyboard["-"][1].id==810 and not H.live.records["-"])
assert(GetBindingAction("/",false)=="OPENCHATSLASH" and not env.overrides["/"])
assert(GetBindingAction("-",false)=="ACTIONBUTTON11" and not env.overrides["-"])
local symbols=";,./"
for id in symbols:gmatch(".") do
    env.cursor={"spell",1,0,810}; env.event("CURSOR_CHANGED")
    press(tile(id,1).dropTarget,"OnReceiveDrag")
    assert(H.record(id)[1].id==810 and env.overrides[id].target.attrs["*spell1"]==810)
    H.openEditor(id,2); env.cursor={"spell",3,0,812}; press(H.editor.drop,"OnReceiveDrag")
    local chord="SHIFT-"..id
    assert(env.overrides[chord].target.attrs["*spell1"]==812)
    local token,layer=H.splitChord(chord); assert(token==id and layer==2)
end
assert(GetBindingAction("/",false)=="OPENCHATSLASH" and GetBindingAction("-",false)=="ACTIONBUTTON11")
for _,id in ipairs({"left","right","ansi"}) do
    H.db.layout=id; assert(H.apply())
    for key in symbols:gmatch(".") do
        local visible=id=="ansi" or id=="right"
        assert((env.overrides[key]~=nil)==visible)
        assert((env.overrides["SHIFT-"..key]~=nil)==visible)
        if visible then
            assert(tile(key,1) and H.record(key)[1].id==810 and H.record(key)[2].id==812)
        end
    end
end
print("Passed spellbook drop-to-bind, input restoration and conflicts, Blizzard action-bar moves, Settings, Edit Mode and combat interruption.")
