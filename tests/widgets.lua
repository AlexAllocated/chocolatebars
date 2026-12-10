local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
HandCasterDB={layout="left"}
env.nativeLayout={layoutName="Raid",layoutType=1}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
for n=1,8 do assert(H.put("F",n,{kind="spell",id=810+n})) end
assert(H.apply())
local g=H.viewSettings("left")
local E=H.editor
local function click(b) assert(b:IsEnabled()); b.scripts.OnClick(b) end
local function view(w)
    for v in pairs(H.editMode.handles) do if v.root:IsShown() and v.settings==w then return v end end
end
local function tile(w)
    for _,b in ipairs(view(w).tiles) do if b.key.id=="F" then return b end end
end
local function mods(n) env.mods=n-1; env.event("MODIFIER_STATE_CHANGED") end
H.openEditor(); click(E.widgetTab)
local base=g.widgets[1]
click(E.layoutPage)
assert(#g.widgets==1 and E.widgetTitle:GetText()=="Base bar" and not E.widgetRemove:IsEnabled())
click(E.widgetAdd)
local side=g.widgets[2]
assert(not view(side) and not E.widgetMove:IsEnabled() and not E.widgetLayers[1]:IsEnabled())
click(E.widgetLayers[2]); click(E.widgetLayers[3])
assert(side.home==2 and E.widgetMove:IsEnabled() and g.owners[2]==side.id and g.owners[3]==side.id)
assert(E.widgetRows[1].summary:GetText()=="Base, Alt + 4 more")
assert(E.widgetLayers[2].check.tex=="Interface\\Buttons\\UI-CheckBox-Check")
for n=1,8 do
    mods(n)
    local sideActive=n==2 or n==3
    assert(view(base).displayLayer==(sideActive and 1 or n))
    assert(view(side).displayLayer==(sideActive and n or 2))
    assert(tile(base).displayAction.id==810+view(base).displayLayer)
    assert(tile(side).displayAction.id==810+view(side).displayLayer)
    assert(tile(base).face.alpha==(sideActive and H.live.inactive or 1))
    local token=H.layers[n].prefix:upper().."F"
    assert(env.overrides[token].target.attrs["*spell1"]==810+n)
end
-- The release chord resolves on the drop target. A second widget's default
-- is a valid mouse destination even when its modifier isn't held.
mods(1)
env.cursor={"spell",0,0,812}; env.event("CURSOR_CHANGED")
click(tile(side).dropTarget)
assert(H.record("F")[2].id==812 and H.record("F")[1].id==811)
click(E.widgetHome); click(E.menuRows[2])
assert(view(side).displayLayer==3 and side.home==3)
H.selectLayerTheme(3,"ruby")
assert(view(side).shell.tex==H.ui.media.."RubyTypingKeysLeft")
local widgetID=side.id
H.saveViewPosition(view(side),360,270); H.setViewScale(side,1.25)
click(E.widgetAdd); local third=g.widgets[3]
click(E.widgetLayers[3])
assert(side.home==2 and g.owners[3]==third.id and view(side).displayLayer==2)
click(E.widgetRows[1]); click(E.layoutPage); click(E.widgetLayers[3])
assert(not view(third) and not g.owners[3])
mods(3); assert(view(base).displayLayer==3)
-- Pending ownership changes are applied after combat, along with their secure routes.
mods(2); env.combat=true; env.event("PLAYER_REGEN_DISABLED")
click(E.widgetRows[3]); click(E.layoutPage); click(E.widgetLayers[2])
assert(H.pending and view(side).displayLayer==2 and not view(third))
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not view(side) and view(third).displayLayer==2)
click(E.widgetRemove)
assert(#g.widgets==2 and not g.owners[2] and view(base).displayLayer==2)
click(E.widgetRows[2]); click(E.layoutPage); click(E.widgetLayers[2])
local position=H.viewPosition(view(side))
assert(position.x==.25 and position.y==.3 and position.scale==1.25)
local saved,character=CopyTable(H.db),CopyTable(H.char)
H.openDB(saved,character); assert(H.apply()); g=H.viewSettings("left")
assert(g.widgets[2].id==widgetID and g.owners[2]==widgetID and H.viewPosition(view(g.widgets[2])).scale==1.25)
H.db.layout="right"; assert(H.apply())
assert(#H.viewSettings("right").widgets==1 and H.viewSettings("right").widgets[1].home==1)
H.db.layout="left"; assert(H.apply())
assert(view(g.widgets[2]).displayLayer==2)
print("Passed Base fallback, mixed bar layers, exact chords, shared bindings, drops, themes, ownership transfer, combat deferral, removal, reload and profile placement.")
