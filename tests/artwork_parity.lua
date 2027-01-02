-- Exercise the actual HUD, including a flavor swap on a held key and the
-- two joins in a snapped Tartarus group, without asking WoW to cast anything.
local env=dofile("tests/runtime.lua")
local custom=arg[1]=="custom"
local H={}
for path in io.lines("chocolatebars.toc") do
    if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
end
UIParent:SetSize(3200,1600)
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local function view(w)
    for v in pairs(H.editMode.handles) do if v.root:IsShown() and v.settings==w then return v end end
    error("Missing bar "..w.id)
end
-- Evaluate both projections at the exact dock seam, inside the half-pixel
-- overlap. Matching rectangles alone can hide a reset in the light or chips.
local function sample(v,x,y)
    for id,t in pairs(v.sculpture) do
        if t:IsShown() and (id=="base" or tostring(id):match("^slice")) then
            local l,top=t.point[4]/v.units,-t.point[5]/v.units
            local u=(x-l)*v.units/t:GetWidth()
            local f=(y-top)*v.units/t:GetHeight()
            if u>=0 and u<=1 and f>=0 and f<=1 then
                local uv=t.texCoord
                return uv[1]+u*(uv[2]-uv[1]),uv[3]+f*(uv[4]-uv[3])
            end
        end
    end
    error("Uncovered join on "..v.layoutID.." at "..x..", "..y)
end
local function checkSampler(a,b)
    for _,y in ipairs({1.21,H.moldHeight(a.layout)-.085}) do
        local l,t=sample(a,a.layout.width,y)
        local r,u=sample(b,0,y)
        assert(math.abs(l-r)<.00001 and math.abs(t-u)<.00001,a.layoutID.." discontinuous sampler "..l.." / "..r)
    end
end
local function joined(a,b)
    assert(a.joinRight and b.joinLeft and a.header~=b.header)
    assert(a.header:IsVisible() and b.header:IsVisible() and a.title:IsVisible() and b.title:IsVisible())
    assert(not a.settingsButton:IsVisible())
    local edge=a.header.point[4]+a.header:GetWidth()
    local nextEdge=a.layout.dockPitch*a.units+b.header.point[4]
    assert(math.abs(edge-nextEdge)<.00001,("%s %s gap %.2f"):format(a.layoutID,a.artworkMode,nextEdge-edge))
    assert(a.header:GetHeight()==b.header:GetHeight())
    if a.showArtwork and a.layout.family=="tartarus" then
        checkSampler(a,b)
        if a.wrapped and not b.layout.isThumb then
            local joint=assert(b.sculpture.joinedShoulder)
            local x=sample(b,0,1.21)
            assert(joint:IsShown() and math.abs(joint.texCoord[1]-x)<.00001,"broken crown groove")
        end
    elseif a.layout.mouse and a.wrapped then
        assert(a.headerPaper:IsShown() and b.headerPaper:IsShown())
        assert(not a.rightFlap:IsShown() and not b.leftFlap:IsShown())
        assert(not (a.sculpture[2] and a.sculpture[2]:IsShown()) and not (b.sculpture[1] and b.sculpture[1]:IsShown()))
        assert(a.headerPaper.texCoord[2]==b.headerPaper.texCoord[1],"mouse rail restarts")
        for _,name in ipairs({"headerPaper","carton","liner"}) do
            local l,r=a.sculpture[name] or a[name],b.sculpture[name] or b[name]
            local gap=a.units*a.layout.width+r.point[4]-(l.point[4]+l:GetWidth())
            assert(math.abs(gap)<.00001 and l:GetHeight()==r:GetHeight(),"mouse "..name.." gap")
        end
    end
end
local function piece(b,p)
    local k=b.key
    if k.sector then return k.sector.index+16 end
    if k.cut then return k.cut=="Shoulder" and 3 or 5 end
    local band=p.bandedKeys and b.band
    if k.fixedThumb then
        return assert(({THUMB=8,K20=10,K28=12,K29=band and 15 or 14,K30=14,K31=7})[k.id])
    end
    if k.w>1.6*k.h then return band and (band=="Strawberry" and 26 or 28) or 1 end
    return band and (band=="Strawberry" and 24 or 25) or 0
end
local keys,checks=0,0
local function check(v,p,mode)
    local sheet=H.ui.media..p.artwork.."Pieces.blp"
    assert(v.artworkMode==mode and v.rail:IsVisible()==(mode~="wrapped"))
    for i,k in ipairs(v.layout.keys) do
        local b=v.tiles[i]
        local cell=piece(b,p)
        local uv=b.cap.texCoord
        local die=H.pieceMasks[p.artwork][k.mirror and 32 or b.piece]
        assert(b.cap.tex==sheet and math.floor(math.min(uv[1],uv[2])*8)+8*math.floor(uv[3]*8)==cell,k.id)
        assert((uv[1]>uv[2])==(k.mirror==true))
        assert(not b.cap.mask and not b.pressedCap.mask)
        local shape=H.castFaces[p.artwork]
        if k.cut or k.sector or k.id=="K31" then shape=H.castFaces.Chocolate end
        assert(b.iconShape==(k.mirror and shape.reverse or shape))
        if k.sector then assert(b.stickSize>b:GetWidth() and b.cap:GetWidth()==b.stickSize) end
        H.setKeyDepressed(b,false)
        assert(b.cap:IsShown()==(mode=="keycaps" or k.extra==true and b.baked))
        local visible=mode=="outlined" or custom and (mode=="keycaps" or mode=="actions" and b.hasKeyContent)
        assert((b.slotRim and b.slotRim:IsShown() or false)==not not visible)
        if custom then
            assert(b.legend.outline=="THICKOUTLINE" and b.legend.textColor[1]==1 and b.legend.textColor[2]==0)
        end
        for n=1,2 do
            assert(b.cd.swipeTexture==b.actionMask.tex and b.lockout.swipeTexture==b.actionMask.tex)
            assert(b.rim.tex==H.ui.media..die.."Rims.blp" and b.rim.texCoord[3]==(n-1)/2)
            if custom and not b.baked then
                assert(b.slotRim.tex==b.rim.tex and b.slotRim.texCoord[1]==.625 and b.slotRim.texCoord[3]==(n-1)/2)
                assert(b.slotRim.tint[1]==0 and b.slotRim.tint[3]==0)
            end
            if mode=="outlined" then
                assert(b.faceMaskName==die..(n==1 and ".blp" or "Down.blp"))
                assert(b.icon:GetWidth()==(b.stickSize or b:GetWidth()))
            else
                assert(b.faceMaskName==b.iconShape.texture)
                assert(b.icon:GetWidth()==b.iconShape.span*b.keyExtent)
            end
            if n==1 then H.setKeyDepressed(b,true) end
        end
        assert(not b.cap:IsShown() and b.pressedCap:IsShown()==(mode=="keycaps" or b.baked))
        if not b.stickPlate then
            assert(b.pressedCap.tex==sheet and b.pressedCap.texCoord[3]==uv[3]+.5)
        end
        keys=keys+1
    end
end
local function tools(v)
    local candy,gear,lock=v.flavorButton,v.settingsButton,v.arrange
    assert(candy:IsVisible() and gear:IsVisible() and lock:IsVisible())
    assert(candy:GetWidth()==gear:GetWidth() and gear:GetWidth()==lock:GetWidth())
    assert(candy.point[2]==gear and gear.point[2]==lock)
    assert(candy.point[4]==gear.point[4] and gear.point[4]<0,"uneven title controls on "..v.layoutID)
end
local function exercise(id,variant)
    local extended=variant and (id=="ansi" or id=="right")
    local buttons=custom and {borderWidth=1,borderColor="000000",labelColor="FF0000",labelOutline=2,labelSize=125} or nil
    assert(H.openDB({layout=id,views={[id]={extendedKeys=extended}},barArtwork="unwrapped",wrapperAnimations=false,
        titleBars="always",buttonAppearance=buttons},{}))
    local g=H.viewSettings(id)
    if H.layouts[id].mouse then g.follow=true;g.extras=variant;g.mirror=variant end
    if H.layouts[id].compact then g.wheel=not variant end
    local child=H.addWidget(id)
    H.toggleWidgetLayer(g,child,2)
    local pos=H.editProfiles.placement(child,true)
    pos.dockTo,pos.dockSide=g.widgets[1].id,1
    for _,style in ipairs({"left","both","right","unwrapped","keycaps","outlined","actions"}) do
        local wrapped=style=="both" or style=="left" or style=="right"
        local mode=wrapped and "wrapped" or style
        H.db.barArtwork,H.db.wrapSide=mode,wrapped and style or "left"
        assert(H.apply())
        local a,b=view(g.widgets[1]),view(child)
        local thumb=g.thumb and view(g.thumb)
        for _,p in ipairs(H.ui.themeOrder) do
            H.selectTheme(p.id)
            joined(a,b)
            if thumb then joined(b,thumb);check(thumb,p,mode) end
            tools(thumb or b)
            check(a,p,mode);check(b,p,mode)
            checks=checks+1
        end
    end
    if g.thumb then
        H.db.barArtwork,H.db.wrapSide="wrapped","both"
        assert(H.apply())
        local a,b=view(g.widgets[1]),view(child)
        for _,status in ipairs({"detached","hidden","attached"}) do
            assert(H.setThumbMode(status))
            local attached=status=="attached"
            assert(a.wallThumb==attached and b.wallThumb==attached)
            for _,p in ipairs(H.ui.themeOrder) do
                H.selectTheme(p.id)
                checkSampler(a,b)
                if attached then checkSampler(b,view(g.thumb)) else tools(b) end
                if status~="hidden" then tools(view(g.thumb)) end
            end
        end
    end
end
for _,id in ipairs(H.layoutOrder) do
    exercise(id,false)
    if H.layouts[id].compact or id=="ansi" or id=="right" then exercise(id,true) end
end
for _,id in ipairs(H.mouseOrder) do exercise(id,false);exercise(id,true) end
print(("Verified %d snapped combinations and %d key poses across all flavors and artwork styles."):format(checks,keys*2))
