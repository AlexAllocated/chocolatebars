-- Only bare outside chocolate may have teeth marks. The loose spiral
-- approaches the shortened resting position from a full-width sheet.
local function exercise(id)
    local env=dofile("tests/runtime.lua")
    local H={}
    for file in io.lines("chocolatebars.toc") do
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
        if file=="WrapperPeel.lua" then env.driver=env.frames[#env.frames] end
    end
    UIParent:SetSize(3800,1600)
    HandCasterDB={layout=id,wrapperAnimations=false,barArtwork="wrapped",wrapSide="left",
        inactiveCues={outline=true,glow=true}}
    env.event("ADDON_LOADED","chocolatebars")
    env.event("PLAYER_LOGIN")
    local function view(w)
        for v in pairs(H.editMode.handles) do
            if v.settings==w and v.root:IsShown() then return v end
        end
    end
    local function close(a,b) assert(math.abs(a-b)<.001,id.." "..a.." ~= "..b) end
    local function tip(v)
        local spiral=v.rollRight
        assert(spiral:IsVisible())
        close(spiral.point[4],v.rollBody.point[4]+v.rollBody:GetWidth())
        return (spiral.point[4]+spiral:GetWidth())/v.units
    end
    local g=H.db.views[id]
    local first=g.widgets[1]
    local pad=id=="tartarusV2Pro"
    assert(not H.hasBite(view(first),H.ui.paletteFor(view(first).deck)))
    if pad then assert(H.setThumbMode("hidden"))
    else
        g.extendedKeys=true
        H.useKeyboardLayout(H.db.keyboardLayout)
    end
    assert(H.apply())
    local a=view(first)
    local endAt=pad and 5.30 or a.layout.dockPitch-.07
    close(tip(a),endAt)
    local w=H.addWidget(id)
    H.toggleWidgetLayer(g,w,2)
    local pos=H.editProfiles.placement(w,true)
    pos.dockTo,pos.dockSide=first.id,1
    assert(H.apply())
    local b=view(w)
    assert(a.rightBar==b and not a.rollRight:IsShown())
    assert(not H.hasBite(a,H.ui.paletteFor(a.deck)))
    assert(H.hasBite(b,H.ui.paletteFor(b.deck)))
    if pad then
        assert(not a.sculpture.bite0:IsShown() and b.sculpture.bite0:IsShown())
    else
        assert(a.sculpture.corner4.texCoord[3]>.75 and b.sculpture.corner4.texCoord[3]<.75)
    end
    local function bitten(v)
        if pad then return v.sculpture.bite0:IsShown() and v.sculpture.bite1:IsShown() end
        local corner=v.sculpture.corner4
        return corner.tex:match("BreakBacking.blp$") and corner.texCoord[3]<.75
    end
    local function replay()
        local before=#env.sounds
        H.replayWrapperPeels(a,{a,b})
        assert(not a.peeling.bite and b.peeling.bite and not bitten(b))
        local v=pad and a or b
        local p=assert(v.peeling)
        local tick=assert(env.driver.scripts.OnUpdate)
        for i=1,400 do
            tick(env.driver,.01)
            if p.index==47 then break end
        end
        assert(p.index==47 and not bitten(b) and not p.run.fractured)
        assert(#env.sounds==before+1 and env.sounds[before+1].path:find("WrapperTear"))
        if pad then
            assert(p.sheetCount==2)
            local spiral=p.caps[2]
            close(spiral.point[4]+spiral:GetWidth(),(a.layout.width+tip(b))*b.units)
        else
            local _,full=H.foilSpan(b,true)
            close(p.foil.point[4]+full*b.units*p.foil:GetWidth()/p.frame:GetWidth(),tip(b)*b.units)
        end
        local cap=b.peeling.ends[1]
        for i=1,120 do
            tick(env.driver,.01)
            if cap.deck:GetAlpha()==0 then break end
        end
        assert(cap.deck:GetAlpha()==0 and not bitten(b))
        assert(p.run.fractured and #env.sounds==before+2 and env.sounds[before+2].path:find("BarBreak"))
        for i=1,10 do tick(env.driver,.01) end
        assert(b.peeling and not bitten(b) and #env.sounds==before+2)
        for i=1,12 do
            tick(env.driver,.01)
            if #env.sounds==before+3 then break end
        end
        assert(b.peeling and not bitten(b) and #env.sounds==before+3)
        for i=1,6 do tick(env.driver,.01) end
        assert(not bitten(b))
        tick(env.driver,.01)
        assert(not a.peeling and not b.peeling and bitten(b))
        assert(#env.sounds==before+3 and env.sounds[before+3].path==H.ui.media.."BarCrunch04-V80.ogg")
        assert(not env.sounds[before+3].stopFade)
    end
    replay()
    -- Assert the three-mask limit during slides and reversals, including
    -- cross-flavor shadows, the light on the wall and the outline.
    a.deck.left,a.deck.top=50,480
    b.deck.left,b.deck.top=50+a.layout.dockPitch*a.units,480
    for _,theme in ipairs({"smores","peanutbuttercups","ube"}) do
        H.setFlavor(w,nil,theme)
        assert(H.apply())
        for _,mod in ipairs({1,0,1,0}) do
            env.mods=mod; env.event("MODIFIER_STATE_CHANGED")
            local v=mod==1 and b or a
            for i=1,25 do
                if v.foilStop.scripts.OnUpdate then v.foilStop.scripts.OnUpdate(v.foilStop,.01) end
            end
            if mod==1 then
                local cut=theme~="peanutbuttercups"
                for _,frame in ipairs({v.barGlow,v.barOutline}) do
                    assert(frame:IsShown() and (frame.cut~=nil)==cut)
                    if cut then
                        assert((frame.cut.tex:find("Thin")~=nil)==(theme=="smores"))
                        local t=frame.lights or frame.ink
                        local found=false
                        for _,part in ipairs(t) do
                            if part:IsShown() and part.biteMask==frame.cut then found=true end
                        end
                        assert(found)
                    end
                end
                if cut then close(tip(b),endAt-(theme=="smores" and .115 or 0))
                else assert(tip(b)>endAt+1) end
            end
        end
    end
    local function replaySounds(count)
        local before=#env.sounds
        H.replayWrapperPeels(b,{a,b})
        local tick=assert(env.driver.scripts.OnUpdate)
        for i=1,50 do tick(env.driver,.1) end
        assert(not a.peeling and not b.peeling and #env.sounds==before+count)
    end
    env.setWrapEnds(H,"both")
    replaySounds(1)
    assert(not H.hasBite(b,H.ui.paletteFor(b.deck)) and tip(b)>endAt+1)
    env.setArtwork(H,"unwrapped")
    assert(not b.rollBody:IsShown() and H.hasBite(b,H.ui.paletteFor(b.deck)))
    replaySounds(3)
    assert(bitten(b))
    assert(env.sounds[#env.sounds].path==H.ui.media.."BarCrunch04-V80.ogg")
    H.setFlavor(w,nil,"smores")
    assert(H.apply())
    replaySounds(3)
    assert(env.sounds[#env.sounds].path==H.ui.media.."BarCrunchSmores-V80.ogg")
    H.setBarVolume("crunch",0)
    replaySounds(2)
    assert(bitten(b) and env.sounds[#env.sounds].path:find("BarBreak"))
    H.setBarVolume("crunch",1)
    H.replayWrapperPeels(b,{a,b})
    assert(not bitten(b))
    local before=#env.sounds
    H.finishWrapperPeels()
    assert(not b.peeling and bitten(b) and #env.sounds==before)
    -- Interrupting the windup must cancel the clip, but never leave
    -- the temporary intact mold visible over the steady-state artwork.
    H.replayWrapperPeels(b,{a,b})
    for i=1,400 do
        env.driver.scripts.OnUpdate(env.driver,.01)
        if b.peeling.run.crunchHandle then break end
    end
    assert(b.peeling.run.crunchHandle and not bitten(b))
    env.combat=true
    env.event("PLAYER_REGEN_DISABLED")
    assert(not b.peeling and bitten(b) and env.sounds[#env.sounds].stopFade)
    env.combat=false
    env.event("PLAYER_REGEN_ENABLED")
    H.setBarSounds(false)
    replaySounds(0)
    assert(bitten(b))
    env.setArtwork(H,"keycaps")
    assert(not H.hasBite(b,H.ui.paletteFor(b.deck)))
    -- Two free right edges share one login clock and one bite sound.
    env.setArtwork(H,"unwrapped")
    pos=H.editProfiles.placement(w,true)
    pos.dockTo,pos.dockSide=nil,nil
    assert(H.apply())
    assert(not a.rightBar and bitten(a) and bitten(b))
    H.setBarSounds(true)
    H.setWrapperAnimations(true)
    before=#env.sounds
    env.event("PLAYER_ENTERING_WORLD",false,true)
    for i=1,12 do env.driver.scripts.OnUpdate(env.driver,.05) end
    assert(a.peeling.bite and b.peeling.bite and not bitten(a) and not bitten(b))
    local tick=env.driver.scripts.OnUpdate
    for i=1,90 do tick(env.driver,.05) end
    assert(bitten(a) and bitten(b) and #env.sounds==before+3)
    -- The free ends have different flavors. Only one clip plays.
    assert(H.ui.paletteFor(a.deck).artwork~="Smores" and H.ui.paletteFor(b.deck).artwork=="Smores")
    assert(env.sounds[before+3].path==H.ui.media.."BarCrunchSmores.ogg")
end
for _,id in ipairs({"tartarusV2Pro","ansi","right"}) do exercise(id) end
print("Verified exposed bites, snapped joins, sliding light and spiral clearance on all three layouts.")
