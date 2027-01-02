-- Walk the real Studio menus from the global defaults down to one modifier.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
ChocolateBarsDB={layout="ansi"};env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
env.event("PLAYER_ENTERING_WORLD",false,true); H.finishWrapperPeels();H.openEditor()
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
local function playing(v)
    if v.layout.mouse then return v.carton and v.carton.frame:IsVisible() end
    return v.peeling and v.peeling.run
end
local function change(w,field,label)
    H.finishWrapperPeels()
    choose(field,label)
    local preview=e.page and s.frames[1] or e.previewArt
    local actual=view(w)
    local story=H.db.layout.."/"..(e.page or e.tab).."/"..label
    assert(playing(preview),story.." missed preview")
    assert(playing(actual),story.." missed HUD")
    assert(playing(actual)==playing(preview),story.." separate clocks")
    assert(H.arranging,story.." locked Arrange")
end
local function cycle(w)
    for _,label in ipairs({"Both ends wrapped","Right wrapped","Unwrapped","Keycaps only",
            "Outlined slots","Actions only","Left wrapped"}) do change(w,"art",label) end
    change(w,"flavor","Mint Chocolate")
    change(w,"flavor","Milk Chocolate")
end

for _,id in ipairs({"ansi","tartarusV2Pro","mouse3"}) do
    click(e.deviceTab)
    if id~="ansi" then click("add");click("pick"..id) end
    if id=="mouse3" then click("follow2") end
    local g=H.db.views[id]
    local first=g.widgets[1]
    H.setArranging(true)
    click(e.globalTab)
    cycle(first)
    click(e.deviceTab)
    cycle(first)
    click("navbar1")
    cycle(first)
    choose("target","Base layer")
    cycle(first)
    H.finishWrapperPeels()
    click(e.deviceTab)
    choose("art","Right wrapped")
    choose("flavor","Dark Chocolate")
    assert(s.frames[1].side=="right" and H.ui.paletteFor(s.frames[1].deck).id=="dark")
    assert(playing(s.frames[1]))
    if not g.thumb then assert(not playing(view(first)),id.." pinned child replayed") end
    if g.thumb then
        click("navthumb")
        change(first,"flavor","Mint Chocolate")
        change(first,"art","Unwrapped")
        click("thumbFollow2")
        choose("target","Shift layer")
        env.mods=1;env.event("MODIFIER_STATE_CHANGED")
        change(first,"flavor","Milk Chocolate")
        env.mods=0;env.event("MODIFIER_STATE_CHANGED")
    end
    H.finishWrapperPeels()
end
-- Compact HUD overrides should not squash the full device sample. Changing
-- the device default here must leave every pinned bar in its compact shape.
local mouse=H.db.views.mouse3.widgets[1]
click("navbar1")
choose("target","Whole bar")
choose("art","Keycaps only")
choose("target","Base layer")
choose("art","Keycaps only")
assert(view(mouse).layout.mini)
click(e.deviceTab)
assert(not s.frames[1].layout.mini and s.frames[1].wrapped,"squashed default mouse")
choose("art","Inherit from Global")
choose("art","Right wrapped")
assert(not s.frames[1].layout.mini and view(mouse).layout.mini)
H.setWrapperAnimations(false)
choose("art","Unwrapped")
assert(not playing(s.frames[1]) and not playing(view(H.db.views.mouse3.widgets[1])))
click("replay")
assert(playing(s.frames[1]) and playing(view(H.db.views.mouse3.widgets[1])))
print("Verified preview and HUD animation changes across Global, Device, Bar, Layer and the attached thumb bar.")
