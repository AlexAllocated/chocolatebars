-- Walk the real Studio menus from the global defaults down to one modifier.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
H.openEditor()
local e=H.editor
local s=e.studio
local function click(id)
    local b=type(id)=="table" and id or s.buttons[id]
    assert(b and b:IsVisible() and b:IsEnabled(),tostring(id))
    b.scripts.OnClick(b,"LeftButton",false)
end
local function choose(id,name)
    if not e.page then
        id=({target=e.styleTarget,art=e.tab=="global" and e.bg or e.artworkRow.choice,flavor=e.flavorRow.choice})[id]
    end
    click(id)
    for _,b in ipairs(e.menuRows) do
        if b.caption:GetText()==name and b:IsVisible() then click(b);return end
    end
    error("missing option "..name)
end

local function view(w)
    for v in pairs(H.editMode.handles) do
        if v.root:IsShown() and v.settings==w then return v end
    end
    error("missing live bar")
end
local g=H.db.views.ansi
local bar=g.widgets[1]
local function check(w,n,flavor,artwork,source)
    local f,from=H.flavorValue(w,n)
    local a,parent=H.artworkValue(w,n)
    assert(f==flavor and a==artwork,tostring(f).."/"..tostring(a))
    assert(from==source and parent==source,from.."/"..parent)
end
click(e.globalTab)
choose("art","Both ends wrapped")
choose("flavor","Mint Chocolate")
check(bar,2,"mint","both","defaults")
click(e.deviceTab)
choose("art","Unwrapped")
choose("flavor","Dark Chocolate")
check(bar,2,"dark","unwrapped","device")
click("navbar1")
assert(not s.api.styleInfo(true).pinned)
local device=s.api.styleInfo(false).parent
choose("art","Left wrapped")
choose("flavor","Milk Chocolate")
check(bar,2,"chocolate","left","bar")
choose("target","Shift layer")
assert(s.api.styleInfo(false).parent=="Base bar")
choose("art","Outlined slots")
choose("flavor","Neapolitan")
check(bar,2,"neapolitan","outlined","layer")
check(bar,1,"chocolate","left","bar")
env.mods=1;env.event("MODIFIER_STATE_CHANGED")
local v=view(bar)
assert(not v.showArtwork and v.tiles[1].slotRim:IsShown())
assert(H.ui.paletteFor(v.deck).id=="neapolitan")
env.combat=true;env.event("PLAYER_REGEN_DISABLED")
H.setArtwork(bar,2,"right")
H.changed()
assert(not v.showArtwork and v.tiles[1].slotRim:IsShown())
env.combat=false;env.event("PLAYER_REGEN_ENABLED")
v=view(bar)
assert(v.wrappedRight and not v.wrappedLeft and not v.tiles[1].slotRim:IsShown())
env.mods=0;env.event("MODIFIER_STATE_CHANGED")
assert(v.wrappedLeft and not v.wrappedRight)
choose("art","Inherit from Base bar")
choose("flavor","Inherit from Base bar")
check(bar,2,"chocolate","left","bar")
choose("target","Whole bar")
choose("art","Inherit from "..device)
choose("flavor","Inherit from "..device)
check(bar,2,"dark","unwrapped","device")
click(e.deviceTab)
choose("art","Inherit from Global")
choose("flavor","Inherit from Global")
check(bar,2,"mint","both","defaults")
-- Pin the same values as the defaults, then change the defaults.
choose("art","Both ends wrapped")
choose("flavor","Mint Chocolate")
click("add");click("pickmouse12")
local other=H.db.views.mouse12.widgets[1]
click(e.globalTab)
choose("art","Right wrapped")
choose("flavor","Milk Chocolate")
check(bar,2,"mint","both","device")
check(other,2,"chocolate","right","defaults")
-- An override follows a layer when it moves, and belongs to its own device.
H.setArtwork(bar,2,"outlined");H.setFlavor(bar,2,"neapolitan")
local shift=H.addWidget("ansi")
H.toggleWidgetLayer(g,shift,2)
check(shift,2,"neapolitan","outlined","layer")
check(other,2,"chocolate","right","defaults")
H.setArtwork(shift,2,nil);H.setFlavor(shift,2,nil)
check(shift,2,"mint","both","device")
-- Transfer saved device appearances and the old shared layer style once.
local legacy={layout="ansi",theme="chocolate",barArtwork="wrapped",wrapSide="right",
    devices={"ansi","mouse12"},layerThemes={[2]="mint"},views=CopyTable(H.db.views)}
for _,device in pairs(legacy.views) do
    device.flavors,device.artwork,device.theme=nil,nil,nil
end
legacy.views.ansi.presentation={art="wrapped",side="right"}
legacy.views.mouse12.presentation={art="keycaps"}
assert(H.openDB(legacy,{}))
assert(H.artworkValue(nil,nil,"mouse12")=="keycaps" and H.artworkValue(nil,nil,"ansi")=="right")
local keys,mouse=legacy.views.ansi.widgets[1],legacy.views.mouse12.widgets[1]
assert(H.flavorValue(keys,2)=="mint" and H.flavorValue(mouse,2)=="mint")
H.setFlavor(keys,2,nil)
assert(H.flavorValue(keys,2)=="chocolate" and H.flavorValue(mouse,2)=="mint")
assert(H.openDB(legacy,{}))
assert(H.flavorValue(keys,2)=="chocolate" and H.flavorValue(mouse,2)=="mint")
print("Studio inheritance, pinning, modifier changes, combat staging and device isolation passed.")
