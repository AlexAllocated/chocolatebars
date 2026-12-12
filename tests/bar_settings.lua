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
local function style(field,value) choose(E.styleRows[field].choice,value) end
local function barView(w)
    for v in pairs(H.editMode.handles) do
        if v.root:IsShown() and v.settings==w then return v end
    end
end

env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.put("F",2,{kind="spell",id=810}) and H.apply())
H.openEditor()
local group=H.viewSettings("ansi")
local base=group.widgets[1]
assert(E.tab=="bars" and E.widgetIndex==1 and E.styleTarget.caption:GetText()=="Whole bar")
H.openEditor("F",2)
click(barView(base).settingsButton)
assert(E.tab=="bars" and E.shared and not E.styleLayer and E.styleRows.theme.source:GetText()=="Shared default")
click(E.widgetRows[1])
assert(E.styleRows.theme.source:GetText()=="Inherited from shared defaults")
-- Pinning the current flavor and inheriting it look identical on the HUD.
-- Settings must identify which choice will follow the next parent change.
local flavor=E.styleRows.theme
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
assert(checked(flavor.choice)=="Inherit from shared defaults")
assert(E.menuRows[1].detail:GetText()=="Milk Chocolate" and E.menuHeading:GetText()=="Override for this bar")
click(E.popup); style("theme","Milk Chocolate")
assert(flavor.source:GetText()=="Overridden on this bar" and checked(flavor.choice)=="Milk Chocolate")
click(E.popup); style("theme","Inherit from shared defaults")
assert(base.theme==nil and flavor.source:GetText()=="Inherited from shared defaults")
click(E.defaults)
assert(flavor.source:GetText()=="Shared default" and checked(flavor.choice)=="Milk Chocolate")
assert(not E.menuRows[1].detail:IsShown() and not E.menuHeading:IsShown())
click(E.popup); click(E.device)
assert(not E.menuRows[1].check:IsShown() and not E.menuRows[1].detail:IsShown())
click(E.popup)
click(E.widgetAdd); click(E.widgetLayers[2]); click(E.widgetLayers[3])
local other=group.widgets[2]
click(E.stylePage); style("wrapSide","Both ends"); style("theme","Dark Chocolate")
assert(other.wrapSide=="both" and other.theme=="dark" and other.wrapped==nil)
choose(E.styleTarget,"Shift layer")
assert(E.styleRows.wrapSide.source:GetText()=="Inherited from Bar 2" and E.previewArt.wrappedRight and E.previewArt.wrappedLeft)
style("theme","Mint Chocolate")
local side=barView(other)
assert(side and H.ui.paletteFor(side.deck).id=="mint" and side.wrappedRight and side.wrappedLeft)
choose(E.styleHost,"Base bar")
assert(E.styleLayer==2 and E.widgetIndex==1 and not group.owners[2])
assert(H.record("F")[2].id==810 and env.overrides["SHIFT-F"].target.attrs["*spell1"]==810)
assert(E.styleRows.theme.source:GetText()=="Overridden on this layer" and E.styleRows.wrapSide.source:GetText()=="Inherited from Base bar (shared defaults)")
assert(H.ui.paletteFor(E.previewDeck).id=="mint" and E.previewArt.wrappedLeft and not E.previewArt.wrappedRight)
assert(H.ui.paletteFor(side.deck).id=="dark" and side.side=="both")
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
local first=barView(base)
assert(H.ui.paletteFor(first.deck).id=="mint" and first.wrappedLeft and not first.wrappedRight)
click(first.settingsButton); assert(E.styleLayer==2 and E.widgetIndex==1)
style("wrapSide","Right end"); style("wrapped","Unwrapped")
assert(not E.styleRows.wrapSide:IsVisible() and not first.wrapped and H.db.layerEnds[2]=="right")
style("wrapped","Wrapped")
assert(E.styleRows.wrapSide:IsVisible() and first.wrappedRight and not first.wrappedLeft)
style("wrapSide","Inherit from Base bar"); style("wrapped","Inherit from Base bar")
assert(H.db.layerEnds[2]==nil and H.db.layerWrappers[2]==nil)
click(E.defaults); style("wrapSide","Both ends"); style("wrapped","Unwrapped")
assert(not E.styleRows.wrapSide:IsVisible() and not first.wrapped and not side.wrapped)
click(E.widgetRows[2]); style("wrapped","Wrapped")
assert(side.wrappedRight and side.wrappedLeft and E.styleRows.wrapped.source:GetText()=="Overridden on this bar")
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
SlashCmdList.HANDCASTER("")
assert(not SettingsPanel:IsShown() and E.tab=="controls" and E.id=="F" and E.layer==3)
SettingsPanel:Show() -- A different Blizzard Settings category is visible.
click(first.settingsButton)
assert(not E.panel:IsShown() and E.tab=="controls")
SettingsPanel:Hide()
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not SettingsPanel:IsShown())
click(first.settingsButton); assert(E.panel:IsVisible() and E.styleLayer==2 and E.layer==3)
click(E.controlTab); assert(E.layer==3 and E.scope:IsVisible())

click(E.widgetTab); click(E.defaults); style("wrapped","Wrapped"); style("wrapSide","Keyboard default (left)")
choose(E.device,H.layouts.right.name)
assert(E.previewArt.side=="right" and E.previewArt.wrappedRight and not E.previewArt.wrappedLeft)
choose(E.device,H.layouts.ansi.name)
local saved=CopyTable(H.db)
assert(H.openDB(saved,CopyTable(H.char)) and H.apply())
group=H.viewSettings("ansi")
side=barView(group.widgets[2])
assert(group.widgets[2].theme=="dark" and group.widgets[2].wrapSide=="both" and side.wrappedRight)
assert(H.db.layerThemes[2]=="mint" and group.owners[3]==side.settings.id)
-- Existing saved layer choices and a pre-overhaul per-bar end still compose.
group.widgets[2].theme=nil; group.widgets[2].wrapSide="right"; group.widgets[2].wrapped=nil
H.db.layerThemes[3]="ruby"; H.db.layerWrappers[3]=false
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
other=H.viewSettings("ansi").widgets[2]; side=barView(other)
assert(other.wrapSide=="right" and not side.wrapped and H.ui.paletteFor(side.deck).id=="ruby")
-- Upgrading a combined Tartarus layout preserves the bars without guessing the model.
local legacy=CopyTable(H.db); legacy.layout="tartarus"; legacy.tartarusModel=nil
assert(H.openDB(legacy,CopyTable(H.char)) and H.apply())
H.refreshEditor()
assert(E.device.caption:GetText()=="Tartarus V2 / Pro" and E.getProfile.caption:GetText()=="Choose model")
click(E.getProfile); assert(E.popup:IsVisible() and not E.profileGuide); click(E.popup)
local refill=H.viewSettings("tartarus")
assert(H.put("K1",1,{kind="spell",id=810}) and H.apply())
local snapshot=H.live
for _,model in ipairs({"V2","Pro"}) do
    choose(E.device,"Tartarus "..model)
    assert(H.db.layout=="tartarus" and H.db.tartarusModel==model and E.device.caption:GetText()=="Tartarus "..model)
    assert(H.live==snapshot and H.viewSettings("tartarus")==refill and H.live.records.K1[1].id==810)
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
click(E.controlTab); assert(not E.getProfile:IsVisible())
click(E.widgetTab); click(E.getProfile); E.panel:Hide()
assert(not E.profileGuide:IsShown() and not E.profileLink.focused)
E.panel:Show(); choose(E.device,H.layouts.ansi.name)
assert(not E.getProfile:IsVisible() and not E.profileHint:IsVisible() and H.db.tartarusModel=="Pro")
print("Passed Tartarus model selection, setup links, retained mappings and saved profiles.")
print("Passed fresh settings, all appearance scopes, moving and pinning layer styles, both previews, HUD gears, device defaults and saved-data compatibility.")
