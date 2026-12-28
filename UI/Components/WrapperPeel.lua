local _,H=...
local media=H.ui.media
local layouts={ansi="Ansi",left="Left",tartarus="Sampler"}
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
local bitePause,biteWindup=.19,.066

function H.hasPaperAnimation() return hudPeels>0 or pending~=nil end

-- The camera sees the rounded back on the left and the spiral on the
-- right. Wrap choices change the span, never the viewing direction.
function H.setFoilTip(texture,right)
    if right then texture:SetTexCoord(.875,1,0,.5)
    else texture:SetTexCoord(0,.125,.5,1) end
end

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
    -- Every physical outside edge starts sealed. Joints between snapped
    -- bars are always internal, even across a change of flavor.
    return layout..(v.joinLeft and "J" or "W")..(v.joinRight and "J" or "W")
end

function H.setFoilOpacity(v,alpha)
    local reveal=v.peeling or v.coveredRefill
    local visible=reveal and not reveal.landed and 0 or alpha
    v.rollLeft:SetAlpha(visible)
    v.rollBody:SetAlpha(visible)
    v.rollRight:SetAlpha(visible)
    local peel=v.peeling
    if peel and peel.alpha~=alpha then
        peel.alpha=alpha
        for i=1,peel.used do
            peel.strips[i]:SetAlpha(alpha)
            peel.strips[i].ink:SetAlpha(alpha)
            peel.strips[i].gilt:SetAlpha(alpha)
        end
        peel.foil:SetAlpha(alpha)
    end
end

local smoothTexture=H.ui.smoothTexture

-- The wrapper draws above the buttons. Its chocolate backing draws directly
-- on the deck below them, so casting, legends and cooldowns never travel.
local backingCells={ansi={0,0},left={.5,0},tartarus={.5,.5}}

local function prepareBacking(v,p)
    local backing=v.breakBacking or {deck=v.deck,parts={}}
    v.breakBacking=backing
    local layout,u,palette=v.layout,v.units,H.ui.paletteFor(v.deck)
    local sampler=layout.family=="tartarus"
    local fullWidth=sampler and layout.atlasWidth or layout.width-(layout.extended and 2 or 0)
    local maskPath=media.."Break"..(layout.hardware or sampler and "Sampler" or "Keyboard")
    local keepCaps=v.artworkMode=="keycaps"
    local mold=H.deviceArtFiles[v.moldID or v.layoutID]
    local moldPath=(sampler and media or H.ui.compactMedia)..H.ui.bareMold(palette,mold)..mold..".blp"
    local path=keepCaps and (media..palette.artwork.."BreakBacking.blp") or moldPath
    if layout.hardware then
        moldPath=media..palette.artwork..layout.hardware..".blp"
        path=keepCaps and media..palette.artwork..layout.hardware.."Backing.blp" or moldPath
    end
    local cell=backingCells[v.moldID or v.layoutID]
    backing.owner,backing.flavor,backing.split,backing.units=p,palette.artwork,false,u
    local used=0
    local function section(x,width,atlasX,y,bottom,blank)
        y,bottom=y or 0,bottom or layout.height
        local topUV,bottomUV=y/layout.height,bottom/layout.height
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
                    -- Start with the same backing as the fracture pieces. Keycaps
                    -- already draw above it, including while the paper rolls off.
                    part.intact=v.deck:CreateTexture(nil,"ARTWORK",nil,-1)
                    smoothTexture(part.intact)
                end
                backing.parts[used]=part
            end
            part.x,part.y,part.l,part.r=x*u,-y*u,l,r
            local face,mask=part.face,part.mask
            local texture=blank and media..palette.artwork.."BreakBacking.blp" or path
            face:SetTexture(texture)
            local a,b,c,d=l,r,topUV,bottomUV
            if (keepCaps or blank) and not layout.hardware then
                a,b,c,d=cell[1]+l*.5,cell[1]+r*.5,cell[2]+topUV*.5,cell[2]+bottomUV*.5
            end
            face:SetTexCoord(a,b,c,d)
            mask:SetTexture(maskPath..(side==1 and "Top" or "Bottom"),"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            if layout.extended then
                mask:SetTexCoord(x/layout.width,(x+width)/layout.width,topUV,bottomUV)
            else
                mask:SetTexCoord(l,r,topUV,bottomUV)
            end
            if part.intact then
                part.intact:SetTexture(texture)
                part.intact:SetTexCoord(a,b,c,d)
                part.intact:SetSize(width*u,(bottom-y)*u)
                part.intact:SetPoint("TOPLEFT",v.deck,"TOPLEFT",part.x,part.y)
                part.intact:Show()
            end
            face:SetSize(width*u,(bottom-y)*u)
            face:SetPoint("TOPLEFT",v.deck,"TOPLEFT",part.x,part.y)
            face:SetAlpha(0)
            face:Show()
        end
    end
    if layout.extended or (palette.paperboard and layout.rows and (v.joinLeft or v.joinRight)) then
        -- Clip the temporary tray at the same joint on both neighbors.
        -- Short rows may have empty card rather than a full pitch of cups.
        local top=0
        for i,row in ipairs(layout.rows) do
            local seam=math.min(row.first.x-.0325,layout.width-layout.dockPitch-.12)
            local left=v.joinLeft and seam or 0
            local right=v.joinRight and seam+layout.dockPitch or layout.width
            local bottom=i==#layout.rows and layout.height or row.first.y+.9675
            if layout.extended then
                -- Repeat two inner columns, never the folded ends. Track
                -- the fracture in device coordinates across all sections.
                local cut=seam+2
                local stop=math.min(right,row.last.x+row.last.w+.0325)
                if i<=2 then stop=right end
                section(left,cut-left,left,top,bottom)
                section(cut,stop-cut,cut-2,top,bottom)
                if stop<right then section(stop,right-stop,stop-2,top,bottom,true) end
            else
                section(left,right-left,left,top,bottom)
            end
            top=bottom
        end
    elseif layout.atlasCut then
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
        part.face:SetPoint("TOPLEFT",backing.deck,"TOPLEFT",part.x+dx,part.y+dy)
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
        H.setFoilOpacity(thumb,1)
    end
    p.sheetThumb=nil
end

local function sealHeader(v,p,depth)
    H.setSamplerHeaderSeal(p.stock or v,depth,p.flavor)
    for _,cap in ipairs(p.ends) do
        H.setSamplerHeaderSeal(cap,depth,H.ui.paletteFor(cap.art.deck).artwork)
    end
end

local function samplerHeaderPose(v,p,depth)
    sealHeader(v,p,depth)
    -- A bare attached thumb is already part of the temporary extended stock.
    if p.thumbNeighbor and not (p.stock and p.stock.smoothRight) then
        H.setSamplerHeaderSeal(p.thumbStock or p.thumbNeighbor,depth,H.ui.paletteFor(p.thumbNeighbor.deck).artwork)
    end
end

local function clearStock(v,stock)
    if not stock then return end
    H.releaseUnwrapCaption(v)
    for _,texture in ipairs(stock.textures) do texture:Hide() end
    if stock.caption then stock.caption:Hide() end
end

local function returnStamps(peel)
    for original,copy in pairs(peel.stamps) do
        peel.stamps[original]=nil
        original:SetAlpha(copy:GetAlpha())
        copy:Hide()
        copy:SetTexture(nil)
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
        if peel.run.crunchHandle then H.stopBarSound("crunch",peel.run.crunchHandle) end
        runs[peel.run]=nil
    end
    clearBacking(peel.backing,peel)
    clearBacking(peel.thumbBacking,peel)
    peel.frame:Hide()
    sealHeader(v,peel,0)
    for _,cap in ipairs(peel.ends) do cap.deck:Hide() end
    if peel.lid then
        samplerHeaderPose(v,peel,0)
        releaseThumb(peel)
        for _,edge in ipairs(peel.edges) do edge:Hide(); edge:SetTexture(nil) end
        peel.lid:Hide(); peel.lid:SetTexture(nil)
        peel.samplerPrint.ink:Hide(); peel.samplerPrint.ink:SetTexture(nil)
        peel.samplerPrint.gilt:Hide(); peel.samplerPrint.gilt:SetTexture(nil)
        for _,tex in ipairs(peel.wings) do tex:Hide(); tex:SetTexture(nil) end
        for _,tex in ipairs(peel.caps) do tex:Hide() end
    end
    clearStock(v,peel.stock)
    clearStock(peel.thumbNeighbor,peel.thumbStock)
    H.holdOpeningTitle(v,peel,false)
    H.holdOpeningTitle(peel.thumbNeighbor,peel,false)
    returnStamps(peel)
    peel.foil:SetTexture(nil)
    for _,strip in ipairs(peel.strips) do
        strip:Hide()
        strip:SetTexture(nil)
        strip.ink:Hide()
        strip.ink:SetTexture(nil)
        strip.gilt:Hide(); strip.gilt:SetTexture(nil)
    end
    -- All exits, including combat and a cancelled replay, restore the
    -- resting mold without triggering another sound.
    if peel.bite then H.paintConfection(v,H.ui.paletteFor(v.deck)) end
    H.setFoilOpacity(v,1)
    if not v.isSettingsPreview then
        hudPeels=hudPeels-1
        if hudPeels==0 and not pending then H.setHUDPeeling(false) end
    end
end

local function clearPending()
    if not pending then return end
    for _,v in ipairs(pending) do H.holdOpeningTitle(v,pending,false) end
    pending=nil
end

-- One clock per snapped row. Only the artwork moves. Each deck has a
-- single anchor, so replacing its offset never touches a secure button.
local recoils={}
local function positionRow(row,amount)
    local x,y=row.dx*amount,row.dy*amount
    for _,home in ipairs(row) do
        home.view.deck:SetPoint(home.point,home.parent,home.relative,home.x+x,home.y+y)
    end
end

local function settle(row)
    positionRow(row,0)
    for _,home in ipairs(row) do home.view.biteMotion=nil end
    recoils[row]=nil
end

function H.stopBiteRecoil(v)
    if v.biteMotion then settle(v.biteMotion) end
end

local function biteRecoil(edge,side)
    -- Kick away from the bitten corner. The V2 Pro and extra-key
    -- keyboards lose the bottom-right corner, below the short last row.
    local left=side=="left"
    local bottom=left or edge.layout.isRefill or edge.layout.extended
    local scale=edge.units/63
    local row={frame=0,dx=(left and 15 or -15)*scale,dy=(bottom and 8 or -8)*scale}
    local inward=left and "rightBar" or "leftBar"
    local v=edge
    while v and not v.biteMotion do
        local point,parent,relative,x,y=v.deck:GetPoint(1)
        row[#row+1]={view=v,point=point,parent=parent,relative=relative,x=x,y=y}
        v.biteMotion=row
        v=v[inward]
    end
    recoils[row]=true
    positionRow(row,.33)
end

local function advanceRecoil(row,delta)
    -- Sample the ad's spring once per displayed frame. A slow frame skips
    -- directly ahead instead of running a backlog of intermediate poses.
    local t=row.frame+delta*60
    row.frame=t
    if t>=25 then settle(row)
    elseif t<1 then positionRow(row,.33+.67*t)
    else positionRow(row,math.exp(-.166*(t-1))*math.cos(.373*(t-1))) end
end

function H.finishWrapperPeels()
    for row in pairs(recoils) do settle(row) end
    H.closeCartons()
    clearPending()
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
    H.stopBiteRecoil(v)
    H.stopCarton(v)
    finish(v)
    v.peelFlavor=nil
end

local function blocked(v,appearanceEdit)
    return (not H.db.wrapperAnimations and appearanceEdit~="replay") or InCombatLockdown()
        or (not appearanceEdit and not (v and v.isSettingsPreview) and (H.arranging or H.editMode.active))
end

H.wrapperBlocked=blocked

local function thumbFinish(v)
    local thumb=v.thumbNeighbor
    if thumb then return thumb.paperHeader and thumb.side or thumb.artworkMode end
end

local function valid(v)
    local p=v.peeling
    return v.root:IsVisible() and not blocked(v,p.appearanceEdit) and p.bar==v.settings and p.geometry==revealGeometry(v) and p.removing==(not v.paperHeader)
        and p.layout==v.layout and p.artworkMode==v.artworkMode and p.side==v.side
        and p.leftBar==v.leftBar and p.rightBar==v.rightBar and p.thumbNeighbor==v.thumbNeighbor and p.thumbFinish==thumbFinish(v)
        and p.flavor==H.ui.paletteFor(v.deck).artwork and p.biteSide==v.paintedBiteSide
end

-- Draw the visible pieces directly from the full-resolution print. Each piece
-- samples exactly its location on the sheet, keeping the lettering stationary
-- as the foil uncovers it. All pieces share one texture file.
local function drawInk(peel,strip,left,top,right,bottom,width,height,box)
    local x1,y1=math.max(left,box[1]),math.max(top,box[2])
    local x2,y2=math.min(right,box[3]),math.min(bottom,box[4])
    local ink=strip.ink
    if x1>=x2 or y1>=y2 then ink:Hide(); strip.gilt:Hide(); return end
    local w,h=box[3]-box[1],box[4]-box[2]
    ink:SetPoint("TOPLEFT",peel.frame,"TOPLEFT",x1*width,-y1*height)
    ink:SetSize((x2-x1)*width,(y2-y1)*height)
    local u1,u2,v1,v2=(x1-box[1])/w,(x2-box[1])/w,(y1-box[2])/h,(y2-box[2])/h
    -- The foil goes below the language-specific artwork, sharing its exact
    -- crop and movement but not the atlas offsets of the translated text.
    local gilt=strip.gilt
    if strip.die~=peel.flavor or not gilt:IsShown() then
        gilt:SetTexture(media..peel.flavor.."GiltPrint.blp")
        strip.die=peel.flavor
    end
    gilt:SetTexCoord(u1,u2,v1,v2)
    gilt:Show()
    local uv=peel.inkUV
    if uv then
        local du,dv=uv[2]-uv[1],uv[4]-uv[3]
        u1,u2,v1,v2=uv[1]+du*u1,uv[1]+du*u2,uv[3]+dv*v1,uv[3]+dv*v2
    end
    ink:SetTexCoord(u1,u2,v1,v2)
    ink:Show()
    peel.visibleInk=ink
end

local function printPlate(frame,strip)
    strip.ink=frame:CreateTexture(nil,"ARTWORK",nil,2)
    strip.gilt=frame:CreateTexture(nil,"ARTWORK",nil,1)
    strip.gilt:SetAllPoints(strip.ink)
    smoothTexture(strip.ink); smoothTexture(strip.gilt)
end

local function drawPaper(peel,index)
    local shape=H.peelPaper[peel.geometry]
    local bounds=shape[index+1]
    if bounds==peel.bounds then return end
    peel.bounds=bounds
    local width,height=peel.frame:GetWidth(),peel.frame:GetHeight()
    -- The English plates have individual transparent margins. Localized plates
    -- are composed edge to edge inside the common printable rectangle.
    local inkBox=peel.inkBox or (not H.localizedBrands and shape.flavorInk and shape.flavorInk[peel.flavor]) or shape.ink
    -- Clear the folded gold band without cropping the label or tagline.
    if inkBox[4]>.802 then
        if peel.fitSource~=inkBox then
            peel.fitSource=inkBox
            peel.fitBox={inkBox[1],inkBox[2],inkBox[3],.802}
        end
        inkBox=peel.fitBox
    end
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
            printPlate(peel.frame,strip)
            peel.strips[i]=strip
        end
        if i>peel.used then
            strip:SetTexture(peel.printPath)
            strip.ink:SetTexture(peel.inkPath)
            strip.ink:SetAlpha(peel.alpha or 1)
            strip.gilt:SetAlpha(peel.alpha or 1)
            strip:SetAlpha(peel.alpha or 1)
            strip:Show()
        end
        strip:SetPoint("TOPLEFT",peel.frame,"TOPLEFT",left*width,-top*height)
        strip:SetSize((right-left)*width,(bottom-top)*height)
        if peel.flavor=="PeppermintBark" then
            strip:SetTexCoord(peel.paperU+.5*left,peel.paperU+.5*right,peel.paperV+.5*top,peel.paperV+.5*bottom)
        else
            -- Sample a single printed sheet across every connected strip.
            -- Clamping the top of each strip separately bowed the bottom rule.
            local x=peel.inkOffset or 0
            local span=peel.paperSpan or 1
            strip:SetTexCoord(.0005+.499*(x+left)/span,.0005+.499*(x+right)/span,.5+.5*top,.5+.5*bottom)
        end
        drawInk(peel,strip,left,top,right,bottom,width,height,inkBox)
    end
    for i=count+1,peel.used do
        peel.strips[i]:Hide()
        peel.strips[i].ink:Hide(); peel.strips[i].gilt:Hide()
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
    local body=H.moldHeight(v.layout)
    local front=(body+overlap)*travel-overlap
    samplerHeaderPose(v,p,math.max(0,1-H.wrapperHeaderHeight-front))
    if p.landed or p.sheetLeader and p.sheetLeader~=v then
        p.lid:Hide(); p.samplerPrint.ink:Hide(); p.samplerPrint.gilt:Hide(); p.foil:Hide(); p.visibleInk=nil
        for i=1,2 do p.wings[i]:Hide(); p.caps[i]:Hide(); p.edges[i]:Hide() end
        return
    end
    local y=math.max(0,front)/body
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
    else p.samplerPrint.ink:Hide(); p.samplerPrint.gilt:Hide() end
    for i,wing in ipairs(p.wings) do
        local right=i==2
        local wrapped=(right and last or first)=="W"
        wing:SetShown(wrapped and index<frameCount-1)
        if wrapped and index<frameCount-1 then
            -- Leave the pressed border visible along both sides, as on
            -- the keyboard sheet. Only the inside of the sleeve peels.
            local trim=.32
            local extra=(H.samplerCuff-trim)*v.units
            local margin=.5*trim/H.samplerCuff
            wing:SetPoint("TOPLEFT",p.frame,"TOPLEFT",right and width or -extra,-height*y)
            wing:SetSize(extra,height*(1-y))
            wing:SetTexCoord(right and .5 or margin,right and 1-margin or .5,.5+y*.5,1)
        end
    end
    local curl=math.min(1,t*9)
    p.foil:SetShown(curl>.001)
    local start=H.samplerLip(first,false,y)*v.units
    local stop=width-H.samplerLip(last,true,y)*v.units
    if p.biteInset then
        -- Keep the closed sheet full width. Draw the spiral in with
        -- the final row as the bitten end emerges from the paper.
        local f=math.max(0,(y-.77)/.23)
        stop=stop+(width-p.biteInset-stop)*f*f*(3-2*f)
    end
    local d=.50*curl*v.units
    -- Settle the last turn at the resting roll's depth without stretching it.
    local settle=y^6
    local depth=.12*settle
    local rollTop=(-front+.16*curl-(.16-H.rollOverlap(v.layout))*settle)*v.units
    for i,cap in ipairs(p.caps) do
        local right=i==2
        local kind=right and last or first
        cap:SetShown(curl>.001 and kind~="J")
        if cap:IsShown() then
            cap:SetPoint("TOPLEFT",p.frame,"TOPLEFT",right and stop-d or start,rollTop)
            cap:SetSize(d,(.54-depth)*curl*v.units)
            H.setFoilTip(cap,right)
            if right then stop=stop-d else start=start+d end
        end
    end
    if curl>.001 then
        p.foil:SetPoint("TOPLEFT",p.frame,"TOPLEFT",start,rollTop)
        p.foil:SetSize(stop-start,(.54-depth)*curl*v.units)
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
    if thumb then right="W" end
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
    if thumb then thumb.coveredRefill=owner; H.setFoilOpacity(thumb,1) end
    setSheetLevel(first,level)
    owner.frame:SetSize(width*first.units,H.moldHeight(first.layout)*first.units)
    owner.firstEdge,owner.lastEdge=left,right
    owner.biteInset=nil
    if not lastPeel.removing and H.hasBite(last,H.ui.paletteFor(last.deck)) then
        local _,finish=H.foilSpan(last,false)
        owner.biteInset=(last.layout.width-finish)*first.units
    end
    local looseThumb=first.layout.isThumb
    local compactSingle=count==1 and not thumb and (first.layout.atlasCut~=nil or first.layout.hardware~=nil)
    local full=count>1 or thumb or looseThumb or compactSingle
    local printedStock=full or H.localizedBrands or owner.flavor=="Chocolate"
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
        local aspect=width/H.moldHeight(first.layout)
        local leftLimit=left=="O" and .48/width or .03
        local rightLimit=right=="O" and 1-.48/width or .97
        local available=math.min(.90,rightLimit-leftLimit)*aspect
        local wholeRow=not first.leftBar and not last.rightBar and (not thumb or owner.thumbFlavor==owner.flavor)
        local edition,printAspect=joinedEdition(available/.83,wholeRow)
        if compactSingle or not full then edition,printAspect="Refill",1.5
        elseif looseThumb then edition,printAspect="Thumb",.60
        elseif count==1 and not wholeRow then edition,printAspect="Kit",2.10 end
        local h=math.min(.81,available/printAspect)
        local w=h*printAspect/aspect
        local center=(leftLimit+rightLimit)/2
        owner.inkBox={center-w/2,.47-h/2,center+w/2,.47+h/2}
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
    local path,uv=H.brandPrint(p.flavor,edition or coverEdition[v.layoutID] or coverEdition[v.moldID])
    if p.groupFirst==first and p.groupLast==last and p.inkOffset==offset and p.sheetCount==count and p.inkPath==path and p.inkUV==uv then return end
    p.sheetCount=count
    p.paperSpan=1+(count-1)*v.layout.dockPitch/v.layout.wrapWidth
    p.groupFirst,p.groupLast,p.inkOffset=first,last,offset
    p.inkBox=box and {box[1]-offset,box[2],box[3]-offset,box[4]} or nil
    p.inkPath,p.inkUV=path,uv
    for i=1,p.used do
        p.strips[i].ink:SetTexture(p.inkPath)
    end
    p.bounds=nil
    drawPaper(p,p.index)
    H.setFoilOpacity(v,1)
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
    -- Keep the crown unbroken until the fold pulls the paper from the key tops.
    sealHeader(v,peel,math.max(0,.45-6*(index/(frameCount-1))^1.38))
    drawPaper(peel,index)
    peel.foil:SetTexCoord(l,r,t,b)
    -- An exposed end snapped to a bare neighbor still lands at the shared mold
    -- seam. Ease only the loose coil to that position during its final turn.
    local f=math.min(1,math.max(0,((index/(frameCount-1))^.86-.84)/.10))
    if f>0 then
        local mix=f*f*(3-2*f)
        local oldHeight=peel.frame:GetHeight()
        local h=v.layout.height+H.wrapperHeaderHeight
        -- The final atlas frame holds a .58-unit coil. Collapse just the
        -- last turn to the live .42-unit roll on the projected front edge.
        local newHeight=(h+.47)*(.42/.58)*v.units
        local offset=(H.moldHeight(v.layout)+H.wrapperHeaderHeight-H.rollOverlap(v.layout)-(h-.16)*(.42/.58))*v.units
        peel.foil:ClearAllPoints()
        peel.foil:SetPoint("TOPLEFT",peel.frame,"TOPLEFT",(peel.fitOffset or 0)*mix,-offset*mix)
        peel.foil:SetSize(peel.frame:GetWidth()*(1+((peel.fitScale or 1)-1)*mix),oldHeight+(newHeight-oldHeight)*mix)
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

local function stockReady(stock)
    if not stock then return true end
    if not sealReady(stock) then return false end
    for _,t in ipairs(stock.textures) do
        if t:IsShown() and not t:IsObjectLoaded() then return false end
    end
    for _,side in ipairs({"left","right"}) do
        local mask=stock[side.."Mask"]
        if mask and stock[side=="left" and "wrappedLeft" or "wrappedRight"]
            and mask.IsObjectLoaded and not mask:IsObjectLoaded() then return false end
    end
    return true
end

local function loaded(v)
    local p=v.peeling
    if not backingReady(p.backing,p) or not backingReady(p.thumbBacking,p) then return false end
    for _,copy in pairs(p.stamps) do if not copy:IsObjectLoaded() then return false end end
    if not sealReady(v) or not stockReady(p.stock) or not stockReady(p.thumbStock) then return false end
    for _,cap in ipairs(p.ends) do if not stockReady(cap) then return false end end
    if p.lid then
        if p.thumbNeighbor and not sealReady(p.thumbNeighbor) then return false end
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
local function withdrawStock(v,stock,frame,top,outward,down,alpha)
    H.releaseUnwrapCaption(v)
    stock.leftAnchor:SetPoint("TOPLEFT",v.deck,"TOPLEFT",-outward,0)
    stock.rightAnchor:SetPoint("TOPLEFT",v.deck,"TOPLEFT",outward,0)
    stock.deck:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,outward)
    frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,top-down)
    frame:SetAlpha(alpha)
end

local function withdraw(v,elapsed)
    local p=v.peeling
    if not p.withdrawing then
        -- Hand each print back to its cuff before the pieces move and fade.
        p.withdrawing=true
        returnStamps(p)
    end
    local split=math.min(elapsed/.14,1)
    split=1-(1-split)^3
    local gap=split*.26*v.units
    local pull=math.min(1,math.max(0,(elapsed-.16)/(withdrawTime-.16)))
    local travel=pull*(.45+.55*pull)
    local outward=gap+2.25*v.units*travel
    local alpha=1-pull*pull*(3-2*pull)
    local down=gap+travel*(p.frame:GetHeight()+v.units*.3)
    for _,cap in ipairs(p.ends) do
        cap.headerPaper:Hide()
        cap.deck:SetPoint("TOPLEFT",cap.art.deck,"TOPLEFT",cap.breakEnd=="left" and -outward or outward,0)
        cap.deck:SetAlpha(alpha)
    end
    if p.stock then
        withdrawStock(v,p.stock,p.frame,p.lid and 0 or H.wrapperHeaderHeight*v.units,outward,down,alpha)
    elseif not p.landed then
        -- Hand the coil back to the permanent artwork. The upper band,
        -- surviving cuff and snapped neighbors stay perfectly still.
        p.landed=true
        p.foil:Hide()
        if p.caps then for _,tip in ipairs(p.caps) do tip:Hide() end end
        H.setFoilOpacity(v,1)
        if p.sheetThumb then H.setFoilOpacity(p.sheetThumb,1) end
    end
    if p.thumbStock then withdrawStock(p.thumbNeighbor,p.thumbStock,p.thumbFrame,0,outward,down,alpha) end
    moveBacking(p.backing,p,split,travel,alpha)
    moveBacking(p.thumbBacking,p,split,travel,alpha)
end

-- Play one bite across the HUD and preview. Preserve the cracker sound
-- whenever a S'mores corner is actually bitten in this group.
local function crunchArtwork(run)
    for view in pairs(run.views) do
        local p=view.peeling
        if p.bite and p.flavor=="Smores" and valid(view) then return p.flavor end
    end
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
        elseif v.peeling.breaks and motion<duration+withdrawTime then
            pose(v,frameCount-1)
            -- Only paper leaves the retained end of a regular keyboard.
            if not run.fractured and not v.peeling.paperOnly then
                run.fractured=true
                run.breakHandle=H.playBarSound("fracture")
            end
            withdraw(v,motion-duration)
        elseif v.peeling.bite then
            -- Wait for the loose cuff to clear, then time the cut to the
            -- first crack in the recording, two frames in at 30 fps.
            withdraw(v,withdrawTime)
            if not run.biteAt and motion>=duration+withdrawTime+bitePause then
                run.biteAt=motion+biteWindup
                run.crunchHandle=H.playBarSound("crunch",crunchArtwork(run))
            end
            if run.biteAt and motion>=run.biteAt then
                run.crunchHandle=nil -- let the crunchy tail ring out
                local side=v.peeling.biteSide
                finish(v)
                biteRecoil(v,side)
            end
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
    -- Advance existing rows first so a new bite keeps its impact pose.
    for row in pairs(recoils) do advanceRecoil(row,delta) end
    -- Count displayed frames. One login hitch must not use up the whole peel.
    for run in pairs(runs) do step(run,math.min(delta,.10)) end
    if not next(runs) and not next(recoils) then driver:SetScript("OnUpdate",nil) end
end

local function createRegions(v)
    -- Keep the whole sheet above the keys, including the temporary title strip.
    local clip=CreateFrame("Frame",nil,v.deck)
    clip:EnableMouse(false)
    clip:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT")
    local frame=CreateFrame("Frame",nil,clip)
    frame:EnableMouse(false)
    local foil=frame:CreateTexture(nil,"OVERLAY")
    foil:SetAllPoints(frame)
    smoothTexture(foil)
    return {frame=frame,clip=clip,strips={},foil=foil,copies={}}
end

-- Lift the two outer prints above the closed sheet and sampler wings.
-- A temporary cuff can own either print, including the attached thumb's.
-- Fully removable stock already draws its own stamps in the overlay.
local function liftStamps(v)
    local p=v.peeling
    local function lift(art,side)
        local original=art[side.."Stamp"]
        if not original:IsShown() then return end
        local pool=v.peelRegions.copies
        local copy=pool[side] or p.frame:CreateTexture(nil,"OVERLAY",nil,1)
        pool[side]=copy
        p.stamps[original]=copy
        copy:ClearAllPoints()
        copy:SetAllPoints(original)
        copy:SetTexture(art.stampPath)
        copy:SetAlpha(original:GetAlpha())
        original:SetAlpha(0)
        copy:Show()
    end
    lift(v,"left")
    lift(p.thumbNeighbor or v,"right")
    p.thumbStampPath=p.thumbNeighbor and p.thumbNeighbor.stampPath
    for _,cap in ipairs(p.ends) do lift(cap,cap.breakEnd) end
end

local function prepareFinish(v,p,r)
    local thumb=v.thumbNeighbor
    p.thumbFinish=thumbFinish(v)
    p.ends={}
    if p.removing then
        H.prepareUnwrapStock(v,p)
        if not v.showArtwork then p.backing=prepareBacking(v,p) end
    elseif not v.joinLeft and not v.wrappedLeft then
        H.preparePeelEnd(v,p,"left")
    end
    -- An attached thumb shares the single printed sheet but owns its
    -- finish. Both outside ends can break when their overrides disagree.
    local last=thumb or v
    if last.paperHeader and not last.joinRight and not last.wrappedRight then
        H.preparePeelEnd(v,p,"right")
    end
    if thumb and not thumb.paperHeader and not p.removing then
        -- Only the thumb sheds its top band. Give its stock a separate
        -- motion frame so the keypad title, foil and stamp stay put.
        if not r.thumb then
            r.thumb={frame=CreateFrame("Frame",nil,r.frame)}
            r.thumb.frame:EnableMouse(false)
        end
        local frame=r.thumb.frame
        frame:SetAlpha(1)
        frame:SetFrameLevel(r.frame:GetFrameLevel())
        frame:SetPoint("TOPLEFT",thumb.deck,"TOPLEFT",0,0)
        frame:SetSize(thumb.layout.width*thumb.units,H.moldHeight(thumb.layout)*thumb.units)
        local section={frame=frame,lid=true,regions=r.thumb}
        H.prepareUnwrapStock(thumb,section)
        p.thumbFrame,p.thumbStock=frame,section.stock
    end
    if thumb and not thumb.showArtwork then p.thumbBacking=prepareBacking(thumb,p) end
    p.breaks=p.removing or p.thumbStock~=nil or #p.ends>0
    p.paperOnly=p.bite and v.layout.rows and not v.layout.extended and not p.removing
end

local function begin(v,geometry,run,appearanceEdit)
    H.stopBiteRecoil(v)
    local r=v.peelRegions or createRegions(v)
    v.peelRegions=r
    local frame,foil=r.frame,r.foil
    -- The released side cuff can travel 2.51 key widths past its outer edge.
    r.clip:SetPoint("TOPLEFT",v.deck,"TOPLEFT",-(H.samplerCuff+3)*v.units,0)
    local level=rowSheetLevel(v)
    setSheetLevel(v,level)
    frame:SetAlpha(1)
    frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,H.wrapperHeaderHeight*v.units)
    -- At rest the bottom of the closed keyboard paper is row 115 of
    -- the 126-row animation. Land it exactly on the cuffs' bottom edge.
    local sampler=geometry:sub(1,7)=="Sampler"
    if not sampler then
        local height=(H.moldHeight(v.layout)+H.wrapperHeaderHeight)*H.peelPaper[geometry].height/115
        frame:SetSize(v.layout.wrapWidth*v.units,height*v.units)
    end
    foil:ClearAllPoints()
    foil:SetAllPoints(frame)
    local palette=H.ui.paletteFor(v.deck)
    local flavor=palette.artwork
    local printPath
    if sampler then
        frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,0)
        frame:SetSize(v.layout.width*v.units,H.moldHeight(v.layout)*v.units)
        if not r.lid then
            r.lid=frame:CreateTexture(nil,"ARTWORK")
            r.samplerPrint={}
            printPlate(frame,r.samplerPrint)
            smoothTexture(r.lid)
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
        r.lid:SetTexture(media..flavor..((H.localizedBrands or flavor=="Chocolate") and "SamplerStock.blp" or "SamplerLid.blp"))
        foil:ClearAllPoints()
        foil:SetTexture(media.."FoilRollEnds")
        foil:SetTexCoord(.125,.875,0,.5)
    else
        -- The stripe phase of Peppermint changes at each snap. All other
        -- flavors use the continuous folded stock from the sleeve atlas.
        printPath=flavor=="PeppermintBark" and media..flavor.."PeelStock"..layouts[v.moldID or v.layoutID]..".tga"
            or media..flavor.."Jacket.blp"
        foil:SetTexture(media.."PeelFoil"..geometry..".blp")
    end
    foil:SetVertexColor(unpack(palette.foilColor))
    if sampler then for _,cap in ipairs(r.caps) do cap:SetVertexColor(unpack(palette.foilColor)) end end
    foil:Show()
    local inkPath,inkUV=H.brandPrint(flavor,coverEdition[v.layoutID] or coverEdition[v.moldID])
    v.peeling={run=run,frame=frame,stamps={},strips=r.strips,used=0,printPath=printPath,foil=foil,
        edges=sampler and r.edges,edgeMasks=sampler and r.edgeMasks,wings=sampler and r.wings,caps=sampler and r.caps,
        lid=sampler and r.lid or nil,samplerPrint=sampler and r.samplerPrint or nil,
        paperU=geometry:sub(-2,-2)=="J" and .5 or 0,paperV=geometry:sub(-1)=="J" and .5 or 0,
        inkPath=inkPath,inkUV=inkUV,
        geometry=geometry,removing=not v.paperHeader,side=v.side,layout=v.layout,appearanceEdit=appearanceEdit,
        bar=v.settings,flavor=flavor,artworkMode=v.artworkMode,leftBar=v.leftBar,rightBar=v.rightBar,thumbNeighbor=v.thumbNeighbor}
    v.peeling.biteSide=H.biteSide(v,palette)
    if v.peeling.biteSide then
        v.peeling.bite=true
        H.paintConfection(v,palette)
    end
    H.holdOpeningTitle(v,v.peeling,true)
    H.holdOpeningTitle(v.thumbNeighbor,v.peeling,true)
    prepareFinish(v,v.peeling,r)
    if not sampler then
        local originalLeft,originalRight=H.foilSpan(v,true)
        local actualLeft,actualRight=H.foilSpan(v,false)
        if not v.peeling.removing and (originalLeft~=actualLeft or originalRight~=actualRight) then
            local scale=(actualRight-actualLeft)/(originalRight-originalLeft)
            v.peeling.fitScale=scale
            v.peeling.fitOffset=(actualLeft-scale*originalLeft)*v.units
        end
    end
    liftStamps(v)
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
    H.setFoilOpacity(v,1)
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
            if v.layout.mouse then H.carton(v,"start") elseif geometry then begin(v,geometry,run) end
        end
    end
    layoutPrints(run)
    clearPending()
    H.setHUDPeeling(hudPeels>0)
    driver:SetScript("OnUpdate",(next(runs) or next(recoils)) and advance or nil)
end

function H.playStartupPeels(views,initialLogin)
    if started then return end
    started=true
    if not H.db.enabled or blocked() then return end
    waitForScreen=initialLogin and (not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid("LOADING_SCREEN_DISABLED"))
    pending=views
    for _,v in ipairs(views) do
        if v.root:IsShown() and (v.layout.mouse or revealGeometry(v)) then
            H.holdOpeningTitle(v,pending,true)
            H.holdOpeningTitle(v.thumbNeighbor,pending,true)
            H.setHUDPeeling(true)
        end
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
        if view.layout.mouse then H.carton(view,"replay"); return end
        local geometry=revealGeometry(view)
        if not geometry then return end -- Attached thumbs are covered by their refill.
        finish(view)
        begin(view,geometry,run,"replay")
    end
    restart(preview)
    for _,view in ipairs(views) do
        if view.root:IsVisible() and (preview.devicePreview and preview.layoutID==view.layoutID or not preview.settings or view.settings==preview.settings) then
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
    if v.layout and (v.layout.mouse or v.carton) then
        H.carton(v,appearanceEdit)
        if v.layout.mouse then
            if v.peeling then finish(v) end
            v.peelFlavor=nil
            return
        end
    end
    if v.peeling then
        local p=v.peeling
        if valid(v) then
            -- An attached thumb can change flavor independently of its sheet.
            local thumb=p.thumbNeighbor
            local mark=thumb and p.stamps[thumb.rightStamp]
            if mark and thumb.stampPath~=p.thumbStampPath then
                p.thumbStampPath=thumb.stampPath
                mark:SetTexture(thumb.stampPath)
            end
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
    local thumb=thumbFinish(v)
    local thumbFlavor=v.thumbNeighbor and H.ui.paletteFor(v.thumbNeighbor.deck).artwork
    -- An attached thumb shares the keypad's sheet. An idle sheet needs
    -- a new reveal, while a moving one already refreshes its print above.
    local thumbChanged=v.thumbNeighbor and v.peelThumb==v.thumbNeighbor and
        (v.peelThumbFinish~=thumb or not v.peeling and v.peelThumbFlavor~=thumbFlavor)
    v.peelThumb,v.peelThumbFinish,v.peelThumbFlavor=v.thumbNeighbor,thumb,thumbFlavor
    -- Changing ends keeps the same "wrapped" mode. Treat it as an
    -- appearance edit too so Arrange and Edit Mode permit the reveal.
    local artworkChanged=sameBar and (v.peelArtwork~=v.artworkMode or v.peelWrapped~=v.wrapped
        or v.wrapped and v.peelSide~=v.side or thumbChanged)
    if artworkChanged and not appearanceEdit then appearanceEdit="style" end
    local changed=v.peelFlavor~=flavor or artworkChanged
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
