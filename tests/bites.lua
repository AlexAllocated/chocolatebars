-- Only bare outside chocolate may have teeth marks. The loose spiral
-- approaches the shortened resting position from a full-width sheet.
local function moving(v) return v.biteMotion~=nil end

-- Inspect the actual artwork offsets on each rendered frame, relative to
-- the fixed click plane. Preview decks have their own centered anchor.
local topRight,bottomRight,bottomLeft={-15,-8},{-15,8},{15,8}
local function checkKick(row,kick,amount,previewAnchor)
    local function near(a,b) assert(math.abs(a-b)<.0001,a.." ~= "..b) end
    amount=amount or .33
    for _,v in ipairs(row) do
        assert(moving(v)==(amount~=0) and not v.deck.animationGroup)
        local home=previewAnchor or v.inputPlane.point
        local point=v.deck.point
        for i=1,3 do assert(point[i]==home[i]) end
        near((point[4]-home[4])/v.units,kick[1]/63*amount)
        near((point[5]-home[5])/v.units,kick[2]/63*amount)
        if not previewAnchor then
            local key=v.tiles[1]
            assert(v.inputPlane.parent==v.root and v.deck.parent==v.root)
            assert(key.parent==v.inputPlane and key.point[2]==v.inputPlane)
            assert(key.dropTarget.allPoints==key and key.face.point[2]==key.artSlot)
            assert(key.artSlot.parent==v.deck and key.artSlot.point[2]==v.deck)
            for i=4,5 do near(key.artSlot.point[i],key.point[i]) end
            near(key.artSlot:GetWidth(),key:GetWidth())
            near(key.artSlot:GetHeight(),key:GetHeight())
        end
    end
end

local function throughBite(env,edge)
    for i=1,100 do
        if not edge.peeling then return end
        env.driver.scripts.OnUpdate(env.driver,.1)
    end
    error("peel never finished")
end

local function exercise(id)
    local env=dofile("tests/runtime.lua")
    local H={}
    for file in io.lines("chocolatebars.toc") do
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
        if file=="UI/Components/WrapperPeel.lua" then env.driver=env.frames[#env.frames] end
    end
    UIParent:SetSize(3800,1600)
    ChocolateBarsDB={layout=id,wrapperAnimations=false,barArtwork="wrapped",wrapSide="left",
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
    assert(H.hasBite(view(first),H.ui.paletteFor(view(first).deck))==not pad)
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
    H.db.bites=false
    assert(H.apply())
    assert(not bitten(b) and not H.hasBite(b,H.ui.paletteFor(b.deck)))
    H.db.bites=true
    assert(H.apply());assert(bitten(b))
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
        assert(not bitten(b) and not moving(a) and not moving(b))
        tick(env.driver,.01)
        assert(not a.peeling and not b.peeling and bitten(b))
        local row={a,b}
        checkKick(row,bottomRight)
        local nodes=#env.all
        local button=a.tiles[1].point
        local root=a.root.point
        local function sample(delta,amount)
            local count=#a.deck.points
            assert(env.driver.scripts.OnUpdate==tick)
            tick(env.driver,delta)
            assert(#a.deck.points==count+1 and #env.all==nodes)
            assert(a.tiles[1].point==button and a.root.point==root)
            checkKick(row,bottomRight,amount)
        end
        sample(1/60,1)
        sample(7/60,math.exp(-.166*7)*math.cos(.373*7))
        sample(.8,0) -- skip missed poses and return directly to rest
        assert(not env.driver.scripts.OnUpdate)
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
        throughBite(env,b)
        assert(not a.peeling and not b.peeling and #env.sounds==before+count)
    end
    env.setWrapEnds(H,"both")
    replaySounds(1)
    assert(not moving(a) and not moving(b))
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
    checkKick({a,b},bottomRight)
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
    checkKick({a,b},bottomRight)
    env.combat=true;env.event("PLAYER_REGEN_DISABLED")
    checkKick({a,b},bottomRight,0)
    env.combat=false;env.event("PLAYER_REGEN_ENABLED")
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
    throughBite(env,b)
    assert(bitten(a) and bitten(b) and #env.sounds==before+3)
    checkKick({a},bottomRight);checkKick({b},bottomRight)
    H.clearWrapperPeel(a)
    assert(not moving(a) and moving(b))
    -- The free ends have different flavors. Only one clip plays.
    assert(H.ui.paletteFor(a.deck).artwork~="Smores" and H.ui.paletteFor(b.deck).artwork=="Smores")
    assert(env.sounds[before+3].path==H.ui.media.."BarCrunchSmores.ogg")
end
for _,id in ipairs({"tartarusV2Pro","ansi","right"}) do exercise(id) end
print("Verified exposed bites, snapped joins, sliding light and spiral clearance on all three layouts.")

-- A standard keyboard keeps the chocolate as its paper pulls away.
-- A row of snapped bars has two outer ends but only one mouthful.
local function standard(id)
    local env=dofile("tests/runtime.lua")
    local H={}
    for file in io.lines("chocolatebars.toc") do
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
        if file=="UI/Components/WrapperPeel.lua" then env.driver=env.frames[#env.frames] end
    end
    UIParent:SetSize(4200,1500)
    ChocolateBarsDB={layout=id,wrapperAnimations=false,wrapSide="left",barArtwork="wrapped",
        inactiveCues={outline=true,glow=true}}
    env.event("ADDON_LOADED","chocolatebars");env.event("PLAYER_LOGIN")
    assert(H.db.bites)
    local group=H.viewSettings(id)
    local row={}
    local function attach(w)
        for v in pairs(H.editMode.handles) do
            if v.settings==w and v.root:IsShown() then
                v.deck.left,v.deck.top=50+#row*v.layout.dockPitch*v.units,480
                row[#row+1]=v
                return
            end
        end
        error("missing "..id)
    end
    local function check(side)
        for i,v in ipairs(row) do
            local here=side=="left" and i==1 or side=="right" and i==#row
            local cut=H.biteSide(v,H.ui.paletteFor(v.deck))
            assert(cut==(here and side or nil) and v.paintedBiteSide==cut)
            local face=v.sculpture.flank1
            assert((face and face:IsShown() or false)==here)
            if here then
                assert((face.point[4]==0)==(side=="left"))
                local pieces=not v.wrapped and 1 or side=="left" and 2 or 4
                local last=v.wrapped and -H.wrapperHeaderHeight or 0
                for j=1,5 do
                    local strip=v.sculpture["flank"..j]
                    assert((strip and strip:IsShown() or false)==(j<=pieces))
                    if j<=pieces then
                        local y=-strip.point[5]/v.units
                        local edge=strip.point[4]+(side=="right" and strip:GetWidth() or 0)
                        assert(math.abs(edge/v.units-(side=="left" and 0 or v.layout.wrapWidth))<.001)
                        assert(math.abs(y-last)<.001,"gap in retained chocolate")
                        last=y+strip:GetHeight()/v.units
                    end
                end
                assert(math.abs(last-4.74)<.001)
                if v.wrapped then
                    assert(face.tex:match("TabletLeft.blp$"))
                    if side=="right" then
                        assert(face.texCoord[1]>.5 and v.sculpture.flank2.texCoord[1]>.75)
                        -- The paper ends at least .08 pitch before the closest tooth.
                        local tip=(v.rightFlap.point[4]+v.rightFlap:GetWidth())/v.units
                        assert(tip+.08<v.layout.wrapWidth-1.80)
                    else
                        assert(face.texCoord[1]<.01,"left crown must stay whole")
                        assert(v.sculpture.flank2.tex:match("Jacket.blp$"))
                        assert(H.foilSpan(v,false)>1.90,"roll reaches the left bite")
                    end
                else
                    assert(face.tex:match("Jacket.blp$"))
                    local stop=v.layout.seam+v.layout.dockPitch
                    assert(math.abs((v.header.point[4]+v.header:GetWidth())/v.units-stop)<.001)
                    assert(math.abs(v.arrange.point[4]/v.units-stop+.43)<.001)
                end
            end
        end
    end
    local function replay(side,bare)
        local before=#env.sounds
        local a,b=row[1],row[#row]
        local edge=side=="left" and a or b
        local key=edge.tiles[1]
        local x,y=key.point[4],key.point[5]
        H.replayWrapperPeels(a,row)
        for _,v in ipairs(row) do assert(not moving(v)) end
        for _,v in ipairs(row) do
            assert(v.peeling and v.peeling.biteSide==(v==edge and side or nil))
        end
        local p=edge.peeling
        if side then
            local piece=bare and p.stock or p.ends[1]
            assert(piece[side.."Mask"].tex:match(side=="left" and "JacketPaperLeft.blp$" or "JacketPaperRight.blp$"))
            for i=1,4 do
                local strip=edge.sculpture["flank"..i]
                local crown=edge.wrapped and i==1
                assert(strip:IsShown() and strip.tex:match(crown and "TabletLeft.blp$" or "TabletAnsi.blp$"))
                if crown then assert(strip.texCoord[1]<.5) end
            end
            local wait=0
            while not p.run.biteAt do
                env.driver.scripts.OnUpdate(env.driver,.01)
                wait=wait+1
                assert(wait<600)
            end
            assert(edge.peeling and edge.sculpture.flank4:IsShown())
            assert((bare and p.frame or piece.deck):GetAlpha()==0)
            assert(env.sounds[#env.sounds].path:match("BarCrunch"))
        end
        throughBite(env,edge)
        for _,v in ipairs(row) do assert(not v.peeling) end
        assert(edge.tiles[1]==key and key.point[4]==x and key.point[5]==y)
        if side then
            local kick=side=="left" and bottomLeft or topRight
            checkKick(row,kick)
            for i=1,25 do
                env.driver.scripts.OnUpdate(env.driver,1/60)
                if i==1 then checkKick(row,kick,1) end
                if i==8 then checkKick(row,kick,math.exp(-.166*7)*math.cos(.373*7)) end
            end
            checkKick(row,kick,0)
            assert(not env.driver.scripts.OnUpdate)
        else
            for _,v in ipairs(row) do assert(not moving(v)) end
        end
        check(side)
        local total=side and (bare and 3 or 2) or (bare and 2 or 1)
        assert(#env.sounds==before+total)
        assert(env.sounds[before+1].path:match("WrapperTear"))
        if bare then assert(env.sounds[before+2].path:match("BarBreak")) end
    end
    attach(group.widgets[1])
    for _,n in ipairs({1,3}) do
        for j=2,n do
            local w=H.addWidget(id)
            H.toggleWidgetLayer(group,w,j)
            local pos=H.editProfiles.placement(w,true)
            pos.dockTo,pos.dockSide=group.widgets[j-1].id,1
            assert(H.apply())
            attach(w)
        end
        env.setArtwork(H,"wrapped")
        for _,wrap in ipairs({"left","right","both","right","left","unwrapped"}) do
            if wrap=="unwrapped" then env.setArtwork(H,wrap) else env.setWrapEnds(H,wrap) end
            local side=({left="right",right="left",unwrapped="right"})[wrap]
            check(side)
            for _,layer in ipairs({0,1,2,1,0}) do
                env.mods=layer;env.event("MODIFIER_STATE_CHANGED")
                for _,v in ipairs(row) do
                    for i=1,24 do
                        local tick=v.foilStop.scripts.OnUpdate
                        if tick then tick(v.foilStop,.01) end
                    end
                    if v.barGlow and v.barGlow:IsShown() and side then
                        local mask=assert(v.barGlow.cut)
                        local name=side=="left" and "BiteLeft" or wrap=="unwrapped" and "BiteRight" or "BiteRightCorner"
                        assert(mask.tex:find(name..".blp",1,true))
                        local y=side=="left" and 2.28 or wrap=="unwrapped" and 0 or -H.wrapperHeaderHeight
                        assert(math.abs(-mask.point[5]/v.units-y)<.001)
                    end
                end
            end
            replay(side,wrap=="unwrapped")
        end
    end
    -- The far end can move the bite without changing the first bar's finish.
    H.setArtwork(row[3].settings,nil,"right")
    assert(H.apply()); check("left")
    H.setArtwork(row[3].settings,nil,nil)
    assert(H.apply()); check("right")
    env.combat=true;env.event("PLAYER_REGEN_DISABLED")
    H.db.bites=false;H.changed()
    assert(H.pending);check("right")
    env.combat=false;env.event("PLAYER_REGEN_ENABLED")
    check(nil); replay(nil,true)
    assert(not H.db.bites and not H.playBarSound("crunch"))
    H.db.bites=true;assert(H.apply());check("right")
    H.selectTheme("peanutbuttercups");check(nil)
    H.selectTheme("chocolate")
    H.openEditor()
    local e=H.editor
    e.sectionButtons.effects.scripts.OnClick()
    local preview=e.previewArt
    assert(preview.paintedBiteSide=="right")
    H.replayWrapperPeels(preview,row)
    assert(preview.peeling and row[3].peeling)
    local home=preview.deck.point
    throughBite(env,preview)
    checkKick({preview},topRight,.33,home);checkKick(row,topRight)
    H.replayWrapperPeels(preview,row)
    checkKick({preview},topRight,0,home);checkKick(row,topRight,0)
    e.biteToggle.scripts.OnClick()
    assert(not preview.peeling and not row[3].peeling and not preview.paintedBiteSide)
    check(nil)
    local settings=CopyTable(H.db)
    e.biteToggle.scripts.OnClick()
    assert(preview.paintedBiteSide=="right")
    check("right")
    e.panel:Hide()
    for _,mode in ipairs({"keycaps","outlined","actions"}) do env.setArtwork(H,mode);check(nil) end
    assert(H.openDB(settings,CopyTable(H.char)) and H.apply() and H.db.bites==false)
end
for _,id in ipairs({"left","right","ansi"}) do standard(id) end
print("Verified one exposed keyboard bite per group, paper-only withdrawal, light, audio, timing and opt-out.")
