local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
-- A legacy account with an explicit idle opacity keeps its fade when upgraded.
HandCasterDB={layout="left",inactive=.35,wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local cues=H.db.inactiveCues
assert(not cues.matte and cues.foil and not cues.print and cues.fade and not cues.outline and not cues.glow)
assert(H.db.inactive==.35 and H.live.inactive==.35)
local group=H.viewSettings("left")
local function view(bar)
    for v in pairs(H.editMode.handles) do if v.settings==bar and v.root:IsShown() then return v end end
end
local function checkSingle(v,layer)
    assert(v.displayLayer==layer and v.activeCaption and not v.barOutline:IsShown())
    assert(not v.barGlow or not v.barGlow:IsShown())
    assert(not v.foilTab:IsShown() and not v.printMark:IsShown() and not v.underline:IsShown())
    assert(not v.matte and v.shell:GetAlpha()==1 and v.tiles[1].face:GetAlpha()==1)
    assert(env.screenAlpha(v.root)==H.db.hudOpacity*v.settings.opacity)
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
local slider,matteSlider,hudSlider,outlineSlider
for _,region in ipairs(env.all) do
    if region.kind=="Slider" and region.helpTitle=="Global HUD opacity" then hudSlider=region end
    if region.kind=="Slider" and region.helpTitle=="Matte intensity" then matteSlider=region end
    if region.kind=="Slider" and region.helpTitle=="Outline strength" then outlineSlider=region end
    if region.kind=="Slider" and region.helpTitle=="Inactive key opacity" then slider=region end
end
assert(hudSlider and hudSlider:IsEnabled() and hudSlider.value==1)
hudSlider:SetValue(.5)
assert(H.db.hudOpacity==.5 and base.settings.opacity==.8 and second.opacity==.9)
assert(env.screenAlpha(base.root)==.4 and env.screenAlpha(shift.root)==.45)
assert(base.root:GetAlpha()==.8 and shift.root:GetAlpha()==.9)
assert(math.abs(shift.tiles[1].face:GetEffectiveAlpha()-.9*.35)<.00001)
assert(math.abs(env.screenAlpha(shift.tiles[1].face)-.45*.35)<.00001)
assert(matteSlider and not matteSlider:IsEnabled() and matteSlider.value==.67)
assert(slider and slider:IsEnabled() and slider.value==.35)
-- Each slider stays in its switch's panel. Keep a gutter around each group.
local previous
for _,id in ipairs(H.inactiveCueOrder) do
    local button=E.inactiveCues[id]
    local panel=button:GetParent()
    assert(panel:GetParent()==E.globalPages.cues and panel.cueEdge)
    assert(panel.point[2]>=16 and panel.point[2]+panel:GetWidth()<=E.globalPages.cues:GetWidth()-16)
    assert(-panel.point[3]+panel:GetHeight()<=E.globalPages.cues:GetHeight())
    if id=="print" then
        assert(panel.point[3]==previous.point[3] and previous.point[2]+previous:GetWidth()<panel.point[2])
    elseif previous then
        assert(-previous.point[3]+previous:GetHeight()<-panel.point[3])
    end
    local track=({fade=slider,matte=matteSlider,outline=outlineSlider})[id]
    if track then
        assert(track:GetParent()==panel and -button.point[3]+button:GetHeight()<=-track.point[3]-19)
        assert(-track.point[3]+track:GetHeight()<=panel:GetHeight())
    end
    previous=panel
end
local function check(v,active,peeling)
    local matte=cues.matte and not active and not peeling
    local alpha=(cues.fade and not active and not peeling) and H.db.inactive or 1
    assert(v.activeCaption==active and v.matte==matte)
    assert(v.barOutline:IsShown()==(cues.outline and active and not peeling))
    local foil=H.ui.paletteFor(v.deck).foilColor
    local glow=cues.glow and active and not peeling
    assert((v.barGlow and v.barGlow:IsShown() or false)==glow)
    if glow then
        assert(not v.barGlow.animationGroup and v.barGlow.scripts.OnUpdate)
        assert(v.barGlow:GetAlpha()>=.37999 and v.barGlow:GetAlpha()<=1)
        for _,light in ipairs(v.barGlow.lights) do
            if light:IsShown() then
                assert(light:GetWidth()>0 and light:GetHeight()>0 and light.tex:match("BarGlow$"))
                for i=1,3 do assert(light.tint[i]==foil[i]) end
            end
        end
    end
    if v.barOutline:IsShown() then
        assert(not v.barOutline.shadows and not v.barOutline.animationGroup)
        for i,ink in ipairs(v.barOutline.ink) do
            if ink:IsShown() then
                for c=1,3 do assert(ink.tint[c]==foil[c]) end
                assert(ink:GetWidth()>0 and ink:GetHeight()>0 and ink.tex:match("BarGlow$"))
                if glow then
                    -- Both effects have identical bounds. Only the glow pulses.
                    local t=v.barGlow.lights[i]
                    assert(t.tex==ink.tex and t:GetWidth()==ink:GetWidth() and t:GetHeight()==ink:GetHeight())
                    assert(t.point[4]==ink.point[4] and t.point[5]==ink.point[5])
                    local row=H.hasChocolateArtwork(v.artworkMode) and .5 or .25
                    for j=1,4 do assert(t.texCoord[j]==ink.texCoord[j]+(j>2 and row or 0)) end
                    assert(t:GetNumMaskTextures()==ink:GetNumMaskTextures())
                end
            end
        end
    end
    assert(env.screenAlpha(v.root)==H.db.hudOpacity*(peeling and 1 or v.settings.opacity))
    for _,name in ipairs({"shell","cutLeft","endRight","leftPaper","rightPaper","headerPaper","leftFlap","rightFlap"}) do
        assert(v[name].desaturation==(matte and H.db.matteIntensity or 0) and v[name]:GetAlpha()==1)
    end
    assert(v.header:GetAlpha()==1 and v.leftStamp:GetAlpha()==1 and v.rollBody:GetAlpha()==1)
    for _,t in pairs(v.sculpture or {}) do assert(t:GetAlpha()==1) end
    assert(v.foilTab:IsShown()==(cues.foil and active and not peeling))
    if v.foilTab:IsShown() then
        for i=1,3 do assert(v.foilTab.tint[i]==foil[i]) end
    end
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
-- Halfway is the same physical point on all three full-width tracks.
for _,s in ipairs({slider,matteSlider,outlineSlider}) do
    assert(s.point[2]==slider.point[2] and s:GetWidth()==slider:GetWidth())
    assert(s.low==0 and s.high==1 and s.valueStep==.01)
end
click(E.inactiveCues.matte)
slider:SetValue(.5); matteSlider:SetValue(.5)
assert(slider.value==.5 and matteSlider.value==.5 and H.live.inactive==.5)
for _,input in ipairs({.11,.1,.09,0,.01,.1,.11}) do
    slider:SetValue(input)
    assert(slider.value==math.max(input,.1) and H.db.inactive==slider.value)
    assert(H.live.inactive==slider.value and shift.tiles[1].face:GetAlpha()==slider.value)
end
slider:SetValue(.35); matteSlider:SetValue(.67)
click(E.inactiveCues.matte)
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
                assert((E.inactiveCues[id]:GetParent().cueEdge:GetAlpha()>.5)==on)
            end
            assert(matteSlider:IsEnabled()==cues.matte)
            assert(slider:IsEnabled()==cues.fade and H.db.inactive==.35)
            assert(outlineSlider:IsEnabled()==cues.outline)
            for mods=0,7 do
                hold(mods)
                check(base,mods~=1,false); check(shift,mods==1,false)
            end
        end
    end
end
-- All cues enabled. Exercise loose caps and a flavor change while a bar is idle.
click(E.sectionButtons.appearance); click(E.bg); click(E.menuRows[5]); assert(not H.hasChocolateArtwork())
-- Repaint the same pooled outline and glow while switching between
-- differently flavored, snapped layers. Loose keys have no visible roll.
hold(1)
for _,p in ipairs(H.ui.themeOrder) do
    H.selectLayerTheme(2,p.id)
    assert(H.ui.paletteFor(shift.deck)==p)
    check(shift,true,false)
    hold(0); check(base,true,false)
    hold(1); check(shift,true,false)
end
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
shiftKey.scripts.OnMouseDown(shiftKey,"LeftButton"); check(base,true,false); check(shift,false,false)
H.refreshHUD(true); check(base,true,false); check(shift,false,false)
assert(shiftKey.depressed)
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
assert(base.root:IsShown() and env.screenAlpha(base.root)==0 and env.overrides.F.target)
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
assert(fresh.matteIntensity==.67 and fresh.inactive==.8 and fresh.inactiveCues.glow and fresh.inactiveCues.foil)
assert(not fresh.inactiveCues.matte and not fresh.inactiveCues.print and not fresh.inactiveCues.outline and not fresh.inactiveCues.fade)
local optedOut=H.openDB({inactiveCues={matte=true,foil=false,fade=false}},{}).inactiveCues
assert(optedOut.matte and not optedOut.foil and not optedOut.fade and not optedOut.glow)
local previous=H.openDB({inactiveCues={fade=true,foil=true,matte=false,print=false,outline=false}},{}).inactiveCues
assert(previous.fade and previous.foil and not previous.glow)
local explicit=H.openDB({inactiveCues={fade=false,foil=false,glow=false,outline=true}},{}).inactiveCues
assert(explicit.outline and not explicit.fade and not explicit.foil and not explicit.glow)
local partial=H.openDB({inactiveCues={glow=true}},{}).inactiveCues
assert(partial.foil and partial.glow and not partial.fade)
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
assert(H.live.inactive==1 and not H.live.matte)
assert(base.foilTab:IsShown() and base.barGlow:IsShown() and not shift.foilTab:IsShown())
assert((not shift.barGlow or not shift.barGlow:IsShown()) and shift.tiles[1].face:GetAlpha()==1)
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
-- A click on a snapped neighbor leaves the foil on the held modifier.
local key=shift.tiles[1]
env.downKeys.LeftButton=true; key.scripts.OnMouseDown(key,"LeftButton"); assertPoint(base,60,140)
assert(key.depressed and not shift.foilStop.scripts.OnUpdate and not base.foilStop.scripts.OnUpdate)
key.scripts.OnMouseUp(key,"LeftButton"); env.downKeys.LeftButton=false
assertPoint(base,60,140)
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
-- With only the foil enabled, turning it off should stop the slide entirely.
H.db.inactiveCues.glow=false; H.refreshInactiveCues()
hold(1); advance(shift,.04)
H.db.inactiveCues.foil=false; H.refreshInactiveCues()
assert(not shift.foilStop.scripts.OnUpdate and not shift.foilTab:IsShown())
H.db.inactiveCues.foil=true; H.refreshInactiveCues(); assertPoint(shift,300,125)
hold(0); advance(base,.04); H.hideHUD(); assert(not base.foilStop.scripts.OnUpdate)
print("Verified continuous foil travel, rapid reversals and multi-segment jumps, combat-safe movement, detached bars and peel interruption.")
-- Compare the actual outline and halo textures in screen coordinates. Include
-- each row's height and both sides so each staggered row follows the slide.
local function screenEdges(v,glow)
    local edges={}
    local function add(x,y,h)
        edges[#edges+1]={v.deck.left+x,v.deck.top-y,v.deck.top-y-h}
    end
    local parts=glow and v.barGlow.lights or v.barOutline.ink
    local bends,ends=0,0
    for _,t in ipairs(parts) do
        if t:IsShown() then
            local u1,u2,v1,v2=unpack(t.texCoord)
            local col=math.floor(u1*4)
            if math.abs(v1-v2)<.01 then
                -- Extend the straight strip to the center of each turn.
                local x=t.point[4]+(u1>u2 and .4 or .32)*v.units
                add(x,-t.point[5]-.4*v.units,t:GetHeight()+.8*v.units)
            elseif col>=2 then
                bends=bends+1
                local step=col==2 and .25 or .5
                assert(math.abs(t:GetWidth()/v.units-step-.64)<.00001)
                assert(math.abs(t:GetHeight()/v.units-.8)<.00001)
                assert((u1>u2)==(v1>v2),"Turn must rotate on the opposite side")
            elseif math.abs(u1-u2)>.01 then
                local bottom=v1>v2
                local flat=H.hasChocolateArtwork(v.artworkMode) and not v.layout.mouse and H.ui.paletteFor(v.deck).paperboard
                local square=bottom and not flat and (glow or H.live.barGlow and H.live.glowIntensity>0)
                assert(col==(square and 1 or 0),"Wrong corner at the end of a row")
                ends=ends+1
            end
        end
    end
    assert(ends==(v.wrapped and not v.layout.mouse and 2 or 4) and bends==(v.layout.rows and 2*(#v.layout.rows-1) or 0))
    table.sort(edges,function(a,b) return a[2]>b[2] or (a[2]==b[2] and a[1]<b[1]) end)
    assert(#edges==2*(v.layout.rows and #v.layout.rows or 1))
    return edges
end
local function checkReflection(v,edges)
    local glow=v.barGlow
    local palette=H.ui.paletteFor(v.deck)
    local sculpted=H.hasChocolateArtwork(v.artworkMode) and not v.layout.mouse and not palette.paperboard
    local foil=palette.foilColor
    for _,t in ipairs(glow.reflections) do
        if t:IsShown() then
            assert(sculpted and t:GetWidth()>0 and t:GetHeight()>0)
            for i=1,3 do assert(t.tint[i]==foil[i]) end
        end
    end
    local fills=0
    for _,t in ipairs(glow.fill) do
        if t:IsShown() then
            assert(t:GetNumMaskTextures()>0 and t:GetWidth()>0 and t:GetHeight()>0)
            for mask in pairs(t.masks) do
                assert(mask.tex:match("Groove"))
                local nearMaskX=mask.dx*v.units
                assert(math.abs(mask.point[4]-nearMaskX)<.00001)
            end
            fills=fills+1
        end
    end
    assert(fills==(H.hasChocolateArtwork(v.artworkMode) and (v.layout.rows and 7 or 1) or 0))
    if not sculpted then return end
    local left,middle,right=unpack(glow.reflections)
    local function near(a,b) assert(math.abs(a-b)<.00001,"Reflection left its casting") end
    local x=v.deck.left
    near(x+left.point[4]+left:GetWidth()/2,edges[#edges-1][1])
    near(x+right.point[4]+right:GetWidth()/2,edges[#edges][1])
    near(left.point[4]+left:GetWidth(),middle.point[4])
    near(middle.point[4]+middle:GetWidth(),right.point[4])
    for _,t in ipairs({left,middle,right}) do
        assert(t:IsShown() and t.tex:match("BarGlowRelief$"))
        near(v.deck.top+t.point[5],edges[#edges][3])
    end
    if not v.travelBands then
        local side=glow.reflections[4]
        local visible=v.layout.rows and not (v.wrappedRight or v.joinRight)
        assert((side and side:IsShown() or false)==not not visible)
    end
end
local function captureEdges(v)
    return {
        [false]=v.barOutline:IsShown() and screenEdges(v,false),
        [true]=v.barGlow and v.barGlow:IsShown() and screenEdges(v,true),
    }
end
local function expectEdges(v,start,finish,remaining)
    for _,glow in ipairs({false,true}) do
        if (glow and H.live.barGlow) or (not glow and H.live.barOutline) then
            local actual=screenEdges(v,glow)
            if glow then checkReflection(v,actual) end
            for i,edge in ipairs(actual) do
                for j,value in ipairs(edge) do
                    local expected=finish[glow][i][j]+(start[glow][i][j]-finish[glow][i][j])*remaining
                    assert(math.abs(value-expected)<.00001,"Rendered perimeter left its slide path")
                end
            end
        end
    end
end
H.db.inactiveCues.outline,H.db.inactiveCues.glow=true,true
H.db.wrapSide="both"; shiftPos.dockTo=group.widgets[1].id; ctrlPos.dockTo=second.id
env.mods=0; assert(H.apply())
for i,v in ipairs({base,shift,ctrl}) do
    v.deck.left=30+(i-1)*v.units*v.layout.dockPitch; v.deck.top=200
end
-- A switch in the middle of a dimming pulse and a reversal during the
-- slide must preserve both brightness and direction, including in combat.
do
    local saved=env.now
    local function tick(v,now)
        env.now=now
        v.barGlow.scripts.OnUpdate(v.barGlow,0)
        assert(v.barOutline:GetAlpha()==1)
        return v.barGlow:GetAlpha()
    end
    env.combat=true
    assert(math.abs(tick(base,0)-1)<.00001)
    local half=tick(base,1.8)
    assert(math.abs(half-.69)<.00001)
    hold(1)
    assert(shift.barGlow:GetAlpha()==half)
    advance(shift,.08)
    local dimmer=tick(shift,1.88)
    assert(dimmer<half)
    hold(0)
    assert(base.barGlow:GetAlpha()==dimmer)
    advance(base,.2)
    assert(math.abs(tick(base,3.6)-.38)<.00001)
    hold(2)
    assert(ctrl.barGlow:GetAlpha()==base.barGlow:GetAlpha())
    advance(ctrl,.2)
    assert(math.abs(tick(ctrl,5.4)-half)<.00001)
    H.setHUDPeeling(true)
    env.now=5.5
    H.setHUDPeeling(false)
    assert(ctrl.barGlow:GetAlpha()>half and ctrl.barGlow:GetAlpha()<1)
    hold(0); advance(base,.2)
    assert(math.abs(tick(base,7.2)-1)<.00001)
    env.now=saved; env.combat=false
end
local a=captureEdges(base)
hold(1); advance(shift,.2); local b=captureEdges(shift)
hold(2); advance(ctrl,.2); local c=captureEdges(ctrl)
for _,glow in ipairs({false,true}) do
    for i,edge in ipairs(a[glow]) do
        local nextEdge=b[glow][i]
        assert(math.abs(edge[1]+base.layout.dockPitch*base.units-nextEdge[1])<.00001)
        assert(edge[2]==nextEdge[2] and edge[3]==nextEdge[3])
    end
end
hold(0); advance(base,.2)
env.combat=true
hold(1); expectEdges(shift,a,b,1); advance(shift,.1)
expectEdges(shift,a,b,.25); assertPoint(shift,240,128.75)
local mid=captureEdges(shift)
H.refreshHUD(true); expectEdges(shift,mid,mid,0)
hold(0); expectEdges(base,mid,a,1); advance(base,.06)
expectEdges(base,mid,a,.49); mid=captureEdges(base)
hold(2); expectEdges(ctrl,mid,c,1); advance(ctrl,.2); expectEdges(ctrl,mid,c,0)
assert(not ctrl.travelBands and not ctrl.foilStop.scripts.OnUpdate)
env.combat=false
-- The same driver works with only one perimeter cue and no foil tab.
H.db.inactiveCues.foil=false
for _,glow in ipairs({false,true}) do
    H.db.inactiveCues.outline,H.db.inactiveCues.glow=not glow,glow
    H.refreshInactiveCues()
    hold(0); if base.foilStop.scripts.OnUpdate then advance(base,.2) end
    local key=shift.tiles[1]
    env.downKeys.LeftButton=true
    key.scripts.OnMouseDown(key,"LeftButton")
    assert(key.depressed and base.activeCaption and not shift.activeCaption)
    assert(not base.foilStop.scripts.OnUpdate and not shift.foilStop.scripts.OnUpdate)
    expectEdges(base,a,a,0)
    hold(1); expectEdges(shift,a,b,1); advance(shift,.1)
    expectEdges(shift,a,b,.25); assert(not shift.foilTab:IsShown())
    mid=captureEdges(shift)
    env.downKeys.LeftButton=false
    key.scripts.OnMouseUp(key,"LeftButton")
    assert(not key.depressed and shift.activeCaption)
    expectEdges(shift,mid,mid,0)
    hold(0); expectEdges(base,mid,a,1); advance(base,.2)
    expectEdges(base,mid,a,0)
end
hold(2); advance(ctrl,.05); ctrlPos.dockTo=nil; H.positionBars(); advance(ctrl,.01)
assert(not ctrl.travelBands and not ctrl.foilStop.scripts.OnUpdate)
hold(0); assert(not base.foilStop.scripts.OnUpdate)
hold(1); advance(shift,.04); H.setHUDPeeling(true)
assert(not shift.travelBands and not shift.foilStop.scripts.OnUpdate and not shift.barGlow:IsShown())
H.setHUDPeeling(false); assert(shift.barGlow:IsShown() and not shift.travelBands)
print("Verified synchronized perimeter travel, wrapper transitions, modifier focus during clicks, foil-free slides, reversals, jumps and cancellation.")
-- The end sleeves sit outside the moving perimeter. The title uses the
-- first row's width, with the tools clear of its illuminated right edge.
local function near(actual,expected) assert(math.abs(actual-expected)<.00001) end
local function checkPerimeter(v)
    if v.foilStop.scripts.OnUpdate then advance(v,.2) end
    -- Only paper may cover a passing light. The chocolate between each
    -- jagged cut and the first playable key stays on the lower deck.
    for i,face in ipairs({v.leftPaper,v.rightPaper}) do
        local sampler=v.layout.family=="tartarus"
        local source=i==2 and v.endRight or sampler and v.cutLeft or v.shell
        local wrapped=(i==1 and v.wrappedLeft) or (i==2 and v.wrappedRight)
        assert(face:IsShown()==(v.wrapped and not v.layout.mouse and wrapped or false))
        if face:IsShown() then
            assert(source:GetParent()==v.deck and face:GetParent()==v.paperPlane)
            assert(face:GetTexture()==source:GetTexture() and face:GetNumMaskTextures()==1)
            local stock=sampler and (v.layout.hardware=="SamplerV2Pro" and "SamplerV2Pro" or "Sampler") or "Jacket"
            local edge=i==1 and "Left" or "Right"
            assert(face.mask.allPoints==face and face.mask.tex:match(stock.."Paper"..edge.."%.blp$"))
            assert(not face.mask.texCoord, "paper mask must cover the entire face without atlas cropping")
            for j,value in ipairs({source:GetTexCoord()}) do
                assert(({face:GetTexCoord()})[j]==value)
            end
            near(face.width,source.width); near(face.height,source.height)
            near(face.point[4],source.point[4]); near(face.point[5],source.point[5])
        end
    end
    for _,glow in ipairs({false,true}) do
        local edges=screenEdges(v,glow)
        local frame=glow and v.barGlow or v.barOutline
        assert(v.headerPaper:GetParent()==v.paperPlane and v.leftFlap:GetParent()==v.paperPlane)
        assert(v.paperPlane:IsVisible() and frame:GetFrameLevel()<v.paperPlane:GetFrameLevel())
        assert(v.paperPlane:GetFrameLevel()<v.header:GetFrameLevel())
        local upper,lower=0,0
        for _,t in ipairs(frame.shoulder or {}) do
            if t:IsShown() then
                assert(t:GetNumMaskTextures()>0)
                if t.point[5]>0 then
                    near(t.point[5]/v.units,H.wrapperHeaderHeight)
                    if v.layout.rows then
                        for mask in pairs(t.masks) do near(mask.point[5]/v.units,1.25) end
                    end
                    upper=upper+1
                else
                    near(t.point[5]+frame.shoulder[1]:GetHeight(),frame.shoulder[1].point[5])
                    for mask in pairs(t.masks) do near(mask.point[5]/v.units,.25) end
                    lower=lower+1
                end
            end
        end
        assert(upper==(v.wrapped and not v.layout.mouse and (glow and 3 or 2) or 0))
        assert(lower==(v.layout.rows and upper or 0))
        if glow then checkReflection(v,edges) end
        local palette=H.hasChocolateArtwork(v.artworkMode) and not v.layout.mouse and H.ui.paletteFor(v.deck)
        local cracker=palette and palette.artwork=="Smores"
        local tray=palette and palette.paperboard
        local bend=cracker and H.moldHeight(v.layout)-.025-.27*.385 or tray and H.paperboardBottom(v.layout)
        if tray then assert(math.abs(bend-H.moldHeight(v.layout))<.025,"Indicator missed bottom of tray") end
        if glow and cracker then
            local wall=frame.reflections[2]
            near(-wall.point[5]/v.units,bend)
            near(wall:GetHeight()/v.units,.27*.385+.175)
        end
        for i=1,#edges,2 do
            local left,right,top,bottom=0,v.layout.width,0,v.layout.height
            if v.layout.rows then
                local row=v.layout.rows[(i+1)/2]
                local first,last=row.first,row.last
                local gutter=(1-first.w)/2
                left,right=first.x-gutter,last.x+last.w+gutter
                top,bottom=first.y-gutter,last.y+last.h+gutter
                if H.hasChocolateArtwork(v.artworkMode) then
                    left,right=left+.046,right+.046
                    if i>1 then top=top+.074 end
                    bottom=bottom+.074
                end
                if i==#edges-1 and H.hasChocolateArtwork(v.artworkMode) then
                    bottom=bend or H.keyboardWallTop
                    -- The camera in bars.py projects a full-height cap down
                    -- by .331 * .385 pitches. Even the inner stroke must clear it.
                    local foot=(last.y+last.h+.331*.385)*v.units
                    local pool=glow and v.barGlow.lights or v.barOutline.ink
                    local inner=1.70
                    local footLine
                    for _,t in ipairs(pool) do
                        if t:IsShown() and t:GetWidth()>v.units and t.texCoord[3]>t.texCoord[4] then footLine=t end
                    end
                    near(-footLine.point[5]+.4*v.units,bottom*v.units)
                    assert(bottom*v.units-inner>=foot,"Indicator clipped the bottom row")
                end
            elseif bend then
                bottom=bend
            end
            if i==1 and v.artworkMode=="unwrapped" then
                top=H.moldTop(v.layout,H.ui.paletteFor(v.deck))
                local edge=glow and v.barGlow.lights[1] or v.barOutline.ink[1]
                near(-edge.point[5]+.32*v.units,top*v.units)
            end
            near(edges[i][1],v.deck.left+left*v.units)
            near(edges[i+1][1],v.deck.left+right*v.units)
            for side=i,i+1 do
                near(edges[side][2],v.deck.top-top*v.units)
                near(edges[side][3],v.deck.top-bottom*v.units)
            end
        end
    end
    if v.settingsButton:IsShown() and v.wrappedRight then
        local lock,gear,candy=v.arrange,v.settingsButton,v.flavorButton
        local outer=v.rightFlap.point[4]+v.rightFlap:GetWidth()
        local boundary=screenEdges(v,false)[2][1]-v.deck.left
        local finish=lock.point[4]+lock:GetWidth()/2
        near(finish,outer-2)
        for _,button in ipairs({lock,gear,candy}) do
            if button~=lock then finish=finish+button.point[4] end
            local start=finish-button:GetWidth()
            assert(start>=boundary+5.99 or finish<=boundary-5.99)
            if v.layout.rows then assert(start>=boundary+5.99) end
            assert(button:GetWidth()>=15 and button.seal:GetWidth()<=button:GetWidth())
            assert(button:GetFrameLevel()>v.barOutline:GetFrameLevel() and button:GetFrameLevel()>v.barGlow:GetFrameLevel())
            finish=start
        end
    end
end
-- Switching the glow off must leave the stroke at the same physical edge.
local function checkOutlineHeight(v,glowEdges)
    H.db.inactiveCues.glow=false; H.refreshInactiveCues()
    assert(v.barOutline:IsShown() and not v.barGlow:IsShown())
    local outline=screenEdges(v,false)
    near(outline[#outline][3],glowEdges[#glowEdges][3])
    H.db.inactiveCues.glow=true; H.refreshInactiveCues()
end
for _,device in ipairs(H.layoutOrder) do
    env.mods=0
    assert(H.openDB({layout=device,barArtwork="wrapped",wrapperAnimations=false,inactiveCues={outline=true,glow=true}},{}))
    group=H.viewSettings(device)
    second=H.addWidget(device); H.toggleWidgetLayer(group,second,2); assert(H.apply())
    if H.layouts[device].thumbBar then assert(H.setThumbMode("detached")) end
    base,shift=view(group.widgets[1]),view(second)
    local function checkPair(snapped)
        hold(0)
        local pos=H.viewPosition(shift); pos.dockTo=snapped and base.settings.id or nil; pos.dockSide=1
        H.positionBars(); H.refreshHUD(true)
        base.deck.left,base.deck.top=45,180
        shift.deck.left,shift.deck.top=45+(snapped and shift.layout.dockPitch or shift.layout.width+2)*shift.units,180
        local endBar=shift.thumbNeighbor or shift
        assert(base.arrange:IsShown()==not snapped and endBar.arrange:IsShown())
        if endBar~=shift then assert(not shift.arrange:IsShown()) end
        checkPerimeter(base)
        hold(1); checkPerimeter(shift)
    end
    for _,side in ipairs({"left","right","both"}) do
        env.setWrapEnds(H,side); checkPair(false); checkPair(true)
    end
    for _,flavor in ipairs({"smores","peanutbuttercups"}) do
        H.setFlavor(second,nil,flavor)
        checkPair(false); checkPair(true)
    end
    H.setFlavor(second,nil,nil)
    H.db.titleBars="hidden"; assert(H.apply()); checkPair(true)
    assert(base.paperHeader and not base.header:IsVisible())
    H.db.titleBars="always"; assert(H.apply())
    for _,mode in ipairs({"unwrapped","keycaps","outlined","actions"}) do
        env.setArtwork(H,mode); checkPair(false); checkPair(true)
        if mode=="unwrapped" then
            -- The slide must follow the changing shoulder height between molds.
            H.setFlavor(group.widgets[1],nil,"mint")
            H.setFlavor(second,nil,"peanutbuttercups")
            checkPair(true)
            local cups=captureEdges(shift)
            for _,t in ipairs({shift.rollBody,shift.foilTab,shift.barOutline.ink[1],shift.barGlow.lights[1],shift.barGlow.fill[1]}) do
                for i,c in ipairs({245,142,54}) do near(t.tint[i],c/255) end
            end
            checkOutlineHeight(shift,cups[true])
            hold(0); checkPerimeter(base)
            local mint=captureEdges(base)
            assert(cups[false][1][2]>mint[false][1][2])
            assert(cups[false][#cups[false]][3]<mint[false][#mint[false]][3])
            hold(1); advance(shift,.1); expectEdges(shift,mint,cups,.25)
            local mixed=false
            for _,t in ipairs(shift.barGlow.fill) do
                local mintMask,cupsMask
                for mask in pairs(t.masks) do
                    local origin
                    if mask.tex:find("MintChocolate") then mintMask,origin=true,base.deck.left end
                    if mask.tex:find("PeanutCups") then cupsMask,origin=true,shift.deck.left end
                    local x=(shift.deck.left+mask.point[4]-origin)/shift.units
                    near(x,device=="ansi" and x>1 and 5 or 0)
                end
                if mintMask and cupsMask then mixed=true end
            end
            assert(mixed,"The glow lost a key profile between molds")
            advance(shift,.1); checkPerimeter(shift)
            H.setFlavor(second,nil,"smores")
            checkPair(true)
            -- Switching only the second bar should recolor its foil and
            -- every light from the same marshmallow-white palette.
            for _,t in ipairs({shift.rollBody,shift.foilTab,shift.barOutline.ink[1],
                    shift.barGlow.lights[1],shift.barGlow.fill[1],shift.barGlow.reflections[1]}) do
                for i,c in ipairs({255,250,240}) do near(t.tint[i],c/255) end
            end
            local cracker=captureEdges(shift)
            assert(cracker[false][1][2]>mint[false][1][2])
            checkOutlineHeight(shift,cracker[true])
            hold(0); advance(base,.1); expectEdges(base,cracker,mint,.25)
            advance(base,.1); hold(1); advance(shift,.2); checkPerimeter(shift)
            H.setFlavor(group.widgets[1],nil,nil)
            H.setFlavor(second,nil,nil)
        end
    end
    if device=="tartarus" then
        env.setArtwork(H,"wrapped"); assert(H.setThumbMode("attached"))
        local wide=shift.layout.width
        for _,wheel in ipairs({false,true}) do
            group.wheel=wheel; env.mods=0; assert(H.apply())
            checkPair(true); assert(wheel==(shift.layout.width==wide))
            local to=captureEdges(shift)
            hold(0); advance(base,.2); local from=captureEdges(base)
            hold(1); expectEdges(shift,from,to,1); advance(shift,.1); expectEdges(shift,from,to,.25)
            advance(shift,.1); checkPerimeter(shift)
            local thumb=view(group.thumb)
            assert(not thumb.barOutline:IsShown() and not (thumb.barGlow and thumb.barGlow:IsShown()))
        end
    end
end
print("Verified the shared key-row contour for the outline and glow and the clearance around title controls on separate and snapped keyboards and refills.")
print("Verified all 64 independent layer cue combinations on snapped and separate bars, single-bar suppression, modifier routing, loose caps, saved settings and peels.")

-- Mouse glow follows the modifier, while the shadow on each side plate
-- stays aligned with the figurine, including the mirrored layout.
for _,id in ipairs(H.mouseOrder) do
    env.mods=0
    assert(H.openDB({layout=id,wrapperAnimations=false,inactiveCues={outline=true,glow=true}},{}))
    local g=H.viewSettings(id)
    g.follow=true
    local other=H.addWidget(id)
    H.toggleWidgetLayer(g,other,2)
    local pos=H.editProfiles.placement(other,true)
    pos.dockTo,pos.dockSide=g.widgets[1].id,1
    for _,reverse in ipairs({false,true}) do
        g.mirror,g.extras=reverse,reverse
        hold(0); assert(H.apply())
        local first,last=view(g.widgets[1]),view(other)
        for i,v in ipairs({first,last}) do
            v.deck.left,v.deck.top=(i-1)*v.units*v.layout.dockPitch,0
        end
        hold(1); advance(last,.06)
        checkReflection(last,screenEdges(last,true))
        local fill=last.barGlow.fill[1]
        assert(fill:GetNumMaskTextures()==2)
        for mask in pairs(fill.masks) do
            assert(mask.tex:find("GrooveMouse"..last.layout.mouse))
            assert(mask.texCoord[1]==(reverse and 1 or 0))
        end
        advance(last,.2)
        assert(fill:GetNumMaskTextures()==1)
    end
end
print("Verified continuous pulse timing and mouse shadows on all side plates.")
