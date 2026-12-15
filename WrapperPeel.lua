local _,H=...
local media=H.ui.media
local layouts={ansi="Ansi",left="Left",right="Right",tartarus="Sampler"}
local coverEdition={ansi="Full",left="Half",right="Right",tartarus="Refill"}
local runs={}
local hudPeels=0
-- A UIParent child only receives updates while the player HUD is visible.
local driver=CreateFrame("Frame",nil,UIParent)
local started,pending,loadingScreen,waitForScreen
local settled=0
local frameCount,hold,duration=48,1.12,1.65
local startupHold=1.40
local withdrawTime=.81

local function edge(wrapped,torn)
    if wrapped then return "W" end
    return torn and "O" or "J"
end

function H.peelGeometry(v)
    local layout=layouts[v.moldID or v.layoutID]
    if layout and v.showArtwork and v.wrapped then
        return layout..edge(v.wrappedLeft,v.tornLeft)..edge(v.wrappedRight,v.tornRight)
    end
end

local function revealGeometry(v)
    if v.layout.isThumb and v.refillNeighbor then return end
    local layout=layouts[v.moldID or v.layoutID]
    if not layout then return end
    if v.paperHeader then return H.peelGeometry(v) end
    -- Bare key styles have no resting paper. Open the temporary full wrapper
    -- and carry its foil and chocolate cuffs away just as for an unwrapped bar.
    return layout..(v.joinLeft and "J" or "W")..(v.joinRight and "J" or "W")
end

function H.setFoilOpacity(v,alpha)
    local visible=(v.peeling or v.coveredRefill) and 0 or alpha
    v.rollLeft:SetAlpha(visible)
    v.rollBody:SetAlpha(visible)
    v.rollRight:SetAlpha(visible)
    local peel=v.peeling
    if peel and peel.alpha~=alpha then
        peel.alpha=alpha
        for i=1,peel.used do
            peel.strips[i]:SetAlpha(alpha)
            peel.strips[i].ink:SetAlpha(alpha)
        end
        peel.foil:SetAlpha(alpha)
    end
end

local function smoothTexture(texture)
    if texture.SetSnapToPixelGrid then
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
    end
end

-- The wrapper draws above the buttons. Its chocolate backing draws directly
-- on the deck below them, so casting, legends and cooldowns never travel.
local backingCells={ansi={0,0},left={.5,0},right={0,.5},tartarus={.5,.5}}

local function prepareBacking(v,p)
    local backing=v.breakBacking or {deck=v.deck,parts={}}
    v.breakBacking=backing
    local layout,u,palette=v.layout,v.units,H.ui.paletteFor(v.deck)
    local sampler=layout.family=="tartarus"
    local fullWidth=sampler and layout.atlasWidth or layout.width
    local maskPath=media.."Break"..(layout.hardware or sampler and "Sampler" or "Keyboard")
    local keepCaps=v.artworkMode=="keycaps"
    local moldPath=media..palette.bare..H.deviceArtFiles[v.moldID or v.layoutID]..(sampler and ".blp" or "")
    local path=keepCaps and (media..palette.artwork.."BreakBacking.blp") or moldPath
    if layout.hardware then
        moldPath=media..palette.artwork..layout.hardware..".blp"
        path=keepCaps and media..palette.artwork..layout.hardware.."Backing.blp" or moldPath
    end
    local cell=backingCells[v.moldID or v.layoutID]
    backing.owner,backing.flavor,backing.split,backing.units=p,palette.artwork,false,u
    local used=0
    local function section(x,width,atlasX)
        local l,r=atlasX/fullWidth,(atlasX+width)/fullWidth
        for side=1,2 do
            used=used+1
            local part=backing.parts[used]
            if not part then
                local face=v.deck:CreateTexture(nil,"ARTWORK",nil,-2)
                local mask=v.deck:CreateMaskTexture()
                mask:SetAllPoints(face)
                face:AddMaskTexture(mask)
                smoothTexture(face); smoothTexture(mask)
                part={face=face,mask=mask,side=side}
                if side==1 then
                    -- Draw the ordinary, unmasked mold under the paper from its first
                    -- frame. The cut pieces take its place only when the chocolate snaps.
                    part.intact=v.deck:CreateTexture(nil,"ARTWORK",nil,-1)
                    smoothTexture(part.intact)
                end
                backing.parts[used]=part
            end
            part.x,part.l,part.r=x*u,l,r
            local face,mask=part.face,part.mask
            face:SetTexture(path)
            if keepCaps and not layout.hardware then face:SetTexCoord(cell[1]+l*.5,cell[1]+r*.5,cell[2],cell[2]+.5)
            else face:SetTexCoord(l,r,0,1) end
            mask:SetTexture(maskPath..(side==1 and "Top" or "Bottom"),"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetTexCoord(l,r,0,1)
            if part.intact then
                part.intact:SetTexture(moldPath)
                part.intact:SetTexCoord(l,r,0,1)
                part.intact:SetSize(width*u,layout.height*u)
                part.intact:SetPoint("TOPLEFT",v.deck,"TOPLEFT",part.x,0)
                part.intact:Show()
            end
            face:SetSize(width*u,layout.height*u)
            face:SetPoint("TOPLEFT",v.deck,"TOPLEFT",part.x,0)
            face:SetAlpha(0)
            face:Show()
        end
    end
    if layout.atlasCut then
        section(0,layout.atlasCut,0)
        section(layout.atlasCut,layout.width-layout.atlasCut,layout.atlasCut+layout.atlasSkip)
    else
        section(0,layout.width,layout.atlasOffset or 0)
    end
    backing.used=used
    return backing
end

local function moveBacking(backing,p,split,travel,alpha)
    if not backing or backing.owner~=p then return end
    local u=backing.units
    for i=1,backing.used do
        local part=backing.parts[i]
        local top=part.side==1
        if part.intact and not backing.split then part.intact:Hide() end
        local dx=(top and -1 or 1)*u*(split*.12+travel*1.7)
        local dy=u*((top and .08 or -.16)*split-(top and .85 or 1.4)*travel)
        part.face:SetPoint("TOPLEFT",backing.deck,"TOPLEFT",part.x+dx,dy)
        part.face:SetAlpha(alpha)
    end
    backing.split=true
end

local function clearBacking(backing,p)
    if not backing or backing.owner~=p then return end
    for i=1,backing.used do
        local part=backing.parts[i]
        if part.intact then part.intact:Hide(); part.intact:SetTexture(nil) end
        part.face:Hide()
        part.face:SetTexture(nil)
        part.mask:SetTexture(nil)
    end
    backing.owner=nil
end

local function backingReady(backing,p)
    if not backing or backing.owner~=p then return true end
    for i=1,backing.used do
        local part=backing.parts[i]
        if part.intact and not part.intact:IsObjectLoaded() then return false end
        if not part.face:IsObjectLoaded() or part.mask.IsObjectLoaded and not part.mask:IsObjectLoaded() then return false end
    end
    return true
end

local function releaseThumb(p)
    local thumb=p.sheetThumb
    if thumb and thumb.coveredRefill==p then
        thumb.coveredRefill=nil
        H.setFoilOpacity(thumb,thumb.captionOpacity or 1)
    end
    p.sheetThumb=nil
end

local function samplerHeaderPose(v,p,depth)
    H.setSamplerHeaderSeal(p.stock or v,depth,p.flavor)
    -- A bare attached thumb is already part of the temporary extended stock.
    if p.thumbNeighbor and not (p.stock and p.stock.smoothRight) then
        H.setSamplerHeaderSeal(p.thumbNeighbor,depth,H.ui.paletteFor(p.thumbNeighbor.deck).artwork)
    end
end

local function finish(v)
    local peel=v.peeling
    if not peel then return end
    v.peeling=nil
    peel.run.views[v]=nil
    peel.run.printsDirty=true
    if not next(peel.run.views) then
        if peel.run.soundHandle then H.stopBarSound("tear",peel.run.soundHandle) end
        if peel.run.breakHandle then H.stopBarSound("fracture",peel.run.breakHandle) end
        runs[peel.run]=nil
    end
    clearBacking(peel.backing,peel)
    clearBacking(peel.thumbBacking,peel)
    peel.frame:Hide()
    if peel.lid then
        samplerHeaderPose(v,peel,0)
        releaseThumb(peel)
        for _,edge in ipairs(peel.edges) do edge:Hide(); edge:SetTexture(nil) end
        peel.lid:Hide(); peel.lid:SetTexture(nil)
        peel.samplerPrint.ink:Hide(); peel.samplerPrint.ink:SetTexture(nil)
        for _,tex in ipairs(peel.wings) do tex:Hide(); tex:SetTexture(nil) end
        for _,tex in ipairs(peel.caps) do tex:Hide() end
    end
    if peel.stock then
        H.releaseUnwrapCaption(v)
        for _,texture in ipairs(peel.stock.textures) do texture:Hide() end
        if peel.stock.caption then peel.stock.caption:Hide() end
    end
    for original,copy in pairs(peel.stamps) do
        original:SetAlpha(copy:GetAlpha())
        copy:Hide()
        copy:SetTexture(nil)
    end
    peel.foil:SetTexture(nil)
    for _,strip in ipairs(peel.strips) do
        strip:Hide()
        strip:SetTexture(nil)
        strip.ink:Hide()
        strip.ink:SetTexture(nil)
    end
    H.setFoilOpacity(v,v.captionOpacity or 1)
    if not v.isSettingsPreview then
        hudPeels=hudPeels-1
        if hudPeels==0 and not pending then H.setHUDPeeling(false) end
    end
end

function H.finishWrapperPeels()
    pending=nil
    for run in pairs(runs) do
        for v in pairs(run.views) do finish(v) end
    end
    H.setHUDPeeling(false)
    driver:SetScript("OnUpdate",nil)
end

function H.setWrapperAnimations(enabled)
    H.db.wrapperAnimations=enabled
    if not enabled then
        H.finishWrapperPeels()
        H.stopBarSound("tear")
    end
end

function H.clearWrapperPeel(v)
    finish(v)
    v.peelFlavor=nil
end

local function blocked(v,appearanceEdit)
    return (not H.db.wrapperAnimations and appearanceEdit~="replay") or InCombatLockdown()
        or (not appearanceEdit and not (v and v.isSettingsPreview) and (H.arranging or H.editMode.active))
end

local function valid(v)
    local p=v.peeling
    return v.root:IsVisible() and not blocked(v,p.appearanceEdit) and p.bar==v.settings and p.geometry==revealGeometry(v) and p.removing==(not v.paperHeader)
        and p.layout==v.layout and p.artworkMode==v.artworkMode
        and p.leftBar==v.leftBar and p.rightBar==v.rightBar and p.thumbNeighbor==v.thumbNeighbor
        and p.flavor==H.ui.paletteFor(v.deck).artwork
end

-- Draw the visible pieces directly from the full-resolution print. Each piece
-- samples exactly its location on the sheet, keeping the lettering stationary
-- as the foil uncovers it. All pieces share one texture file.
local function drawInk(peel,strip,left,top,right,bottom,width,height,box)
    local x1,y1=math.max(left,box[1]),math.max(top,box[2])
    local x2,y2=math.min(right,box[3]),math.min(bottom,box[4])
    local ink=strip.ink
    if x1>=x2 or y1>=y2 then ink:Hide(); return end
    local w,h=box[3]-box[1],box[4]-box[2]
    ink:SetPoint("TOPLEFT",peel.frame,"TOPLEFT",x1*width,-y1*height)
    ink:SetSize((x2-x1)*width,(y2-y1)*height)
    local u1,u2,v1,v2=(x1-box[1])/w,(x2-box[1])/w,(y1-box[2])/h,(y2-box[2])/h
    local uv=peel.inkUV
    if uv then
        local du,dv=uv[2]-uv[1],uv[4]-uv[3]
        u1,u2,v1,v2=uv[1]+du*u1,uv[1]+du*u2,uv[3]+dv*v1,uv[3]+dv*v2
    end
    ink:SetTexCoord(u1,u2,v1,v2)
    ink:Show()
    peel.visibleInk=ink
end

local function drawPaper(peel,index)
    local shape=H.peelPaper[peel.geometry]
    local bounds=shape[index+1]
    if bounds==peel.bounds then return end
    peel.bounds=bounds
    local width,height=peel.frame:GetWidth(),peel.frame:GetHeight()
    -- The English plates have individual transparent margins. Localized plates
    -- are composed edge to edge inside the common printable rectangle.
    local inkBox=peel.inkBox or (not peel.inkUV and shape.flavorInk and shape.flavorInk[peel.flavor]) or shape.ink
    local count=#bounds/4
    peel.visibleInk=nil
    for i=1,count do
        local offset=(i-1)*4+1
        local left,top,right,bottom=bounds:byte(offset,offset+3)
        left,right=left/shape.width,right/shape.width
        top,bottom=top/shape.height,bottom/shape.height
        local strip=peel.strips[i]
        if not strip then
            strip=peel.frame:CreateTexture(nil,"ARTWORK")
            smoothTexture(strip)
            strip.ink=peel.frame:CreateTexture(nil,"ARTWORK",nil,1)
            smoothTexture(strip.ink)
            peel.strips[i]=strip
        end
        if i>peel.used then
            strip:SetTexture(peel.printPath)
            strip.ink:SetTexture(peel.inkPath)
            strip.ink:SetAlpha(peel.alpha or 1)
            strip:SetAlpha(peel.alpha or 1)
            strip:Show()
        end
        strip:SetPoint("TOPLEFT",peel.frame,"TOPLEFT",left*width,-top*height)
        strip:SetSize((right-left)*width,(bottom-top)*height)
        strip:SetTexCoord(peel.paperU+.5*left,peel.paperU+.5*right,peel.paperV+.5*top,peel.paperV+.5*bottom)
        drawInk(peel,strip,left,top,right,bottom,width,height,inkBox)
    end
    for i=count+1,peel.used do
        peel.strips[i]:Hide()
        peel.strips[i].ink:Hide()
    end
    peel.used=count
end

-- The paper, printed illustration and foil body span the entire group in
-- one frame. Clip only the narrow torn margins, outside the continuous print.
local function poseSampler(v,index)
    local p=v.peeling
    local t=index/(frameCount-1)
    local travel=t*t*(3-2*t)
    -- The highest baked foil lies about .30 key units above the playable
    -- deck. Start the tear in intact paper and finish at the usual coil.
    local overlap=.36
    local front=(v.layout.height+overlap)*travel-overlap
    samplerHeaderPose(v,p,math.max(0,1-H.wrapperHeaderHeight-front))
    if p.sheetLeader and p.sheetLeader~=v then
        p.lid:Hide(); p.samplerPrint.ink:Hide(); p.foil:Hide(); p.visibleInk=nil
        for i=1,2 do p.wings[i]:Hide(); p.caps[i]:Hide(); p.edges[i]:Hide() end
        return
    end
    local y=math.max(0,front)/v.layout.height
    local width,height=p.frame:GetWidth(),p.frame:GetHeight()
    local first=p.firstEdge or p.geometry:sub(-2,-2)
    local last=p.lastEdge or p.geometry:sub(-1)
    local inset=.48*v.units
    local left=first=="O" and inset or 0
    local right=last=="O" and width-inset or width
    p.lid:SetShown(index<frameCount-1)
    if p.lid:IsShown() then
        p.lid:SetPoint("TOPLEFT",p.frame,"TOPLEFT",left,-height*y)
        p.lid:SetSize(right-left,height*(1-y))
        p.lid:SetTexCoord(left/width,right/width,y,1)
    end
    for i,piece in ipairs(p.edges) do
        local endRight=i==2
        local torn=(endRight and last or first)=="O"
        piece:SetShown(torn and index<frameCount-1)
        if piece:IsShown() then
            local start=endRight and right or 0
            piece:SetPoint("TOPLEFT",p.frame,"TOPLEFT",start,-height*y)
            piece:SetSize(inset,height*(1-y))
            piece:SetTexCoord(start/width,(start+inset)/width,y,1)
        end
    end
    p.visibleInk=nil
    if p.inkBox then drawInk(p,p.samplerPrint,left/width,y,right/width,1,width,height,p.inkBox)
    else p.samplerPrint.ink:Hide() end
    for i,wing in ipairs(p.wings) do
        local right=i==2
        local wrapped=(right and last or first)=="W"
        wing:SetShown(wrapped and index<frameCount-1)
        if wrapped and index<frameCount-1 then
            local extra=H.samplerCuff*v.units
            wing:SetPoint("TOPLEFT",p.frame,"TOPLEFT",right and width or -extra,-height*y)
            wing:SetSize(extra,height*(1-y))
            wing:SetTexCoord(right and .5 or 0,right and 1 or .5,.5+y*.5,1)
        end
    end
    local curl=math.min(1,t*9)
    p.foil:SetShown(curl>.001)
    local start=H.samplerLip(first,false,y)*v.units
    local stop=width-H.samplerLip(last,true,y)*v.units
    local d=.50*curl*v.units
    local rollTop=(-front+.16*curl)*v.units
    for i,cap in ipairs(p.caps) do
        local right=i==2
        local kind=right and last or first
        cap:SetShown(curl>.001 and kind~="J")
        if cap:IsShown() then
            cap:SetPoint("TOPLEFT",p.frame,"TOPLEFT",right and stop-d or start,rollTop)
            cap:SetSize(d,.58*curl*v.units)
            local row=kind=="O" and .5 or 0
            cap:SetTexCoord(right and .875 or 0,right and 1 or .125,row,row+.5)
            if right then stop=stop-d else start=start+d end
        end
    end
    if curl>.001 then
        p.foil:SetPoint("TOPLEFT",p.frame,"TOPLEFT",start,rollTop)
        p.foil:SetSize(stop-start,.58*curl*v.units)
        p.foil:SetTexCoord(.125,.875,0,.5)
    end
end

-- Choose an illustrated sheet by its physical printable area, including the
-- attached thumb. The texture storage size can have a different aspect ratio.
local function joinedEdition(aspect,wholeRow)
    if not wholeRow and aspect>=5 then return "Banner",1636/296 end
    if aspect>=3.45 then return wholeRow and "Panorama" or "Wide",1224/296 end
    return "Full",812/296
end

-- A clipped subtree is drawn at the clip frame's level. Put the clip and
-- its artwork above the key faces, cooldowns, labels and feedback together.
local function setSheetLevel(v,level)
    local regions=v.peelRegions
    regions.clip:SetFrameLevel(level)
    regions.frame:SetFrameLevel(level)
    local stock=v.peeling and v.peeling.stock
    if stock and stock.titleGroup then stock.titleGroup:SetFrameLevel(level) end
end

local function rowSheetLevel(member)
    while member.leftBar do member=member.leftBar end
    local level=member.deck:GetFrameLevel()
    while member do
        level=math.max(level,member.deck:GetFrameLevel())
        if member.thumbNeighbor then level=math.max(level,member.thumbNeighbor.deck:GetFrameLevel()) end
        member=member.rightBar
    end
    -- The highest key overlay is eight levels above its deck.
    return level+12
end

local function samplerSheet(first,last,count,level)
    local thumb=last.thumbNeighbor
    local owner=first.peeling
    local lastPeel=last.peeling
    if thumb and lastPeel.thumbBacking and lastPeel.thumbBacking.flavor~=H.ui.paletteFor(thumb.deck).artwork then
        lastPeel.thumbBacking=prepareBacking(thumb,lastPeel)
    end
    local left=owner.geometry:sub(-2,-2)
    local right=last.peeling.geometry:sub(-1)
    if thumb then
        right=(thumb.wrappedRight or owner.removing and not thumb.paperHeader) and "W" or "O"
    end
    local width=count*first.layout.width+(thumb and thumb.layout.width or 0)
    local member=first
    repeat
        local p=member.peeling
        p.groupFirst,p.groupLast=count>1 and first or nil,count>1 and last or nil
        p.sheetLeader,p.sheetCount=first,count
        if member~=first then
            releaseThumb(p)
            poseSampler(member,p.index)
        end
        member=member~=last and member.rightBar or nil
    until not member
    if owner.sheetThumb and owner.sheetThumb~=thumb then releaseThumb(owner) end
    owner.sheetThumb=thumb
    owner.thumbFlavor=thumb and H.ui.paletteFor(thumb.deck).artwork
    if thumb then thumb.coveredRefill=owner; H.setFoilOpacity(thumb,thumb.captionOpacity or 1) end
    setSheetLevel(first,level)
    owner.frame:SetSize(width*first.units,first.layout.height*first.units)
    owner.firstEdge,owner.lastEdge=left,right
    local looseThumb=first.layout.isThumb
    local compactSingle=count==1 and not thumb and (first.layout.atlasCut~=nil or first.layout.hardware~=nil)
    local full=count>1 or thumb or looseThumb or compactSingle
    local printedStock=full or H.localizedBrands
    local path=media..owner.flavor..(printedStock and "SamplerStock.blp" or "SamplerLid.blp")
    owner.lid:SetTexture(path)
    for i,piece in ipairs(owner.edges) do
        piece:SetTexture(path)
        local mask=owner.edgeMasks[i]
        local margin=.48/H.refill.width
        mask:ClearAllPoints()
        mask:SetPoint(i==1 and "TOPLEFT" or "TOPRIGHT",owner.frame,i==1 and "TOPLEFT" or "TOPRIGHT",0,0)
        mask:SetSize(.48*first.units,owner.frame:GetHeight())
        mask:SetTexCoord(i==1 and 0 or 1-margin,i==1 and margin or 1,0,1)
    end
    local maskEnds=(left=="O" and "Left" or "")..(right=="O" and "Right" or "")
    if maskEnds~="" then
        for _,mask in ipairs(owner.edgeMasks) do
            mask:SetTexture(media.."SamplerTear"..maskEnds..".blp","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        end
    end
    owner.inkBox=nil
    if printedStock then
        local aspect=width/first.layout.height
        local leftLimit=left=="O" and .48/width or .03
        local rightLimit=right=="O" and 1-.48/width or .97
        local available=math.min(.90,rightLimit-leftLimit)*aspect
        local wholeRow=not first.leftBar and not last.rightBar and (not thumb or owner.thumbFlavor==owner.flavor)
        local edition,printAspect=joinedEdition(available/.83,wholeRow)
        if compactSingle or not full then edition,printAspect="Refill",1.5
        elseif looseThumb then edition,printAspect="Thumb",.60
        elseif count==1 and not wholeRow then edition,printAspect="Kit",2.10 end
        local h=math.min(.83,available/printAspect)
        local w=h*printAspect/aspect
        local center=(leftLimit+rightLimit)/2
        owner.inkBox={center-w/2,.52-h/2,center+w/2,.52+h/2}
        owner.inkPath,owner.inkUV=H.brandPrint(owner.flavor,edition)
        owner.samplerPrint.ink:SetTexture(owner.inkPath)
    else
        owner.samplerPrint.ink:SetTexture(nil)
    end
    poseSampler(first,owner.index)
end

-- Coordinates are in sheet widths. Neighboring decks overlap at the staggered
-- keys. Using the snap pitch keeps both halves of every printed line aligned.
local function setPrint(v,first,last,offset,box,edition,level,count)
    local p=v.peeling
    -- Staggered decks overlap by a texel. Keep their paper in physical order
    -- even at a change of flavor or when a neighbor starts a different peel.
    setSheetLevel(v,level)
    local path,uv=H.brandPrint(p.flavor,edition or coverEdition[v.moldID or v.layoutID])
    if p.groupFirst==first and p.groupLast==last and p.inkOffset==offset and p.sheetCount==count and p.inkPath==path and p.inkUV==uv then return end
    p.sheetCount=count
    p.groupFirst,p.groupLast,p.inkOffset=first,last,offset
    p.inkBox=box and {box[1]-offset,box[2],box[3]-offset,box[4]} or nil
    p.inkPath,p.inkUV=path,uv
    for i=1,p.used do
        p.strips[i].ink:SetTexture(p.inkPath)
    end
    p.bounds=nil
    drawPaper(p,p.index)
    H.setFoilOpacity(v,v.captionOpacity or 1)
end

local function keyboardSheet(first,last,count,level)
    if count==1 then
        setPrint(first,nil,nil,nil,nil,nil,level,1)
        return
    end
    local pitch=first.layout.dockPitch/first.layout.wrapWidth
    local ink=H.peelPaper[layouts[first.moldID or first.layoutID].."JJ"].ink
    local left,right=ink[1],(count-1)*pitch+ink[3]
    -- Fit the artwork between the title tear and bottom fold of this stretch.
    local frame=first.peeling.frame
    local available=(right-left)*frame:GetWidth()/frame:GetHeight()
    local maxHeight=.78
    local wholeRow=not first.leftBar and not last.rightBar
    local edition,aspect=joinedEdition(available/maxHeight,wholeRow)
    local height=math.min(maxHeight,available/aspect)
    local width=height*aspect*frame:GetHeight()/frame:GetWidth()
    local center=(left+right)/2
    local box={center-width/2,.52-height/2,center+width/2,.52+height/2}
    local member=first
    for i=0,count-1 do
        setPrint(member,first,last,i*pitch,box,edition,level+i,count)
        member=member.rightBar
    end
end

local function layoutPrints(run)
    if not run.printsDirty then return end
    run.printsDirty=nil
    local visited={}
    for v in pairs(run.views) do
        local head=v
        while head.leftBar do head=head.leftBar end
        if not visited[head] then
            visited[head]=true
            local member,level=head,rowSheetLevel(head)
            while member do
                local last,count=member,1
                local peel=member.peeling
                if peel and peel.run==run then
                    while last.rightBar do
                        local nextPeel=last.rightBar.peeling
                        if not nextPeel or nextPeel.run~=run or nextPeel.flavor~=peel.flavor
                            or nextPeel.removing~=peel.removing then break end
                        last,count=last.rightBar,count+1
                    end
                    if peel.lid then samplerSheet(member,last,count,level)
                    else keyboardSheet(member,last,count,level) end
                end
                member,level=last.rightBar,level+count
            end
        end
    end
end

local function pose(v,index)
    local peel=v.peeling
    if peel.index==index then return end
    peel.index=index
    if peel.lid then
        poseSampler(v,index)
        return
    end
    local x,y=index%8,math.floor(index/8)
    local insetU=1/(v.layoutID=="ansi" and 2048 or 1024)
    local insetV=1/1024
    local l,r=x/8+insetU,(x+1)/8-insetU
    local t,b=y/8+insetV,(y+1)/8-insetV
    drawPaper(peel,index)
    peel.foil:SetTexCoord(l,r,t,b)
    -- An exposed end snapped to a bare neighbor still lands at the shared mold
    -- seam. Ease only the loose coil to that position during its final turn.
    if peel.fitScale then
        local f=math.min(1,math.max(0,((index/(frameCount-1))^.86-.84)/.10))
        local mix=f*f*(3-2*f)
        peel.foil:ClearAllPoints()
        peel.foil:SetPoint("TOPLEFT",peel.frame,"TOPLEFT",peel.fitOffset*mix,0)
        peel.foil:SetSize(peel.frame:GetWidth()*(1+(peel.fitScale-1)*mix),peel.frame:GetHeight())
    end
end

local function sealReady(art)
    if art.headerSealed then
        for _,seal in pairs(art.sealParts) do
            if seal:IsShown() and not seal:IsObjectLoaded() then return false end
        end
    end
    return true
end

local function loaded(v)
    local p=v.peeling
    if not backingReady(p.backing,p) or not backingReady(p.thumbBacking,p) then return false end
    if p.stock then
        for _,region in ipairs(p.stock.textures) do
            if region:IsShown() and not region:IsObjectLoaded() then return false end
        end
        if p.stock.wrappedLeft and p.stock.leftMask.IsObjectLoaded and not p.stock.leftMask:IsObjectLoaded() then return false end
        if p.stock.wrappedRight and p.stock.rightMask.IsObjectLoaded and not p.stock.rightMask:IsObjectLoaded() then return false end
    end
    if p.lid then
        if not sealReady(p.stock or v)
            or (p.thumbNeighbor and not sealReady(p.thumbNeighbor)) then return false end
        if p.sheetLeader and p.sheetLeader.peeling~=p then return true end
        for i,piece in ipairs(p.edges) do
            local mask=p.edgeMasks[i]
            if piece:IsShown() and (not piece:IsObjectLoaded() or mask.IsObjectLoaded and not mask:IsObjectLoaded()) then return false end
        end
        for _,wing in ipairs(p.wings) do if wing:IsShown() and not wing:IsObjectLoaded() then return false end end
    end
    return (not p.visibleInk or p.visibleInk:IsObjectLoaded()) and (p.lid or p.strips[1]):IsObjectLoaded() and p.foil:IsObjectLoaded()
end

-- Open the scored seams on the break sound, then fade the loose pieces
-- as each travels outward perpendicular to its edge.
local function withdraw(v,elapsed)
    local p=v.peeling
    local stock=p.stock
    H.releaseUnwrapCaption(v)
    local split=math.min(elapsed/.14,1)
    split=1-(1-split)^3
    local gap=split*.26*v.units
    local pull=math.min(1,math.max(0,(elapsed-.16)/(withdrawTime-.16)))
    local travel=pull*(.45+.55*pull)
    local outward=gap+2.25*v.units*travel
    stock.leftAnchor:SetPoint("TOPLEFT",v.deck,"TOPLEFT",-outward,0)
    stock.rightAnchor:SetPoint("TOPLEFT",v.deck,"TOPLEFT",outward,0)
    stock.deck:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,outward)
    local down=gap+travel*(p.frame:GetHeight()+v.units*.3)
    p.frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,(p.lid and 0 or H.wrapperHeaderHeight*v.units)-down)
    local alpha=1-pull*pull*(3-2*pull)
    p.frame:SetAlpha(alpha)
    moveBacking(p.backing,p,split,travel,alpha)
    moveBacking(p.thumbBacking,p,split,travel,alpha)
end

local function step(run,delta)
    layoutPrints(run)
    if not run.ready then
        -- Joined bars in the same reveal wait for the slowest atlas.
        run.wait=run.wait+delta
        local waiting=false
        for v in pairs(run.views) do
            if not valid(v) then finish(v)
            elseif not loaded(v) then
                if run.wait<5 then waiting=true
                else
                    H.debug:Append("Wrapper peel artwork did not load: "..v.peeling.flavor.." / "..v.peeling.geometry,"HUD")
                    finish(v)
                end
            end
        end
        run.ready=not waiting
        return -- present the fully loaded, closed wrapper before starting its clock
    end
    run.elapsed=run.elapsed+delta
    local motion=run.elapsed-(run.hold or hold)
    local index=math.max(0,math.floor(motion/duration*frameCount))
    for v in pairs(run.views) do
        if not valid(v) then
            finish(v)
        elseif index<frameCount then
            pose(v,index)
        elseif v.peeling.removing and motion<duration+withdrawTime then
            pose(v,frameCount-1)
            if not run.fractured then
                run.fractured=true
                run.breakHandle=H.playBarSound("fracture")
            end
            withdraw(v,motion-duration)
        else
            finish(v)
        end
    end
    if index>0 and next(run.views) and not run.heard then
        run.heard=true
        run.soundHandle=H.playBarSound("tear")
    end
end

local function advance(_,delta)
    -- Count displayed frames. One login hitch must not use up the whole peel.
    for run in pairs(runs) do step(run,math.min(delta,.10)) end
    if not next(runs) then driver:SetScript("OnUpdate",nil) end
end

local function createRegions(v)
    -- The bare deck can crop its temporary wrapper at the first row.
    -- Wrapped decks keep their upper strip throughout the peel.
    local clip=CreateFrame("Frame",nil,v.deck)
    clip:EnableMouse(false)
    clip:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT")
    local frame=CreateFrame("Frame",nil,clip)
    frame:EnableMouse(false)
    local foil=frame:CreateTexture(nil,"OVERLAY")
    foil:SetAllPoints(frame)
    smoothTexture(foil)
    local copies={}
    for _,original in ipairs({v.leftStamp,v.rightStamp}) do
        local copy=frame:CreateTexture(nil,"OVERLAY",nil,1)
        copy:SetAllPoints(original)
        copy:Hide()
        copies[original]=copy
    end
    return {frame=frame,clip=clip,strips={},foil=foil,copies=copies}
end

-- A neighbor changing flavor can expose or suppress the shared end stamp
-- midway through this bar's peel. Keep the stationary printed cuff in sync.
local function syncStamps(v)
    local p=v.peeling
    for original,copy in pairs(v.peelRegions.copies) do
        if original:IsShown() and not p.stamps[original] then
            p.stamps[original]=copy
            copy:SetTexture(media..H.brandStamp(p.flavor))
            copy:SetAlpha(original:GetAlpha())
            original:SetAlpha(0)
            copy:Show()
        elseif not original:IsShown() and p.stamps[original] then
            p.stamps[original]=nil
            original:SetAlpha(copy:GetAlpha())
            copy:Hide()
            copy:SetTexture(nil)
        end
    end
end

local function begin(v,geometry,run,appearanceEdit)
    local r=v.peelRegions or createRegions(v)
    v.peelRegions=r
    local frame,foil=r.frame,r.foil
    -- The released side cuff can travel 2.51 key widths past its outer edge.
    r.clip:SetPoint("TOPLEFT",v.deck,"TOPLEFT",-(H.samplerCuff+3)*v.units,0)
    r.clip:SetClipsChildren(not v.paperHeader and v.titleGroup and not v.titleGroup:IsShown() or false)
    local level=rowSheetLevel(v)
    setSheetLevel(v,level)
    frame:SetAlpha(1)
    frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,H.wrapperHeaderHeight*v.units)
    frame:SetSize(v.layout.wrapWidth*v.units,(v.layout.height+H.wrapperHeaderHeight+.47)*v.units)
    foil:ClearAllPoints()
    foil:SetAllPoints(frame)
    local flavor=H.ui.paletteFor(v.deck).artwork
    local sampler=geometry:sub(1,7)=="Sampler"
    local printPath
    if sampler then
        frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,0)
        frame:SetSize(v.layout.width*v.units,v.layout.height*v.units)
        if not r.lid then
            r.lid=frame:CreateTexture(nil,"ARTWORK")
            r.samplerPrint={ink=frame:CreateTexture(nil,"ARTWORK",nil,1)}
            smoothTexture(r.lid); smoothTexture(r.samplerPrint.ink)
            r.wings={}; r.caps={}; r.edges={}; r.edgeMasks={}
            for i=1,2 do
                local piece=frame:CreateTexture(nil,"ARTWORK")
                local mask=frame:CreateMaskTexture()
                piece:AddMaskTexture(mask)
                smoothTexture(piece)
                r.edges[i],r.edgeMasks[i]=piece,mask
                r.wings[i]=frame:CreateTexture(nil,"ARTWORK")
                r.caps[i]=frame:CreateTexture(nil,"OVERLAY")
                r.caps[i]:SetTexture(media.."FoilRollEnds")
                smoothTexture(r.wings[i]); smoothTexture(r.caps[i])
            end
        end
        for _,wing in ipairs(r.wings) do wing:SetTexture(media..flavor.."SamplerEnds.blp") end
        r.lid:SetTexture(media..flavor..(H.localizedBrands and "SamplerStock.blp" or "SamplerLid.blp"))
        foil:ClearAllPoints()
        foil:SetTexture(media.."FoilRollEnds")
        foil:SetTexCoord(.125,.875,0,.5)
    else
        printPath=media..flavor.."PeelStock"..layouts[v.moldID or v.layoutID]..".tga"
        foil:SetTexture(media.."PeelFoil"..geometry..".blp")
    end
    foil:Show()
    local inkPath,inkUV=H.brandPrint(flavor,coverEdition[v.moldID or v.layoutID])
    v.peeling={run=run,frame=frame,stamps={},strips=r.strips,used=0,printPath=printPath,foil=foil,
        edges=sampler and r.edges,edgeMasks=sampler and r.edgeMasks,wings=sampler and r.wings,caps=sampler and r.caps,
        lid=sampler and r.lid or nil,samplerPrint=sampler and r.samplerPrint or nil,
        paperU=geometry:sub(-2,-2)=="J" and .5 or 0,paperV=geometry:sub(-1)=="J" and .5 or 0,
        inkPath=inkPath,inkUV=inkUV,
        geometry=geometry,removing=not v.paperHeader,layout=v.layout,appearanceEdit=appearanceEdit,
        bar=v.settings,flavor=flavor,artworkMode=v.artworkMode,leftBar=v.leftBar,rightBar=v.rightBar,thumbNeighbor=v.thumbNeighbor}
    if v.peeling.removing then
        H.prepareUnwrapStock(v,v.peeling)
        if not v.showArtwork then
            v.peeling.backing=prepareBacking(v,v.peeling)
            if v.thumbNeighbor then v.peeling.thumbBacking=prepareBacking(v.thumbNeighbor,v.peeling) end
        end
    end
    if not sampler then
        local originalLeft,originalRight=H.foilSpan(v,true)
        local actualLeft,actualRight=H.foilSpan(v,false)
        if not v.peeling.removing and (originalLeft~=actualLeft or originalRight~=actualRight) then
            local scale=(actualRight-actualLeft)/(originalRight-originalLeft)
            v.peeling.fitScale=scale
            v.peeling.fitOffset=(actualLeft-scale*originalLeft)*v.units
        end
    end
    syncStamps(v)
    run.printsDirty=true
    run.views[v]=true
    runs[run]=true
    frame:Show()
    pose(v,0)
    if sampler then samplerSheet(v,v,1,level) end
    if not v.isSettingsPreview then
        hudPeels=hudPeels+1
        H.setHUDPeeling(true)
    end
    H.setFoilOpacity(v,v.captionOpacity or 1)
end

function H.setPeelLoadingScreen(active)
    loadingScreen=active
end

local function prepare(_,delta)
    if blocked() then H.finishWrapperPeels(); return end
    if loadingScreen or (waitForScreen and loadingScreen==nil) then return end
    -- A UI-only reload can omit the loading-screen events. Let the world-entry
    -- layout callbacks settle over visible frames before sampling the joined bars.
    settled=settled+math.min(delta,.05)
    if settled<(loadingScreen==false and .05 or .30) then return end
    local run={views={},elapsed=0,wait=0,hold=startupHold}
    for _,v in ipairs(pending) do
        -- A manual replay may already have claimed this bar during login.
        if v.root:IsVisible() and not v.peeling then
            local geometry=revealGeometry(v)
            if geometry then begin(v,geometry,run) end
        end
    end
    layoutPrints(run)
    pending=nil
    H.setHUDPeeling(hudPeels>0)
    driver:SetScript("OnUpdate",next(runs) and advance or nil)
end

function H.playStartupPeels(views,initialLogin)
    if started then return end
    started=true
    if not H.db.enabled or blocked() then return end
    waitForScreen=initialLogin and (not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid("LOADING_SCREEN_DISABLED"))
    pending=views
    for _,v in ipairs(views) do
        if v.root:IsShown() and revealGeometry(v) then H.setHUDPeeling(true); break end
    end
    driver:SetScript("OnUpdate",prepare)
end

-- HUD and preview repaints caused by the same edit arrive before the next
-- driver tick. Present them together once their textures have streamed in.
local function changeRun()
    for run in pairs(runs) do
        if not run.manual and not run.hold and run.wait==0 then return run end
    end
    return {views={},elapsed=0,wait=0}
end

-- An appearance edit replays its matching neighbors so they can open the
-- shared cover together. Other flavors keep their own playback position.
local function extendPeel(view,side,peel)
    local member=view[side]
    while member and member.root:IsVisible() and not blocked(member,peel.appearanceEdit)
        and (not member.paperHeader)==peel.removing and H.ui.paletteFor(member.deck).artwork==peel.flavor do
        local geometry=revealGeometry(member)
        if not geometry then break end
        if not peel.run.views[member] then
            finish(member)
            begin(member,geometry,peel.run,peel.appearanceEdit)
        end
        member=member[side]
    end
end

function H.syncSnappedPeels()
    for run in pairs(runs) do
        if run.extend then
            for view in pairs(run.extend) do
                local peel=view.peeling
                if peel and peel.run==run then
                    extendPeel(view,"leftBar",peel)
                    extendPeel(view,"rightBar",peel)
                end
            end
            run.extend=nil
        end
    end
    for run in pairs(runs) do layoutPrints(run) end
end

function H.replayWrapperPeels(preview,views)
    if not preview.root:IsVisible() or loadingScreen or blocked(preview,"replay") then return end
    -- Use one clock and one set of sounds, even when the HUD has several flavors.
    local run={views={},elapsed=0,wait=0,manual=true}
    local function restart(view)
        local geometry=revealGeometry(view)
        if not geometry then return end -- Attached thumbs are covered by their refill.
        finish(view)
        begin(view,geometry,run,"replay")
    end
    restart(preview)
    for _,view in ipairs(views) do
        if view.root:IsVisible() and (not preview.settings or view.settings==preview.settings) then
            restart(view)
            if preview.settings and view.peeling then
                extendPeel(view,"leftBar",view.peeling)
                extendPeel(view,"rightBar",view.peeling)
            end
        end
    end
    layoutPrints(run)
    if not pending then driver:SetScript("OnUpdate",advance) end
end

function H.refreshWrapperPeel(v,appearanceEdit)
    if v.peeling then
        local p=v.peeling
        if valid(v) then
            syncStamps(v)
            if p.sheetThumb and p.thumbFlavor~=H.ui.paletteFor(p.sheetThumb.deck).artwork then p.run.printsDirty=true end
        else finish(v) end
    end
    if not v.root:IsShown() or (v.isSettingsPreview and not v.root:IsVisible()) then
        H.clearWrapperPeel(v)
        return
    end
    local flavor=H.ui.paletteFor(v.deck).artwork
    local geometry=revealGeometry(v)
    local sameBar=v.peelFlavor and v.peelBar==v.settings and v.peelLayout==v.layoutID
    local artworkChanged=sameBar and v.peelArtwork~=v.artworkMode
    if artworkChanged and not appearanceEdit then appearanceEdit="style" end
    local changed=v.peelFlavor~=flavor or v.peelWrapped~=v.wrapped or artworkChanged
        or (v.wrapped and v.peelSide~=v.side)
    v.peelBar,v.peelLayout,v.peelFlavor=v.settings,v.layoutID,flavor
    v.peelWrapped,v.peelSide,v.peelArtwork=v.wrapped,v.side,v.artworkMode
    if (appearanceEdit=="device" or sameBar and changed) and geometry and (started or v.isSettingsPreview)
        and not pending and not loadingScreen and not blocked(v,appearanceEdit) and v.root:IsVisible() then
        finish(v)
        local run=changeRun()
        begin(v,geometry,run,appearanceEdit)
        if v.leftBar or v.rightBar then
            run.extend=run.extend or {}
            run.extend[v]=true
        end
        driver:SetScript("OnUpdate",advance)
    end
end
