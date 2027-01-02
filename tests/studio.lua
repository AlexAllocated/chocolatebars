-- Exercise the actual settings entry point and every level of the device tree.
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
    click(id)
    for _,b in ipairs(e.menuRows) do
        if b.caption:GetText()==name and b:IsVisible() then click(b);return end
    end
    error("missing option "..name)
end
assert(e.globalTab.selected and e.globalPages.appearance:IsVisible())
click(e.deviceTab)
assert(e.page=="device" and s.stage:IsVisible() and e.body:IsVisible() and e.deviceTab.selected)
-- A live flavor change repaints existing studio controls, even during hover.
local originalFlavor=H.sharedFlavor()
local function matches(c,role)
    for i=1,3 do assert(c[i]==H.ui.palette[role][i],role) end
end
local button=s.buttons.flavor
for _,palette in ipairs(H.ui.themeOrder) do
    button.scripts.OnEnter(button)
    H.selectTheme(palette.id)
    matches(button.bg.tint,"hover")
    button.scripts.OnLeave(button)
    matches(button.bg.tint,"line")
    matches(button.mark.tint,"accent")
    matches(button.hint.textColor,"muted")
    matches(s.labels.title.textColor,"ink")
    matches(s.labels.flavor.textColor,"accent")
    matches(s.rules.title.color,"line")
    matches(s.buttons.keys.bg.tint,"primary")
    matches(s.buttons.keys.caption.textColor,"onPrimary")
end
H.selectTheme(originalFlavor)
local id=H.db.layout
local original=H.current().name
choose("change","Naga / MMO 12")
assert(H.db.layout=="mouse12" and s.buttons.plates:IsVisible() and #H.activeDevices()==1)
choose("change",original)
assert(H.db.layout==id and #H.activeDevices()==1 and s.frames[1].layoutID==id)
choose("art","Unwrapped")
click("enable"); assert(not H.live.enabled and H.live.devices[id].disabled)
click("enable"); assert(H.live.enabled)
click("add");click("pickmouse12")
local g=H.db.views.mouse12
assert(H.db.layout=="mouse12" and #H.activeDevices()==2)
assert(not s.buttons.navaddBar:IsVisible())
click("follow2");click("navaddBar");click("layer2")
assert(e.widgetTab.selected and e.widgetIndex==2 and #g.widgets==2 and H.ownsLayer(g,g.widgets[2],2))
click(e.layoutPage);click(e.widgetLayers[3]);assert(H.ownsLayer(g,g.widgets[2],3))
click(e.stylePage);choose(e.flavorRow.choice,"Mint Chocolate")
assert(g.widgets[2].theme=="mint")
click(e.deviceTab);assert(s.count==2)
-- In WoW a FontString with no text can return nil. Replay has only an icon.
local replay=s.buttons.replay
assert(not replay.caption:GetText() or replay.caption:GetText()=="")
replay.caption:SetText(nil)
replay.scripts.OnEnter(replay)
assert(GameTooltip:GetOwner()==replay and GameTooltip.text==H.L("Replay wrapper animation"))
assert(GameTooltip.detail==e.previewReplay.helpText())
click("replay")
H.ui.refreshHelp()
assert(GameTooltip.text==H.L("Replay wrapper animation"))
replay.scripts.OnLeave(replay)
assert(not GameTooltip:IsShown())
assert(s.frames[1].carton.cover.tex~=s.frames[2].carton.cover.tex)
click("mirror");click("extras")
assert(H.current().mirror and H.current().extras)
-- Changing the side plate must keep the added mouse and its attached bars.
local first,second=g.widgets[1],g.widgets[2]
local anchor=H.editProfiles.placement(first,true)
anchor.x,anchor.y,anchor.scale=.34,.45,.82
local child=H.editProfiles.placement(second,true)
child.dockTo,child.dockSide=first.id,1
choose("art","Unwrapped")
choose("plates","Basilisk / 3")
assert(H.db.layout=="mouse3" and H.db.views.mouse3==g and g.follow and g.mirror and g.extras)
assert(H.db.barArtwork=="wrapped" and H.presentation("mouse3")=="unwrapped" and H.deviceOf(first)=="mouse3")
assert(H.editProfiles.placement(first)==anchor and H.viewScale(second)==.82)
assert(H.live.devices.mouse3.inputs.M1=="BUTTON4" and not H.live.devices.mouse12)
assert(s.count==2 and s.frames[1].layoutID=="mouse3")
choose("plates","Naga / MMO 12")
assert(g==H.db.views.mouse12 and H.live.devices.mouse12.inputs.M1=="NUMPAD1")
assert(H.viewScale(second)==.82 and H.editProfiles.placement(second).dockTo==first.id)
click("add");click("picktartarusV2Pro");click("navthumb");click("thumbFollow2")
assert(H.db.views.tartarusV2Pro.thumbFollow)
choose("target","Shift layer")
click(e.controlTab)
assert(e.id==H.current().thumbBar.keys[1].id and e.layer==2)
click(e.deviceTab)
assert(e.page=="thumb" and e.styleLayer==2)
choose("position","Detached")
assert(H.thumbMode()=="detached")
click("done");click("keys");assert(e.controls:IsVisible() and not s.root:IsVisible())
click(e.home);assert(e.globalTab.selected);click(e.sectionButtons.cues); assert(e.globalPages.cues:IsVisible())
click(e.deviceTab);click("remove")
click("nav"..id)
assert(s.buttons.art.caption:GetText()=="Unwrapped")
click("navmouse12");click("follow1")
assert(s.count==1 and not s.frames[2].root:IsVisible() and #g.widgets==2)
click("follow2");click("navbar2");click(e.layoutPage);click(e.widgetRemove);click(e.deviceTab)
assert(#g.widgets==1 and H.ownsLayer(g,g.widgets[1],2))
for _,ids in ipairs({H.layoutOrder,H.mouseOrder}) do
    for _,which in ipairs(ids) do
        click("add");click("pick"..which)
        assert(H.db.layout==which and s.frames[1].layoutID==which and s.buttons.change:IsVisible())
        for name,b in pairs(s.buttons) do
            if b:IsVisible() then
                local x,y=b.point[4],-b.point[5]
                assert(x>=0 and y>=62 and x+b:GetWidth()<=900 and y+b:GetHeight()<=575,name)
                if x<300 then assert(y>=145,"device picker overlaps "..name) end
                assert(b.caption:GetWidth()>0,name)
            end
        end
    end
end
-- Side buttons edits the current mouse, it should not jump to a second device.
click("plates")
local count=0
for _,row in ipairs(e.menuRows) do
    if row:IsVisible() then
        count=count+1
        assert(row.caption:GetText()==s.api.name(H.db.layout))
    end
end
assert(count==1)
print("Device studio navigation, previews, modifier routing, controls and all 14 devices passed.")
