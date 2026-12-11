local _,H=...
local media=H.ui.media
local layouts={ansi="Ansi",left="Left",right="Right"}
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
    local layout=layouts[v.layoutID]
    if layout and v.showArtwork and v.wrapped then
        return layout..edge(v.wrappedLeft,v.tornLeft)..edge(v.wrappedRight,v.tornRight)
    end
end

local function revealGeometry(v)
    if v.wrapped then return H.peelGeometry(v) end
    local layout=layouts[v.layoutID]
    if layout and v.showArtwork then
        return layout..(v.joinLeft and "J" or "W")..(v.joinRight and "J" or "W")
    end
end

function H.setFoilOpacity(v,alpha)
    local visible=v.peeling and 0 or alpha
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
    peel.frame:Hide()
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

local function blocked(v)
    return not H.db.wrapperAnimations or InCombatLockdown()
        or (not (v and v.isSettingsPreview) and (H.arranging or H.editMode.active))
end

local function valid(v)
    local p=v.peeling
    return v.root:IsVisible() and not blocked(v) and p.bar==v.settings and p.geometry==revealGeometry(v) and p.removing==(not v.wrapped)
        and v.showArtwork and p.layout==v.layoutID
        and p.leftBar==v.leftBar and p.rightBar==v.rightBar
        and p.flavor==H.ui.paletteFor(v.deck).artwork
end

local function smoothTexture(texture)
    if texture.SetSnapToPixelGrid then
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
    end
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
    ink:SetTexCoord((x1-box[1])/w,(x2-box[1])/w,(y1-box[2])/h,(y2-box[2])/h)
    ink:Show()
    peel.visibleInk=ink
end

local function drawPaper(peel,index)
    local shape=H.peelPaper[peel.geometry]
    local bounds=shape[index+1]
    if bounds==peel.bounds then return end
    peel.bounds=bounds
    local width,height=peel.frame:GetWidth(),peel.frame:GetHeight()
    local inkBox=peel.inkBox or (shape.flavorInk and shape.flavorInk[peel.flavor]) or shape.ink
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

-- Coordinates are in sheet widths. Neighboring decks overlap at the staggered
-- keys. Using the snap pitch keeps both halves of every printed line aligned.
local function setPrint(v,first,last,offset,box,edition,level)
    local p=v.peeling
    if p.groupFirst==first and p.groupLast==last and p.inkOffset==offset then return end
    -- The baked seam overlaps by up to a texel. Draw the next sheet's opaque
    -- stock over the previous sheet before its translucent ink hits that seam.
    p.frame:SetFrameLevel(level or v.deck:GetFrameLevel()+12)
    p.groupFirst,p.groupLast,p.inkOffset=first,last,offset
    p.inkBox=box and {box[1]-offset,box[2],box[3]-offset,box[4]} or nil
    p.inkPath=media..p.flavor.."Cover"..(edition or (v.layoutID=="ansi" and "Full" or "Half"))..".blp"
    for i=1,p.used do
        p.strips[i].ink:SetTexture(p.inkPath)
    end
    p.bounds=nil
    drawPaper(p,p.index)
    H.setFoilOpacity(v,v.captionOpacity or 1)
end

local function layoutPrints(run)
    if not run.printsDirty then return end
    run.printsDirty=nil
    -- Only a whole, matching row gets a shared illustration. A differently
    -- flavored or uncovered member still owns its normal local artwork.
    local visited={}
    for v in pairs(run.views) do
        local first=v
        while first.leftBar do first=first.leftBar end
        if not visited[first] then
            visited[first]=true
            local member,last,count=first,first,0
            local same=true
            while member do
                local p=member.peeling
                same=same and p and p.run==run and p.flavor==v.peeling.flavor and p.removing==v.peeling.removing
                last,count=member,count+1
                member=member.rightBar
            end
            member=first
            if same and count>1 then
                local pitch=first.layout.dockPitch/first.layout.wrapWidth
                local offset=(count-1)*pitch
                local ink=H.peelPaper[layouts[first.layoutID].."JJ"].ink
                local left,right=ink[1],offset+ink[3]
                -- Use the printable height between the header tear and the bottom
                -- fold. Wide rows have their own composition of the full artwork.
                local frame=first.peeling.frame
                local available=(right-left)*frame:GetWidth()/frame:GetHeight()
                local maxHeight=.78
                local wide=available/maxHeight>=3.45
                local aspect=(wide and 1224 or 812)/296
                local height=math.min(maxHeight,available/aspect)
                local width=height*aspect*frame:GetHeight()/frame:GetWidth()
                local center=(left+right)/2
                local box={center-width/2,.52-height/2,center+width/2,.52+height/2}
                for i=0,count-1 do
                    setPrint(member,first,last,i*pitch,box,wide and "Wide" or "Full",first.deck:GetFrameLevel()+12+i)
                    member=member.rightBar
                end
            else
                while member do
                    if run.views[member] then setPrint(member,nil,nil,nil,nil) end
                    member=member.rightBar
                end
            end
        end
    end
end

local function pose(v,index)
    local peel=v.peeling
    if peel.index==index then return end
    peel.index=index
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

local function loaded(p)
    if p.stock then
        for _,region in ipairs(p.stock.textures) do
            if region:IsShown() and not region:IsObjectLoaded() then return false end
        end
        if p.stock.wrappedLeft and p.stock.leftMask.IsObjectLoaded and not p.stock.leftMask:IsObjectLoaded() then return false end
        if p.stock.wrappedRight and p.stock.rightMask.IsObjectLoaded and not p.stock.rightMask:IsObjectLoaded() then return false end
    end
    return (not p.visibleInk or p.visibleInk:IsObjectLoaded()) and p.strips[1]:IsObjectLoaded() and p.foil:IsObjectLoaded()
end

-- First open a gap at the scored mold edges. Then take the two broken ends,
-- torn header and spent coil off the bar together, accelerating as they leave.
local function withdraw(v,elapsed)
    local p=v.peeling
    local stock=p.stock
    H.releaseUnwrapCaption(v)
    local split=math.min(elapsed/.14,1)
    local gap=(1-(1-split)^3)*.26*v.units
    stock.leftAnchor:SetPoint("TOPLEFT",stock.deck,"TOPLEFT",-gap,0)
    stock.rightAnchor:SetPoint("TOPLEFT",stock.deck,"TOPLEFT",gap,0)
    local pull=math.min(1,math.max(0,(elapsed-.20)/(withdrawTime-.20)))
    local down=(.16*pull+.84*pull*pull)*(p.frame:GetHeight()+v.units*.3)
    p.frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",.32*v.units*pull,H.wrapperHeaderHeight*v.units-down)
    local fade=math.max(0,(pull-.55)/.45)
    p.frame:SetAlpha(1-fade*fade*(3-2*fade))
end

local function step(run,delta)
    layoutPrints(run)
    if not run.ready then
        -- Joined bars in the same reveal wait for the slowest atlas.
        run.wait=run.wait+delta
        local waiting=false
        for v in pairs(run.views) do
            if not valid(v) then finish(v)
            elseif not loaded(v.peeling) then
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
    local frame=CreateFrame("Frame",nil,v.deck)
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
    return {frame=frame,strips={},foil=foil,copies=copies}
end

-- A neighbor changing flavor can expose or suppress the shared end stamp
-- midway through this bar's peel. Keep the stationary printed cuff in sync.
local function syncStamps(v)
    local p=v.peeling
    for original,copy in pairs(v.peelRegions.copies) do
        if original:IsShown() and not p.stamps[original] then
            p.stamps[original]=copy
            copy:SetTexture(media..p.flavor.."WrapperStamp")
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

local function begin(v,geometry,run)
    local r=v.peelRegions or createRegions(v)
    v.peelRegions=r
    local frame,foil=r.frame,r.foil
    frame:SetFrameLevel(v.deck:GetFrameLevel()+12)
    frame:SetAlpha(1)
    frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,H.wrapperHeaderHeight*v.units)
    frame:SetSize(v.layout.wrapWidth*v.units,(v.layout.height+H.wrapperHeaderHeight+.47)*v.units)
    foil:ClearAllPoints()
    foil:SetAllPoints(frame)
    local flavor=H.ui.paletteFor(v.deck).artwork
    local path=media..flavor.."PeelStock"..layouts[v.layoutID]..".tga"
    foil:SetTexture(media.."PeelFoil"..geometry..".blp")
    v.peeling={run=run,frame=frame,stamps={},strips=r.strips,used=0,printPath=path,foil=foil,
        paperU=geometry:sub(-2,-2)=="J" and .5 or 0,paperV=geometry:sub(-1)=="J" and .5 or 0,
        inkPath=media..flavor..(v.layoutID=="ansi" and "CoverFull.blp" or "CoverHalf.blp"),
        geometry=geometry,removing=not v.wrapped,layout=v.layoutID,
        bar=v.settings,flavor=flavor,leftBar=v.leftBar,rightBar=v.rightBar}
    if v.peeling.removing then H.prepareUnwrapStock(v,v.peeling) end
    syncStamps(v)
    local originalLeft,originalRight=H.foilSpan(v,true)
    local actualLeft,actualRight=H.foilSpan(v,false)
    if not v.peeling.removing and (originalLeft~=actualLeft or originalRight~=actualRight) then
        local scale=(actualRight-actualLeft)/(originalRight-originalLeft)
        v.peeling.fitScale=scale
        v.peeling.fitOffset=(actualLeft-scale*originalLeft)*v.units
    end
    run.printsDirty=true
    run.views[v]=true
    runs[run]=true
    frame:Show()
    pose(v,0)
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
        if v.root:IsVisible() then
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
    if not H.db.enabled or not H.db.artwork or blocked() then return end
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
        if not run.hold and run.wait==0 then return run end
    end
    return {views={},elapsed=0,wait=0}
end

-- When a single flavor edit makes the whole row match, include the other
-- wrapped bars in that reveal even if their own effective flavor stayed put.
function H.syncSnappedPeels()
    for run in pairs(runs) do
        if run.extend then
            run.extend=nil
            local rows={}
            for v in pairs(run.views) do
                if v.leftBar or v.rightBar then
                    local first=v
                    while first.leftBar do first=first.leftBar end
                    rows[first]=v.peeling
                end
            end
            for first,representative in pairs(rows) do
                local member=first
                while member and member.root:IsVisible() and not blocked(member) and revealGeometry(member)
                    and (not member.wrapped)==representative.removing
                    and H.ui.paletteFor(member.deck).artwork==representative.flavor do member=member.rightBar end
                if not member then
                    member=first
                    while member do
                        if not run.views[member] then
                            finish(member)
                            begin(member,revealGeometry(member),run)
                        end
                        member=member.rightBar
                    end
                end
            end
        end
    end
    for run in pairs(runs) do layoutPrints(run) end
end

function H.refreshWrapperPeel(v)
    if v.peeling then
        if valid(v) then syncStamps(v) else finish(v) end
    end
    if not v.root:IsShown() or (v.isSettingsPreview and not v.root:IsVisible()) then
        H.clearWrapperPeel(v)
        return
    end
    local flavor=H.ui.paletteFor(v.deck).artwork
    local geometry=revealGeometry(v)
    local sameBar=v.peelFlavor and v.peelBar==v.settings and v.peelLayout==v.layoutID
    local changed=v.peelFlavor~=flavor or v.peelWrapped~=v.wrapped or (v.wrapped and v.peelSide~=v.side)
    v.peelBar,v.peelLayout,v.peelFlavor=v.settings,v.layoutID,flavor
    v.peelWrapped,v.peelSide=v.wrapped,v.side
    if sameBar and changed and geometry and (started or v.isSettingsPreview)
        and not pending and not loadingScreen and not blocked(v) and v.root:IsVisible() then
        finish(v)
        local run=changeRun()
        begin(v,geometry,run)
        if v.leftBar or v.rightBar then run.extend=true end
        driver:SetScript("OnUpdate",advance)
    end
end
