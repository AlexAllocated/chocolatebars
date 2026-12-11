local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
HandCasterDB={layout="left",inactive=.35,wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local cues=H.db.inactiveCues
assert(not cues.matte and cues.foil and not cues.print and cues.fade)
assert(H.db.inactive==.35 and H.live.inactive==.35)
local group=H.viewSettings("left")
local function view(bar)
    for v in pairs(H.editMode.handles) do if v.settings==bar and v.root:IsShown() then return v end end
end
local function checkSingle(v,layer)
    assert(v.displayLayer==layer and v.activeCaption)
    assert(not v.foilTab:IsShown() and not v.printMark:IsShown() and not v.underline:IsShown())
    assert(not v.matte and v.shell:GetAlpha()==1 and v.tiles[1].face:GetAlpha()==1)
    assert(v.root:GetAlpha()==v.settings.opacity)
    if not v.paperHeader then
        for i,channel in ipairs(H.ui.paletteFor(v.title).hudInk) do assert(v.title.textColor[i]==channel) end
    end
end
checkSingle(view(group.widgets[1]),1)
local second=H.addWidget("left")
assert(H.apply() and not view(second))
checkSingle(view(group.widgets[1]),1)
H.toggleWidgetLayer(group,second,2)
group.widgets[1].opacity,second.opacity=.8,.9
assert(H.put("F",1,{kind="spell",id=810}))
assert(H.put("F",2,{kind="spell",id=812}))
assert(H.apply())
local base,shift=view(group.widgets[1]),view(second)
local target=env.overrides.F.target
H.openEditor("F",1)
local E=H.editor
local function click(button) button.scripts.OnClick(button) end
click(E.generalTab)
local slider
for _,region in ipairs(env.all) do
    if region.kind=="Slider" and region.helpTitle=="Inactive bar opacity" then slider=region end
end
assert(slider and slider:IsEnabled() and slider.value==.35)
local function check(v,active,peeling)
    local matte=cues.matte and not active and not peeling
    local alpha=(cues.fade and not active and not peeling) and H.db.inactive or 1
    assert(v.activeCaption==active and v.matte==matte)
    assert(v.root:GetAlpha()==(peeling and 1 or v.settings.opacity))
    for _,name in ipairs({"shell","cutLeft","endRight","headerPaper","leftFlap","rightFlap"}) do
        assert(v[name].desaturation==(matte and .67 or 0) and v[name]:GetAlpha()==alpha)
    end
    assert(v.foilTab:IsShown()==(cues.foil and active))
    assert(v.printMark:IsShown()==cues.print and v.underline:IsShown()==(cues.print and active))
    if not cues.foil and not cues.print then
        for _,region in ipairs(env.all) do
            if region:GetParent()==v.header and region.kind=="Texture" and region:IsShown() then
                assert(region==v.rail,"The plain title acquired a fallback activity mark")
            end
        end
    end
    if cues.print then
        assert(v.printMark.texCoord[1]==(active and .5 or .75))
        assert(v.underline:GetWidth()>0)
        if active and cues.foil then
            local tabRight=v.foilTab.point[4]+v.foilTab:GetWidth()
            assert(tabRight<=v.title.point[4]-2-v.printMark:GetWidth())
        end
    end
    for _,tile in ipairs(v.tiles) do
        assert(tile.cap.desaturation==v.shell.desaturation and tile.pressedCap.desaturation==v.shell.desaturation)
        assert(tile.face:GetAlpha()==alpha and not tile.arrow.desaturated and not tile.icon.desaturated)
        assert(not tile.cd.desaturated and not tile.feedbackMarks[1].desaturated)
    end
    assert(not v.leftStamp.desaturated and not v.rightStamp.desaturated)
end
local function hold(mods)
    env.mods=mods; env.event("MODIFIER_STATE_CHANGED")
end
check(base,true,false); check(shift,false,false)
for _,wrapped in ipairs({true,false}) do
    H.selectWrapper(wrapped)
    for _,snapped in ipairs({false,true}) do
        local pos=H.viewPosition(shift)
        pos.dockTo=snapped and base.settings.id or nil; pos.dockSide=1
        H.positionBars(); H.refreshHUD(true)
        for mask=0,15 do
            for i,id in ipairs(H.inactiveCueOrder) do
                local on=math.floor(mask/2^(i-1))%2==1
                if cues[id]~=on then click(E.inactiveCues[id]) end
                assert(cues[id]==on)
            end
            assert(slider:IsEnabled()==cues.fade and H.db.inactive==.35)
            for mods=0,7 do
                hold(mods)
                check(base,mods~=1,false); check(shift,mods==1,false)
            end
        end
    end
end
-- All four enabled. Exercise loose caps and a flavor change while a bar is idle.
click(E.bg); assert(not H.db.artwork)
hold(0); H.selectLayerTheme(2,"espresso")
check(base,true,false); check(shift,false,false)
local cap=shift.tiles[1].cap
assert(cap:IsShown() and cap.tint[1]==H.ui.paletteFor(cap).matteHardware[1])
slider:SetValue(.6); check(shift,false,false)
click(E.inactiveCues.fade); assert(not slider:IsEnabled() and slider.value==.6)
check(shift,false,false)
click(E.inactiveCues.fade); assert(H.db.inactive==.6)
env.combat=true
click(E.inactiveCues.print); check(shift,false,false)
click(E.inactiveCues.print)
hold(1); check(base,false,false); check(shift,true,false)
assert(target==env.overrides.F.target and not H.pending)
env.combat=false
H.setHUDPeeling(true); check(base,false,true); check(shift,true,true)
hold(0); H.setHUDPeeling(false); check(base,true,false); check(shift,false,false)
-- Both clients can restore even textures that expose only the boolean desaturation API.
cap.SetDesaturation=false
hold(1); assert(cap.desaturation==0)
hold(0); assert(cap.desaturation==1)
cap.SetDesaturation=nil
-- Taking the last layer off a bar keeps its configuration and hides its HUD.
-- The remaining bar follows every chord without showing any selected cue.
assert(cues.matte and cues.foil and cues.print and cues.fade)
assert(H.toggleWidgetLayer(group,second,2) and H.apply())
assert(not view(second))
for mods=0,7 do
    hold(mods); checkSingle(base,mods+1)
end
hold(0)
local plainX=base.title.point[4]
click(E.inactiveCues.foil); click(E.inactiveCues.print)
assert(base.title.point[4]==plainX)
click(E.inactiveCues.foil); click(E.inactiveCues.print)
assert(base.title.point[4]==plainX)
click(E.bg); H.selectWrapper(true)
checkSingle(base,1)
assert(H.toggleWidgetLayer(group,second,2) and H.apply())
shift=view(second)
check(base,true,false); check(shift,false,false)
click(E.inactiveCues.matte); click(E.inactiveCues.print)
local restored=H.openDB(CopyTable(H.db),CopyTable(H.char))
for _,id in ipairs(H.inactiveCueOrder) do assert(restored.inactiveCues[id]==cues[id]) end
assert(restored.inactive==.6 and not restored.inactiveCues.matte and restored.inactiveCues.foil)
local fresh=H.openDB({}, {})
assert(fresh.inactive==.8 and fresh.inactiveCues.fade and fresh.inactiveCues.foil)
assert(not fresh.inactiveCues.matte and not fresh.inactiveCues.print)
local optedOut=H.openDB({inactiveCues={matte=true,foil=false,fade=false}},{}).inactiveCues
assert(optedOut.matte and not optedOut.foil and not optedOut.fade)
local repaired=H.openDB({inactiveCues={matte="invalid",print=false}},{}).inactiveCues
assert(not repaired.matte and repaired.foil and not repaired.print and repaired.fade)
print("Verified all 16 independent layer cue combinations on snapped and separate bars, single-bar suppression, modifier routing, loose caps, saved settings and peels.")
