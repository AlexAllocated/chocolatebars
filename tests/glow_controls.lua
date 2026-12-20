-- Exercise the actual Layer activity sliders while a snapped glow is moving.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
HandCasterDB={layout="left",wrapperAnimations=false,inactiveCues={outline=true,glow=true}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local group=H.viewSettings("left")
local second=H.addWidget("left")
H.toggleWidgetLayer(group,second,2)
local pos=H.editProfiles.placement(second,true)
pos.dockTo,pos.dockSide=group.widgets[1].id,1
assert(H.apply())
local function view(bar)
    for v in pairs(H.editMode.handles) do
        if v.settings==bar and v.root:IsShown() then return v end
    end
end
local base,shift=view(group.widgets[1]),view(second)
base.deck.left,base.deck.top=0,180
shift.deck.left,shift.deck.top=base.units*base.layout.dockPitch,180

local function click(b) b.scripts.OnClick(b) end
local function hold(mods)
    env.mods=mods
    env.event("MODIFIER_STATE_CHANGED")
end
local function near(a,b) assert(math.abs(a-b)<.00001, tostring(a).." differs from "..tostring(b)) end
local function tick(v,time)
    env.now=time
    local light=v.barGlow
    assert(light:IsVisible() and v.barOutline:GetAlpha()==H.db.outlineStrength)
    light.scripts.OnUpdate(light,0)
    return light:GetAlpha()
end

H.openEditor()
local E=H.editor
click(E.globalTab); click(E.sectionButtons.cues)
local function slider(title)
    for _,s in ipairs(env.all) do
        if s.kind=="Slider" and s.helpTitle==title then
            assert(s:IsVisible() and s:IsEnabled() and s.value==1)
            assert(s:GetParent():GetParent()==E.globalPages.cues)
            return s
        end
    end
    error("Missing slider "..title)
end
local intensity,speed=slider("Glow intensity"),slider("Pulse speed")
local strength=slider("Outline strength")
-- Inspect both mirrored bottom tiles after live changes, including when
-- the outline was already on screen and its geometry was cached.
local function checkCorners(v,lit)
    local function check(pool,square)
        local ends=0
        for _,tile in ipairs(pool) do
            if tile:IsShown() then
                local a,b,c,d=unpack(tile.texCoord)
                if a<.5 and math.abs(a-b)>.01 and math.abs(c-d)>.01 then
                    assert(math.floor(4*a)==(c>d and square and 1 or 0))
                    ends=ends+1
                end
            end
        end
        assert(ends==(v.wrapped and not v.layout.mouse and 2 or 4))
    end
    check(v.barOutline.ink,lit)
    if lit then check(v.barGlow.lights,true) end
end
checkCorners(base,true)
local toggle=E.inactiveCues.glow
local panel=toggle:GetParent()
assert(panel==intensity:GetParent() and panel==speed:GetParent())
assert(strength:GetParent()==E.inactiveCues.outline:GetParent())
assert(intensity.point[3]==speed.point[3])
assert(intensity.point[2]+intensity:GetWidth()<speed.point[2])
assert(speed.point[2]+speed:GetWidth()<=panel:GetWidth()-16)
assert(-intensity.point[3]-19>=-toggle.point[3]+toggle:GetHeight())
assert(-speed.point[3]+speed:GetHeight()<=panel:GetHeight())

-- Start far enough into the session to catch resets based on absolute time.
env.combat=true
local start=36000+1.8
near(tick(base,start),.69)
hold(1)
shift.foilStop.scripts.OnUpdate(shift.foilStop,.08)
local x=shift.travelBands[1]
intensity:SetValue(.6)
near(shift.barGlow:GetAlpha(),.6*.69)
strength:SetValue(.42)
near(shift.barOutline:GetAlpha(),.42)
near(shift.barGlow:GetAlpha(),.6*.69)
speed:SetValue(2)
near(shift.barOutline:GetAlpha(),.42)
near(shift.barGlow:GetAlpha(),.6*.69)
assert(shift.travelBands[1]==x and not H.pending)
near(tick(shift,start+.9),.6*.38)
hold(0)
near(base.barGlow:GetAlpha(),.6*.38)
speed:SetValue(.5)
near(base.barGlow:GetAlpha(),.6*.38)
near(tick(base,start+4.5),.6*.69)
speed:SetValue(0)
near(base.barGlow:GetAlpha(),.6)
near(tick(base,start+8.4),.6)
checkCorners(base,true)
intensity:SetValue(0)
checkCorners(base,false)
near(base.barGlow:GetAlpha(),0)
assert(base.barOutline:IsShown() and base.barOutline:GetAlpha()==.42)
strength:SetValue(0)
near(base.barOutline:GetAlpha(),0)
intensity:SetValue(.45)
checkCorners(base,true)
near(base.barGlow:GetAlpha(),.45)
strength:SetValue(.73)
click(E.inactiveCues.outline)
assert(not strength:IsEnabled() and not base.barOutline:IsShown())
click(E.inactiveCues.outline)
assert(strength:IsEnabled() and strength.value==.73)
near(base.barOutline:GetAlpha(),.73)
hold(1)
near(shift.barGlow:GetAlpha(),.45)
click(toggle)
checkCorners(shift,false)
assert(not intensity:IsEnabled() and not speed:IsEnabled() and not shift.barGlow:IsShown())
click(toggle)
checkCorners(shift,true)
assert(intensity:IsEnabled() and speed:IsEnabled() and intensity.value==.45 and speed.value==0)
near(shift.barGlow:GetAlpha(),.45)
speed:SetValue(1)
near(shift.barGlow:GetAlpha(),.45*.69)
assert(not H.pending)
env.combat=false
speed:SetValue(1.5)
assert(H.apply())
near(tick(shift,start+9.6),.45)
-- Reuse the same two frames after peeling just one neighbor. The glow
-- crossing the join must never extend into the air over the bare half.
H.setArtwork(second,nil,"unwrapped")
assert(H.apply() and base.wrapped and not shift.wrapped)
local function checkJoin(v)
    local seam=shift.deck.left+shift.layout.seam*shift.units
    for _,frame in ipairs({v.barOutline,v.barGlow}) do
        local sawPaper=false
        for _,t in ipairs(frame.shoulder or {}) do
            if t:IsShown() and t.point[5]>0 then
                sawPaper=true
                assert(v.deck.left+t.point[4]+t:GetWidth()<=seam+.001)
                for mask in pairs(t.masks) do
                    near(v.deck.left+mask.dx*v.units,base.deck.left)
                end
            end
        end
        assert(sawPaper)
    end
end
checkJoin(shift)
hold(0); base.foilStop.scripts.OnUpdate(base.foilStop,.05)
checkJoin(base)
hold(1); shift.foilStop.scripts.OnUpdate(shift.foilStop,.05)
checkJoin(shift)
shift.foilStop.scripts.OnUpdate(shift.foilStop,.2)
H.setArtwork(second,nil,nil)
assert(H.apply())
local restored=H.openDB(CopyTable(H.db),CopyTable(H.char))
assert(restored.glowIntensity==.45 and restored.pulseSpeed==1.5 and restored.outlineStrength==.73)
assert(H.openDB({inactive=.05},{}).inactive==.1)
assert(H.openDB({inactive=0/0},{}).inactive==.8)
assert(H.openDB({inactive=2},{}).inactive==1)
for _,test in ipairs({{0,0,0,0},{-1,3,0,2},{2,-5,1,0},{0/0,"invalid",1,1}}) do
    local db=H.openDB({glowIntensity=test[1],pulseSpeed=test[2],outlineStrength=test[1]}, {})
    assert(db.glowIntensity==test[3] and db.pulseSpeed==test[4] and db.outlineStrength==test[3])
end
print("Verified glow sliders, steady light, continuous retiming, combat changes, toggles and saved settings.")
