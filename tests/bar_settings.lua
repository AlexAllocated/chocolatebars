local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local E=H.editor
local function click(button)
    assert(button:IsVisible() and button:IsEnabled(),"unreachable control")
    button.scripts.OnClick(button)
end
local function choose(button,label)
    click(button)
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() and row.caption:GetText()==label then click(row); return end
    end
    error("Missing option "..label)
end
local function flavorChoice(value) choose(E.flavorRow.choice,value) end
local function barView(w)
    for v in pairs(H.editMode.handles) do
        if v.root:IsShown() and v.settings==w then return v end
    end
end

env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.put("F",2,{kind="spell",id=810}) and H.apply())
H.openEditor()
assert(E.globalPages.appearance:IsVisible())
local group=H.viewSettings("ansi")
local base=group.widgets[1]
assert(E.tab=="global" and E.globalTab.caption:GetText()=="Global" and E.flavorRow.choice:IsVisible())
-- One shared shell, including when navigation enters or leaves the device tree.
local tabs={E.globalTab,E.deviceTab,E.widgetTab,E.controlTab}
local pinned={E.home,E.device,E.deviceLabel,E.devices,E.patchNotes,unpack(tabs)}
local function bounds(b)
    local p=b.point
    return table.concat({p[4] or p[2],p[5] or p[3],b:GetWidth(),b:GetHeight()},",")
end
local initial={}
for _,b in ipairs(pinned) do initial[b]=bounds(b) end
local edge=E.home.point[4]+E.home:GetWidth()
for _,tab in ipairs(tabs) do
    assert(tab.point[2]>=edge and tab.point[3]==E.globalTab.point[3])
    assert(-tab.point[3]+tab:GetHeight()<-E.global.point[5])
    edge=tab.point[2]+tab:GetWidth()
end
assert(edge<=E.body:GetWidth())
local sidebarX=E.global.point[4]+E.globalStyle.point[4]
assert(E.device.point[2]==sidebarX and E.devices.point[2]+E.devices:GetWidth()==sidebarX+E.globalStyle:GetWidth())
assert(E.device.helpTitle=="Input device" and E.device.caption.wordWrap==false and E.device.caption.align=="LEFT")
for id,page in pairs(E.globalPages) do
    local section=E.sectionButtons[id]
    assert(E.global.point[4]+section.point[2]==sidebarX and section:GetWidth()==E.globalStyle:GetWidth())
    assert(-E.global.point[5]-section.point[3]>=-E.device.point[3]+E.device:GetHeight())
    assert(section.caption.align=="LEFT")
end
for _,tab in ipairs(tabs) do
    click(tab)
    for _,b in ipairs(pinned) do
        assert(b:IsVisible() and b:GetParent()==E.body and bounds(b)==initial[b])
    end
    for _,other in ipairs(tabs) do assert(other.edge:IsShown()==(tab==other)) end
end
click(E.globalTab)
local sections={appearance=E.bg,cues=E.inactiveCues.matte,actions=E.nativeBars,effects=E.peelToggle}
for _,section in ipairs({"appearance","actions","effects","cues"}) do
    click(E.sectionButtons[section])
    for id,control in pairs(sections) do
        assert(control:IsVisible()==(section==id) and E.sectionButtons[id].selected==(section==id))
    end
    assert(E.previewBox:IsVisible() and E.device:IsVisible() and E.device.caption:GetText()==H.deviceName(H.live.layout))
    assert(E.flavorRow.choice:IsVisible()==(section=="appearance"))
end
H.openEditor("F",2)
click(barView(base).settingsButton)
assert(E.globalPages.appearance:IsVisible() and not E.home.arrow:IsShown())
assert(E.tab=="global" and not E.styleTarget:IsVisible() and E.flavorRow.source:GetText()=="Global default")
assert(E.globalSection=="appearance" and E.bg:IsVisible() and E.bg.caption:GetText()=="Left wrapped")
click(E.widgetTab); click(E.widgetRows[1])
assert(E.flavorRow.source:GetText()=="Inherited from "..H.layouts.ansi.name)
-- Pinning the current flavor and inheriting it look identical on the HUD.
-- Settings must identify which choice will follow the next parent change.
local flavor=E.flavorRow
local function checked(button)
    click(button)
    local selected
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() and row.check and row.check:IsShown() then
            assert(not selected,"Multiple checked choices")
            selected=row
        end
    end
    assert(selected,"Missing checked choice")
    return selected.caption:GetText()
end
assert(checked(flavor.choice)=="Inherit from "..H.layouts.ansi.name)
assert(E.menuRows[1].detail:GetText()=="Milk Chocolate" and E.menuHeading:GetText()=="Override for this bar")
click(E.popup); flavorChoice("Milk Chocolate")
assert(flavor.source:GetText()=="Overridden on this bar" and checked(flavor.choice)=="Milk Chocolate")
click(E.popup); flavorChoice("Inherit from "..H.layouts.ansi.name)
assert(base.theme==nil and flavor.source:GetText()=="Inherited from "..H.layouts.ansi.name)
click(E.globalTab)
assert(flavor.source:GetText()=="Global default" and checked(flavor.choice)=="Milk Chocolate")
assert(not E.menuRows[1].detail:IsShown() and not E.menuHeading:IsShown())
click(E.popup); click(E.device)
assert(not E.menuRows[1].check:IsShown() and not E.menuRows[1].detail:IsShown())
click(E.popup); click(E.widgetTab)
assert(E.device:IsVisible() and E.device.caption:GetText()==H.layouts.ansi.name)
click(E.widgetAdd); click(E.widgetLayers[2]); click(E.widgetLayers[3])
local other=group.widgets[2]
click(E.globalTab); choose(E.bg,"Both ends wrapped"); click(E.widgetTab); click(E.stylePage); flavorChoice("Dark Chocolate")
assert(H.db.wrapSide=="both" and other.wrapSide==nil and other.theme=="dark" and other.wrapped==nil)
choose(E.styleTarget,"Shift layer")
assert(E.previewArt.wrappedRight and E.previewArt.wrappedLeft)
flavorChoice("Mint Chocolate")
local side=barView(other)
assert(side and H.ui.paletteFor(side.deck).id=="mint" and side.wrappedRight and side.wrappedLeft)
choose(E.styleHost,"Base bar")
assert(E.styleLayer==2 and E.widgetIndex==1 and not group.owners[2])
assert(H.record("F")[2].id==810 and env.overrides["SHIFT-F"].target.attrs["*spell1"]==810)
assert(E.flavorRow.source:GetText()=="Overridden on this layer")
assert(H.ui.paletteFor(E.previewDeck).id=="mint" and E.previewArt.wrappedLeft and E.previewArt.wrappedRight)
assert(H.ui.paletteFor(side.deck).id=="dark" and side.side=="both")
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
local first=barView(base)
assert(H.ui.paletteFor(first.deck).id=="mint" and first.wrappedLeft and first.wrappedRight)
click(first.settingsButton); assert(E.styleLayer==2 and E.widgetIndex==1); assert(E.widgetTab.selected)
click(E.globalTab)
assert(E.bg.caption:GetText()=="Both ends wrapped" and checked(E.bg)=="Both ends wrapped")
assert(E.columnLabels[1]:GetText()=="Chocolate bar" and E.columnLabels[2]:GetText()=="Minimal styles")
local names={"Left wrapped","Right wrapped","Both ends wrapped","Unwrapped","Keycaps only","Outlined slots","Actions only"}
for i,name in ipairs(names) do
    local row=E.menuRows[i]
    assert(row:IsVisible() and row.caption:GetText()==name)
    assert(row.point[2]==(i<=4 and 4 or 222) and row.point[3]==-28-((i-1)%4)*27)
end
for i=#names+1,#E.menuRows do assert(not E.menuRows[i]:IsVisible()) end
click(E.popup)
for _,name in ipairs({"Unwrapped","Keycaps only","Outlined slots","Actions only"}) do
    choose(E.bg,name)
    assert(E.bg.caption:GetText()==name and H.db.wrapSide==nil)
    assert(not first.wrapped and not side.wrapped and not first.headerPaper:IsShown() and not side.rollBody:IsShown())
end
choose(E.bg,"Left wrapped")
assert(first.wrappedLeft and side.wrappedLeft and not first.wrappedRight)
choose(E.bg,"Right wrapped")
assert(first.wrappedRight and side.wrappedRight and not first.wrappedLeft)
click(E.titleBars)
assert(not E.columnLabels[1]:IsVisible() and not E.columnLabels[2]:IsVisible())
click(E.popup)
-- The key editor previews the owner for its own selection. A HUD gear can
-- open another layer without changing the selected mapping.
H.openEditor("F",3)
assert(E.tab=="controls" and H.ui.paletteFor(E.deck).id=="dark" and E.art.wrappedRight)
E.panel:Hide(); SettingsPanel:Hide()
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
click(first.settingsButton)
assert(E.toastText:GetText():find("after combat",1,true))
local key=first.tiles[1]
key.scripts.OnClick(key,"RightButton",false)
SlashCmdList.CHOCOLATEBARS("")
assert(not SettingsPanel:IsShown() and E.tab=="controls" and E.id=="F" and E.layer==3)
SettingsPanel:Show() -- A different Blizzard Settings category is visible.
click(first.settingsButton)
assert(not E.panel:IsShown() and E.tab=="controls")
SettingsPanel:Hide()
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not SettingsPanel:IsShown())
click(first.settingsButton); assert(E.panel:IsVisible() and E.styleLayer==2 and E.layer==3); assert(E.widgetTab.selected)
click(E.controlTab); assert(E.layer==3 and E.scope:IsVisible())

click(E.globalTab); choose(E.bg,"Left wrapped")
choose(E.device,H.layouts.right.name)
assert(E.previewArt.side=="left" and E.previewArt.wrappedLeft and not E.previewArt.wrappedRight)
click(E.globalTab); choose(E.bg,"Right wrapped")
choose(E.device,H.layouts.right.name)
assert(E.previewArt.side=="right" and E.previewArt.wrappedRight and not E.previewArt.wrappedLeft)
choose(E.device,H.layouts.ansi.name)
-- Both devices are following the same global default.
assert(E.previewArt.wrappedRight and not E.previewArt.wrappedLeft)
local _,handSide=H.presentation("right")
assert(handSide=="right")
choose(E.bg,"Right wrapped")
assert(E.previewArt.wrappedRight and not E.previewArt.wrappedLeft)
local saved=CopyTable(H.db)
assert(H.openDB(saved,CopyTable(H.char)) and H.apply())
group=H.viewSettings("ansi")
side=barView(group.widgets[2])
assert(group.widgets[2].theme=="dark" and group.widgets[2].wrapSide==nil and side.wrappedRight and not side.wrappedLeft)
assert(group.flavors[2]=="mint" and group.owners[3]==side.settings.id)
-- Saves from the two-dropdown UI must open on the effective style without a new selection.
for _,entry in ipairs({{"wrapped",false,names[1]},{"wrapped","left",names[1]},
    {"wrapped","right",names[2]},{"wrapped","both",names[3]},{"unwrapped","right",names[4]},
    {"keycaps","left",names[5]},{"outlined","both",names[6]},{"actions","right",names[7]}}) do
    local previous=CopyTable(saved)
    previous.barArtwork=entry[1]; previous.wrapSide=entry[2] or nil
    assert(H.openDB(previous,CopyTable(H.char)) and H.apply())
    click(E.globalTab)
    assert(E.bg.caption:GetText()==entry[3] and checked(E.bg)==entry[3])
    click(E.popup)
end
click(E.widgetTab)
-- Obsolete wrapping overrides are discarded while the flavor and assignments survive.
local old=CopyTable(H.db)
old.barArtwork=nil; old.artwork=false; old.wrapped=true; old.bareKeyStyle="outlined"
old.views.ansi.widgets[2].wrapSide="right"; old.views.ansi.widgets[2].wrapped=true
old.layerWrappers={[3]=true}; old.layerEnds={[3]="right"}; old.layerThemes[3]="ruby"; old.views.ansi.flavors=nil
assert(H.openDB(old,CopyTable(H.char)) and H.apply())
other=H.viewSettings("ansi").widgets[2]; side=barView(other)
assert(H.db.barArtwork=="outlined" and H.db.wrapped==nil and H.db.layerWrappers==nil and H.db.layerEnds==nil)
assert(other.wrapSide==nil and other.wrapped==nil and not side.wrapped and H.ui.paletteFor(side.deck).id=="ruby")
assert(H.record("F")[2].id==810)
-- Upgrading a combined Tartarus layout preserves the bars without guessing the model.
local legacy=CopyTable(H.db); legacy.layout="tartarus"; legacy.tartarusModel=nil
assert(H.openDB(legacy,CopyTable(H.char)) and H.apply())
click(E.globalTab)
assert(E.device.caption:GetText()=="Tartarus V2 / Pro" and E.getProfile.caption:GetText()=="Choose model")
click(E.getProfile); assert(E.popup:IsVisible() and not E.profileGuide); click(E.popup)
local refill=H.viewSettings("tartarus")
assert(H.put("K1",1,{kind="spell",id=810}) and H.apply())
local snapshot=H.live
for _,model in ipairs({"V2","Pro"}) do
    choose(E.device,"Tartarus "..model)
    assert(H.db.layout==(model=="V2" and "tartarus" or "tartarusPro") and H.db.tartarusModel==model and E.device.caption:GetText()=="Tartarus "..model)
    assert((H.live==snapshot)==(model=="V2") and H.viewSettings("tartarus")==refill and H.live.records.K1[1].id==810)
    assert(E.profileHint:IsVisible() and E.profileHint:GetText():find("Synapse 4",1,true))
    click(E.device)
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() then assert(row.selected==(row.caption:GetText()=="Tartarus "..model)) end
    end
    click(E.popup)
    assert(E.getProfile.caption:GetText()=="Get "..model.." profile")
    click(E.getProfile)
    local file="ChocolateBars-Tartarus-"..model..".synapse4"
    assert(E.profileGuide:IsVisible() and E.profileTitle:GetText()=="Tartarus "..model.." setup")
    assert(E.profileLink.focused and E.profileLink.highlightedText=="https://github.com/AlexAllocated/chocolatebars/raw/refs/heads/main/profiles/"..file)
    assert(E.profilePath:GetText()=="Interface/AddOns/chocolatebars/profiles/"..file)
    E.profileLink:SetText("x"); E.profileLink.scripts.OnTextChanged(E.profileLink,true)
    assert(E.profileLink:GetText()==E.profileLink.highlightedText and E.profileLink:GetText()==E.profileLink.url)
    E.profileLink.scripts.OnEscapePressed(E.profileLink)
    assert(not E.profileGuide:IsVisible() and not E.profileLink.focused)
end
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
H.refreshEditor(); assert(E.device.caption:GetText()=="Tartarus Pro")
click(E.controlTab); assert(E.device:IsVisible() and E.getProfile:IsVisible()); click(E.getProfile)
assert(E.profileGuide:IsVisible() and E.profileTitle:GetText()=="Tartarus Pro setup")
E.profileLink.scripts.OnEscapePressed(E.profileLink)
choose(E.device,H.layouts.right.name)
assert(E.tab=="controls" and E.controls:IsVisible() and H.live.layout==H.layouts.right and not E.profileHint:IsVisible())
click(E.widgetTab); click(E.layoutPage); choose(E.device,"Tartarus V2")
assert(E.tab=="bars" and E.layoutPane:IsVisible() and E.device:IsVisible() and E.getProfile:IsVisible())
choose(E.device,"Tartarus Pro"); click(E.getProfile); E.panel:Hide()
assert(not E.profileGuide:IsShown() and not E.profileLink.focused)
E.panel:Show(); choose(E.device,H.layouts.ansi.name)
assert(not E.getProfile:IsVisible() and not E.profileHint:IsVisible() and H.db.tartarusModel=="Pro")
print("Passed Tartarus model selection, setup links, retained mappings and saved profiles.")
print("Passed fresh settings, all appearance scopes, moving and pinning layer styles, both previews, HUD gears, device defaults and saved-data compatibility.")
