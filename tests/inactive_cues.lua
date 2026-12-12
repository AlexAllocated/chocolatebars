local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
HandCasterDB={layout="left",inactive=.35,wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local cues=H.db.inactiveCues
assert(not cues.matte and cues.foil and not cues.print and cues.fade and not cues.outline)
assert(H.db.inactive==.35 and H.live.inactive==.35)
local group=H.viewSettings("left")
local function view(bar)
    for v in pairs(H.editMode.handles) do if v.settings==bar and v.root:IsShown() then return v end end
end
local function checkSingle(v,layer)
    assert(v.displayLayer==layer and v.activeCaption and not v.barOutline:IsShown())
    assert(not v.foilTab:IsShown() and not v.printMark:IsShown() and not v.underline:IsShown())
    assert(not v.matte and v.shell:GetAlpha()==1 and v.tiles[1].face:GetAlpha()==1)
    assert(v.root:GetAlpha()==H.db.hudOpacity*v.settings.opacity)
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
click(E.globalTab)
local slider,matteSlider,hudSlider
for _,region in ipairs(env.all) do
    if region.kind=="Slider" and region.helpTitle=="Global HUD opacity" then hudSlider=region end
    if region.kind=="Slider" and region.helpTitle=="Matte intensity" then matteSlider=region end
    if region.kind=="Slider" and region.helpTitle=="Inactive bar opacity" then slider=region end
end
assert(hudSlider and hudSlider:IsEnabled() and hudSlider.value==1)
hudSlider:SetValue(.5)
assert(H.db.hudOpacity==.5 and base.settings.opacity==.8 and second.opacity==.9)
assert(base.root:GetAlpha()==.4 and shift.root:GetAlpha()==.45)
assert(math.abs(shift.tiles[1].face:GetEffectiveAlpha()-.45*.35)<.00001)
assert(matteSlider and not matteSlider:IsEnabled() and matteSlider.value==.67)
assert(slider and slider:IsEnabled() and slider.value==.35)
-- Every slider sits between its own toggle and the next cue.
local ordered={E.inactiveCues.fade,slider,E.inactiveCues.matte,matteSlider,E.inactiveCues.foil,E.inactiveCues.print,E.inactiveCues.outline}
for i=2,#ordered do
    local previous,current=ordered[i-1],ordered[i]
    assert(-previous.point[3]+previous:GetHeight()<=-current.point[3],"Activity cues overlap or appear out of order")
end
local function check(v,active,peeling)
    local matte=cues.matte and not active and not peeling
    local alpha=(cues.fade and not active and not peeling) and H.db.inactive or 1
    assert(v.activeCaption==active and v.matte==matte)
    assert(v.barOutline:IsShown()==(cues.outline and active and not peeling))
    if v.barOutline:IsShown() then
        local accent=H.ui.paletteFor(v.deck).hudAccent
        for _,stroke in ipairs(v.barOutline.strokes) do
            if stroke.ink:IsShown() then
                for i=1,3 do assert(stroke.ink.color[i]==accent[i]) end
                assert(stroke.shadow:GetWidth()>stroke.ink:GetWidth())
            end
        end
    end
    assert(v.root:GetAlpha()==(peeling and 1 or H.db.hudOpacity*v.settings.opacity))
    for _,name in ipairs({"shell","cutLeft","endRight","headerPaper","leftFlap","rightFlap"}) do
        assert(v[name].desaturation==(matte and H.db.matteIntensity or 0) and v[name]:GetAlpha()==alpha)
    end
    assert(v.foilTab:IsShown()==(cues.foil and active and not peeling))
    assert(v.printMark:IsShown()==(cues.print and not peeling) and v.underline:IsShown()==(cues.print and active and not peeling))
    if not cues.foil and not cues.print then
        for _,region in ipairs(env.all) do
            if region:GetParent()==v.header and region.kind=="Texture" and region:IsShown() then
                assert(region==v.rail,"The plain title acquired a fallback activity mark")
            end
        end
    end
    if cues.print and not peeling then
        assert(v.printMark.texCoord[1]==(active and .5 or .75))
        assert(v.underline:GetWidth()>0)
        if active and cues.foil then
            local tabRight=v.foilStop.point[4]+v.foilTab:GetWidth()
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
click(E.sectionButtons.cues)
for _,wrapped in ipairs({true,false}) do
    env.setArtwork(H,wrapped and "wrapped" or "unwrapped")
    for _,snapped in ipairs({false,true}) do
        local pos=H.viewPosition(shift)
        pos.dockTo=snapped and base.settings.id or nil; pos.dockSide=1
        H.positionBars(); H.refreshHUD(true)
        for mask=0,2^#H.inactiveCueOrder-1 do
            for i,id in ipairs(H.inactiveCueOrder) do
                local on=math.floor(mask/2^(i-1))%2==1
                if cues[id]~=on then click(E.inactiveCues[id]) end
                assert(cues[id]==on)
            end
            assert(matteSlider:IsEnabled()==cues.matte)
            assert(slider:IsEnabled()==cues.fade and H.db.inactive==.35)
            for mods=0,7 do
                hold(mods)
                check(base,mods~=1,false); check(shift,mods==1,false)
            end
        end
    end
end
-- All cues enabled. Exercise loose caps and a flavor change while a bar is idle.
click(E.sectionButtons.appearance); click(E.bg); click(E.menuRows[5]); assert(not H.hasChocolateArtwork())
hold(0); H.selectLayerTheme(2,"espresso")
check(base,true,false); check(shift,false,false)
local cap=shift.tiles[1].cap
assert(cap:IsShown() and cap.tint[1]==H.ui.paletteFor(cap).matteHardware[1])
click(E.sectionButtons.cues)
for _,strength in ipairs({0,.34,.67,1,.42}) do
    matteSlider:SetValue(strength)
    check(base,true,false); check(shift,false,false)
    assert(H.live.matteIntensity==strength and math.abs(cap.tint[1]-(1-.16/.67*strength))<.00001)
    assert(base.tiles[1].cap.desaturation==0 and shift.tiles[1].pressedCap.desaturation==strength)
end
click(E.inactiveCues.matte); assert(not matteSlider:IsEnabled() and matteSlider.value==.42 and cap.desaturation==0)
click(E.inactiveCues.matte); assert(cap.desaturation==.42 and matteSlider:IsEnabled())
slider:SetValue(.6); check(shift,false,false)
click(E.inactiveCues.fade); assert(not slider:IsEnabled() and slider.value==.6)
check(shift,false,false)
click(E.inactiveCues.fade); assert(H.db.inactive==.6)
env.combat=true
local shiftKey=shift.tiles[1]
env.downKeys.LeftButton=true
shiftKey.scripts.OnMouseDown(shiftKey,"LeftButton"); check(base,false,false); check(shift,true,false)
H.refreshHUD(true); check(base,false,false); check(shift,true,false)
assert(target==env.overrides.F.target and H.layerNow()==1 and not H.pending)
H.setHUDPeeling(true); hudSlider:SetValue(.4); check(base,true,true); check(shift,false,true)
shiftKey.scripts.OnMouseUp(shiftKey,"LeftButton"); env.downKeys.LeftButton=false
H.setHUDPeeling(false); check(base,true,false); check(shift,false,false)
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
hold(0); assert(cap.desaturation==0)
matteSlider:SetValue(.75); assert(cap.desaturation==1)
matteSlider:SetValue(.42); assert(cap.desaturation==0)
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
hudSlider:SetValue(0); checkSingle(base,1)
assert(base.root:IsShown() and base.root:GetAlpha()==0 and env.overrides.F.target)
hudSlider:SetValue(.65)
local plainX=base.title.point[4]
click(E.inactiveCues.foil); click(E.inactiveCues.print)
assert(base.title.point[4]==plainX)
click(E.inactiveCues.foil); click(E.inactiveCues.print)
assert(base.title.point[4]==plainX)
click(E.sectionButtons.appearance); click(E.bg); click(E.menuRows[1]); env.setArtwork(H,"wrapped")
checkSingle(base,1)
assert(H.toggleWidgetLayer(group,second,2) and H.apply())
shift=view(second)
check(base,true,false); check(shift,false,false)
click(E.sectionButtons.cues); click(E.inactiveCues.matte); click(E.inactiveCues.print)
local restored=H.openDB(CopyTable(H.db),CopyTable(H.char))
for _,id in ipairs(H.inactiveCueOrder) do assert(restored.inactiveCues[id]==cues[id]) end
assert(restored.hudOpacity==.65)
assert(restored.matteIntensity==.42 and restored.inactive==.6 and not restored.inactiveCues.matte and restored.inactiveCues.foil)
local fresh=H.openDB({}, {})
assert(fresh.hudOpacity==1 and H.openDB({hudOpacity="invalid"},{}).hudOpacity==1)
assert(H.openDB({hudOpacity=2},{}).hudOpacity==1 and H.openDB({hudOpacity=-1},{}).hudOpacity==0)
assert(H.openDB({matteIntensity=2},{}).matteIntensity==1 and H.openDB({matteIntensity=-1},{}).matteIntensity==0)
assert(H.openDB({matteIntensity="invalid"},{}).matteIntensity==.67)
assert(fresh.matteIntensity==.67 and fresh.inactive==.8 and fresh.inactiveCues.fade and fresh.inactiveCues.foil)
assert(not fresh.inactiveCues.matte and not fresh.inactiveCues.print and not fresh.inactiveCues.outline)
local optedOut=H.openDB({inactiveCues={matte=true,foil=false,fade=false}},{}).inactiveCues
assert(optedOut.matte and not optedOut.foil and not optedOut.fade)
local repaired=H.openDB({inactiveCues={matte="invalid",print=false}},{}).inactiveCues
assert(not repaired.matte and repaired.foil and not repaired.print and repaired.fade)
-- Exercise the rendered position across joins and reverse before arriving.
-- The mock client supplies resolved header coordinates in each bar's UI units.
assert(H.openDB({layout="left",wrapperAnimations=false},{}))
group=H.viewSettings("left")
second=H.addWidget("left"); H.toggleWidgetLayer(group,second,2)
local third=H.addWidget("left"); H.toggleWidgetLayer(group,third,3)
assert(H.apply())
base,shift=view(group.widgets[1]),view(second)
local ctrl=view(third)
local shiftPos,ctrlPos=H.viewPosition(shift),H.viewPosition(ctrl)
shiftPos.dockTo,shiftPos.dockSide=base.settings.id,1
ctrlPos.dockTo,ctrlPos.dockSide=second.id,1
H.positionBars()
base.foilStop.left,base.foilStop.top=60,140
shift.foilStop.left,shift.foilStop.top=300,125
ctrl.foilStop.left,ctrl.foilStop.top=540,140
local function xy(v)
    return v.foilStop.left+v.foilTab.point[4],v.foilStop.top+v.foilTab.point[5]
end
local function assertPoint(v,x,y)
    local ax,ay=xy(v)
    assert(math.abs(ax-x)<.00001 and math.abs(ay-y)<.00001)
    for _,bar in ipairs({base,shift,ctrl}) do assert(bar.foilTab:IsShown()==(bar==v)) end
end
local function advance(v,dt)
    assert(v.foilStop.scripts.OnUpdate)(v.foilStop,dt)
end
hold(0); H.refreshHUD(true); assertPoint(base,60,140)
env.combat=true
-- Clicking a snapped segment starts the same slide as a modifier.
local key=shift.tiles[1]
env.downKeys.LeftButton=true; key.scripts.OnMouseDown(key,"LeftButton"); assertPoint(shift,60,140)
advance(shift,.25); assertPoint(shift,300,125)
key.scripts.OnMouseUp(key,"LeftButton"); env.downKeys.LeftButton=false
assertPoint(base,300,125)
advance(base,.25); assertPoint(base,60,140)
hold(1); assertPoint(shift,60,140)
advance(shift,.08); local x,y=xy(shift); assert(x>60 and x<300 and y<140 and y>125)
H.refreshHUD(true); assertPoint(shift,x,y)
hold(0); assertPoint(base,x,y); assert(not shift.foilStop.scripts.OnUpdate)
advance(base,.04); x,y=xy(base); assert(x<300 and x>60)
hold(2); assertPoint(ctrl,x,y); advance(ctrl,.25); assertPoint(ctrl,540,140)
assert(not ctrl.foilStop.scripts.OnUpdate)
hold(1); advance(shift,.05); H.setHUDPeeling(true)
assert(not shift.foilStop.scripts.OnUpdate and not shift.foilTab:IsShown())
hold(0); H.setHUDPeeling(false); assertPoint(base,60,140); assert(not base.foilStop.scripts.OnUpdate)
env.combat=false
hold(2); advance(ctrl,.04)
ctrlPos.dockTo=nil; H.positionBars(); advance(ctrl,.01)
assertPoint(ctrl,540,140); assert(not ctrl.foilStop.scripts.OnUpdate)
hold(0); assertPoint(base,60,140); assert(not base.foilStop.scripts.OnUpdate)
hold(1); advance(shift,.04)
H.db.inactiveCues.foil=false; H.refreshInactiveCues()
assert(not shift.foilStop.scripts.OnUpdate and not shift.foilTab:IsShown())
H.db.inactiveCues.foil=true; H.refreshInactiveCues(); assertPoint(shift,300,125)
hold(0); advance(base,.04); H.hideHUD(); assert(not base.foilStop.scripts.OnUpdate)
print("Verified continuous foil travel, rapid reversals and multi-segment jumps, combat-safe movement, detached bars and peel interruption.")
-- The outline stays on its own side of each staggered join. Reusing a view
-- for a rectangular refill must also clear its old keyboard steps.
local function outlineSides(bar,y)
    local sides={}
    for _,stroke in ipairs(bar.barOutline.strokes) do
        local ink=stroke.ink
        if ink:IsShown() and ink:GetHeight()>ink:GetWidth() then
            local left,top=ink.point[4],-ink.point[5]
            if top<y*bar.units and top+ink:GetHeight()>y*bar.units then
                sides[#sides+1]=(left+ink:GetWidth()/2)/bar.units
            end
        end
    end
    table.sort(sides); assert(#sides==2)
    return sides[1],sides[2]
end
local function near(actual,expected) assert(math.abs(actual-expected)<.00001) end
for _,device in ipairs(H.layoutOrder) do
    env.mods=0
    assert(H.openDB({layout=device,barArtwork="wrapped",wrapSide="both",wrapperAnimations=false,inactiveCues={outline=true}},{}))
    group=H.viewSettings(device)
    second=H.addWidget(device); H.toggleWidgetLayer(group,second,2); assert(H.apply())
    base,shift=view(group.widgets[1]),view(second)
    local pos=H.viewPosition(shift); pos.dockTo=base.settings.id; pos.dockSide=1
    H.positionBars(); H.refreshHUD(true)
    if device=="tartarus" then
        assert(base.barOutline:IsShown() and not view(group.thumb).barOutline:IsShown())
        local left,right=outlineSides(base,2)
        near(left,-H.samplerCuff); near(right,base.layout.width)
        H.db.tartarusWheel=false; assert(H.apply())
        local _,compactRight=outlineSides(base,2)
        near(compactRight,base.layout.width); assert(compactRight<right)
        hold(1); assert(shift.barOutline:IsShown() and not view(group.thumb).barOutline:IsShown())
    else
        for _,mode in ipairs({"wrapped","unwrapped","keycaps","outlined","actions"}) do
            env.setArtwork(H,mode)
            for _,row in ipairs(base.layout.rows) do
                local midpoint=row.first.y+.5
                hold(0); local _,right=outlineSides(base,midpoint)
                hold(1); local left=outlineSides(shift,midpoint)
                near(right,left+base.layout.dockPitch)
                near(left,row.first.x-(1-row.first.w)/2)
            end
        end
    end
end
print("Verified active outline geometry for every keyboard, compact refills and snapped groups.")
print("Verified all 32 independent layer cue combinations on snapped and separate bars, single-bar suppression, modifier routing, loose caps, saved settings and peels.")
