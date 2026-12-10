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
assert(E.styleRows.theme.source:GetText()=="From shared defaults")
click(E.widgetAdd); click(E.widgetLayers[2]); click(E.widgetLayers[3])
local other=group.widgets[2]
click(E.stylePage); style("wrapSide","Both ends"); style("theme","Dark Chocolate")
assert(other.wrapSide=="both" and other.theme=="dark" and other.wrapped==nil)
choose(E.styleTarget,"Shift layer")
assert(E.styleRows.wrapSide.source:GetText()=="From Bar 2" and E.previewArt.wrappedRight and E.previewArt.wrappedLeft)
style("theme","Mint Chocolate")
local side=barView(other)
assert(side and H.ui.paletteFor(side.deck).id=="mint" and side.wrappedRight and side.wrappedLeft)
choose(E.styleHost,"Base bar")
assert(E.styleLayer==2 and E.widgetIndex==1 and not group.owners[2])
assert(H.record("F")[2].id==810 and env.overrides["SHIFT-F"].target.attrs["*spell1"]==810)
assert(E.styleRows.theme.source:GetText()=="Set here" and E.styleRows.wrapSide.source:GetText()=="From shared defaults")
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
style("wrapSide","Use Base bar"); style("wrapped","Use Base bar")
assert(H.db.layerEnds[2]==nil and H.db.layerWrappers[2]==nil)
click(E.defaults); style("wrapSide","Both ends"); style("wrapped","Unwrapped")
assert(not E.styleRows.wrapSide:IsVisible() and not first.wrapped and not side.wrapped)
click(E.widgetRows[2]); style("wrapped","Wrapped")
assert(side.wrappedRight and side.wrappedLeft and E.styleRows.wrapped.source:GetText()=="Set here")
-- The key editor previews the owner for its own selection. A HUD gear can
-- open another layer without changing the selected mapping.
H.openEditor("F",3)
assert(E.tab=="controls" and H.ui.paletteFor(E.deck).id=="dark" and E.art.wrappedRight)
click(first.settingsButton); assert(E.styleLayer==2 and E.layer==3)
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
print("Passed fresh settings, all appearance scopes, moving and pinning layer styles, both previews, HUD gears, device defaults and saved-data compatibility.")
