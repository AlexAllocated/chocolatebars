local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")

local function view(bar)
    for v in pairs(H.editMode.handles) do
        if v.settings==bar and v.root:IsShown() then return v end
    end
end
local function hold(mask)
    env.mods=mask; env.event("MODIFIER_STATE_CHANGED")
end
local function advance(v,time)
    assert(v.foilStop.scripts.OnUpdate)(v.foilStop,time)
end
local function setup(id,mode)
    env.mods=0
    assert(H.openDB({layout=id,wrapperAnimations=false,barArtwork=mode,
        wrapSide="both",matteIntensity=.8,inactiveCues={matte=true,glow=false,foil=false}},{}))
    local g=H.viewSettings(id)
    if H.layouts[id].mouse then g.follow=true; g.mirror=true end
    for i=2,3 do
        local child=H.addWidget(id)
        H.toggleWidgetLayer(g,child,i)
        local pos=H.editProfiles.placement(child,true)
        pos.dockTo,pos.dockSide=g.widgets[i-1].id,1
    end
    assert(H.apply())
    local bars={}
    for i,w in ipairs(g.widgets) do
        local v=assert(view(w))
        v.deck.left,v.deck.top=40+(i-1)*v.units*v.layout.dockPitch,240
        bars[i]=v
    end
    assert(bars[1].rightBar==bars[2] and bars[2].rightBar==bars[3])
    return bars[1],bars[2],bars[3],g.thumb and view(g.thumb)
end

local function near(a,b) return math.abs(a-b)<.00001 end
local function clean(v,amount)
    assert(not v.finishSlide and not v.foilStop.scripts.OnUpdate)
    for _,t in ipairs(v.mattePieces or {}) do assert(not t:IsShown()) end
    for _,t in ipairs(v.paperPieces or {}) do assert(not t:IsShown()) end
    for _,t in pairs(v.sculpture or {}) do
        assert(t:GetAlpha()==1 and t.desaturation==amount)
    end
    assert(v.headerPaper:GetAlpha()==1)
    for _,b in ipairs(v.tiles) do
        assert(not b.matteAmount and b.cap.desaturation==amount and b.pressedCap.desaturation==amount)
    end
end

-- Move the matte cut through each outer sleeve, then reuse the pieces.
-- The mask stays anchored to the whole sleeve, even on a partial segment.
local function checkSleeve(v,face)
    assert(face:IsShown())
    local x=(face.point[4]+face.width*.5)/v.units
    H.slideMatteArt(v,{face==v.leftPaper and "leftPaper" or "rightPaper"},{x-1,x,-2,10},0)
    local pieces=0
    for _,t in ipairs(v.paperPieces) do
        if t:IsShown() and t.mask then
            assert(t.mask==face.mask and t.mask.allPoints==face and t.tex==face.tex)
            pieces=pieces+1
        end
    end
    assert(pieces>=2)
    H.slideMatteArt(v,{"headerPaper"},{x-1,x,-2,10},0)
    for _,t in ipairs(v.paperPieces) do assert(not t:IsShown() or not t.mask) end
    H.clearMatteArt(v)
    face:SetAlpha(1)
end

-- Sample the actual composited hardware on both sides of the moving edge.
-- Check that it travels through the baked art, not just the loose caps.
local function sample(v,x,y,expected)
    local n=0
    for _,t in ipairs(v.mattePieces) do
        if t:IsShown() then
            local l,top=t.point[4]/v.units,-t.point[5]/v.units
            if x>l and x<l+t.width/v.units and y>top and y<top+t.height/v.units then
                assert(near(t.desaturation,expected) and t:GetAlpha()==1)
                assert(t.tex or t.color)
                n=n+1
            end
        end
    end
    assert(n>0)
end
local function checkRows(v,offset,entering)
    for _,row in ipairs(v.layout.rows) do
        local edge=row.first.x-.0325+offset
        local y=row.first.y+.5
        sample(v,edge-.01,y,entering and 0 or .8)
        sample(v,edge+.01,y,entering and .8 or 0)
    end
    local first,last=v.tiles[1].cap.desaturation,v.tiles[5].cap.desaturation
    if entering then assert(first<last) else assert(first>last) end
    assert(not v.tiles[1].icon.desaturated and not v.tiles[1].cd.desaturated)
end
local a,b,c=setup("left","wrapped")
env.combat=true
hold(1)
assert(b.travelBands and not b.foilTab:IsShown() and not b.barOutline:IsShown())
assert(a.matteStrength==0 and b.matteStrength==.8)
advance(b,.05)
for _,v in ipairs({a,b}) do
    assert(v.paperPieces.used>0)
    for _,t in ipairs(v.paperPieces) do assert(t:GetParent()==v.paperPlane) end
    for _,t in ipairs(v.mattePieces) do assert(t:GetParent()==v.deck) end
end
checkRows(a,5*.4375); checkRows(b,5*.4375,true)
H.refreshHUD(true)
checkRows(a,5*.4375); checkRows(b,5*.4375,true)
hold(0)
checkRows(a,5*.4375); checkRows(b,5*.4375,true)
advance(a,.05); checkRows(a,5*.4375*.5625)
advance(a,.2); clean(a,0); clean(b,.8)
hold(2); advance(c,.05)
checkRows(a,4.375); checkRows(b,4.375,true)
assert(c.matteStrength==.8)
advance(c,.05)
assert(a.matteStrength==.8 and a.mattePieces.used==0); checkRows(b,2.5); checkRows(c,2.5,true)
advance(c,.1); clean(a,.8); clean(b,.8); clean(c,0)
env.combat=false

H.db.inactiveCues.glow,H.db.inactiveCues.outline=true,true
H.refreshInactiveCues()
hold(1); advance(b,.05)
assert(b.barOutline:IsShown() and b.barGlow:IsShown())
checkRows(b,b.travelBands[1]-b.perimeter[1])
H.db.inactiveCues.matte=false; H.refreshInactiveCues()
assert(b.travelBands and b.barGlow:IsShown())
advance(b,.2); clean(b,0); clean(c,0)
H.db.inactiveCues.matte=true; H.refreshInactiveCues()
hold(0); advance(a,.04); H.setHUDPeeling(true)
clean(a,0); clean(b,0)
H.setHUDPeeling(false); clean(a,0); clean(b,.8)
hold(1); advance(b,.04); H.viewPosition(b).dockTo=nil; H.positionBars()
advance(b,.02); clean(a,.8); clean(b,0)
hold(0); clean(a,0); clean(b,.8)

for _,id in ipairs({"left","right","ansi","tartarus","tartarusPro","tartarusV2Pro","mouse12"}) do
    local thumb
    a,b,c,thumb=setup(id,"wrapped")
    hold(1); advance(b,.05)
    if thumb then clean(thumb,0) end
    local edge=(a.layout.seam or 0)+a.layout.dockPitch*.4375
    sample(a,edge-.02,.71,.8); sample(a,edge+.02,.71,0)
    sample(b,edge-.02,.71,0); sample(b,edge+.02,.71,.8)
    advance(b,.2); clean(a,.8); clean(b,0)
    hold(0); advance(a,.05)
    local n=#a.mattePieces
    advance(a,.2); hold(1); advance(b,.05)
    assert(#a.mattePieces==n)
    if not a.layout.mouse then
        checkSleeve(a,a.leftPaper)
        checkSleeve(thumb or c,(thumb or c).rightPaper)
    end
    H.hideHUD(); clean(a,.8); clean(b,0)
end
a,b=setup("right","keycaps")
hold(1); advance(b,.05)
assert(b.tiles[3].cap.desaturation>0 and b.tiles[3].cap.desaturation<.8)
assert(b.tiles[3].cap.desaturation==b.tiles[3].pressedCap.desaturation)
H.refreshHUD(true); advance(b,.2); clean(a,.8); clean(b,0)
hold(0); advance(a,.05)
H.db.matteIntensity=0; H.refreshInactiveCues()
clean(a,0); clean(b,0)
print("Verified per-row matte travel, loose caps, variable intensity, jumps, reversals, refreshes and cleanup on keyboards, keypads and a mouse.")

-- Fade alone must follow the very same stepped path, without touching any
-- of the paper, the board, or the foil. Check every key, including wide keys.
local function checkFade(v,travel,minimum)
    local partial=false
    for i,k in ipairs(v.layout.keys) do
        local b=v.tiles[i]
        local x=k.x-(v.layout.rows and v.layout.rows[k.row].first.x-.0325 or 0)
        local l=math.max(x,travel)
        local r=math.min(x+k.w,travel+v.layout.dockPitch)
        local expected=minimum+(1-minimum)*math.max(0,r-l)/k.w
        assert(near(b.face:GetAlpha(),expected) and near(b.pressedCap:GetAlpha(),expected))
        if b.wheelTitle then assert(near(b.wheelTitle:GetAlpha(),expected)) end
        if expected>minimum+.001 and expected<.999 then partial=true end
    end
    for _,name in ipairs({"header","headerPaper","shell","leftStamp","rightStamp","rollBody","settingsButton"}) do
        if not H.live.matte or name~="headerPaper" and name~="shell" then assert(v[name]:GetAlpha()==1) end
    end
    for _,t in ipairs(v.mattePieces or {}) do if t:IsShown() then assert(t:GetAlpha()==1) end end
    if not H.live.matte then
        for _,t in pairs(v.sculpture or {}) do assert(t:GetAlpha()==1 and not t.desaturated) end
        for _,t in ipairs(v.mattePieces or {}) do assert(not t:IsShown()) end
    end
    return partial
end
for _,id in ipairs({"left","ansi","tartarus","tartarusV2Pro","mouse12"}) do
    local thumb
    a,b,c,thumb=setup(id,"wrapped")
    H.db.inactiveCues.matte,H.db.inactiveCues.fade=false,true
    H.db.inactive=.25; H.refreshInactiveCues()
    env.combat=true
    local pitch=a.layout.dockPitch
    hold(1); advance(b,.05)
    checkFade(a,.4375*pitch,.25); checkFade(b,-.5625*pitch,.25)
    if id=="left" then assert(checkFade(b,-.5625*pitch,.25)) end
    if thumb then checkFade(thumb,0,.25) end
    hold(0); checkFade(a,.4375*pitch,.25); checkFade(b,-.5625*pitch,.25)
    H.db.inactive=.45; H.refreshInactiveCues()
    checkFade(a,.4375*pitch,.45); checkFade(b,-.5625*pitch,.45)
    advance(a,.2); checkFade(a,0,.45); checkFade(b,pitch,.45)
    hold(2); advance(c,.2*(1-math.sqrt(.5)))
    checkFade(a,pitch,.45); checkFade(b,0,.45); checkFade(c,-pitch,.45)
    H.db.inactiveCues.matte=true; H.refreshInactiveCues()
    advance(c,.2*(math.sqrt(.5)-.25))
    checkFade(b,.875*pitch,.45); checkFade(c,-.125*pitch,.45)
    for _,key in ipairs(c.tiles) do
        assert(near(key.cap.desaturation/.8,(1-key.face:GetAlpha())/.55))
    end
    H.db.inactiveCues.matte=false; H.refreshInactiveCues()
    checkFade(c,-.125*pitch,.45)
    H.db.inactiveCues.fade=false; H.refreshInactiveCues()
    assert(not c.foilStop.scripts.OnUpdate)
    for _,v in ipairs({a,b,c}) do checkFade(v,0,1) end
    env.combat=false
end
print("Verified keys-only opacity slides independently and with matte, including reversals, long jumps and mid-slide cue edits.")
