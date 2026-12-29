local _,H=...
local L=H.L
local edit={active=false,handles={}}
H.editMode=edit

local profiles=H.editProfiles
local placement=profiles.placement
local baseBottomInset=45 -- Blizzard's standard main action bar bottom inset, in UI units.
H.minViewScale, H.maxViewScale, H.viewScaleStep = .5, 1.5, .05

function H.viewPosition(v)
    return placement(v.settings)
end
function H.thumbMode(id)
    local thumb=H.viewSettings(id or H.db.layout).thumb
    return placement(thumb).thumbMode or "attached"
end
function H.setThumbMode(mode)
    local thumb=H.viewSettings(H.db.layout).thumb
    local p=placement(thumb,true)
    p.thumbMode=mode
    return H.changed()
end
local function scaleOwner(settings)
    local id=H.deviceOf(settings)
    local group=H.viewSettings(id)
    if settings==group.thumb and H.thumbMode(id)=="attached" then
        for v in pairs(edit.handles) do
            if v.settings==settings and v.root:IsShown() and v.dockRoot then return v.dockRoot.settings end
        end
    end
    local current=settings
    local seen={}
    while H.widgetHome(group,current) do
        local position=placement(current)
        local parentID=position.dockTo
        if not parentID or (position.dockSide~=-1 and position.dockSide~=1) then break end
        seen[current.id]=true
        local parent
        for _,w in ipairs(group.widgets) do if w.id==parentID then parent=w; break end end
        if not parent or seen[parent.id] or not H.widgetHome(group,parent) then break end
        current=parent
    end
    return current
end
function H.viewScale(settings)
    return placement(scaleOwner(settings)).scale
end
function H.setViewScale(settings,value)
    local p=placement(scaleOwner(settings),true)
    p.scale=math.min(H.maxViewScale,math.max(H.minViewScale,math.floor(value*100+.5)/100))
    H.applyAppearance()
end
local function anchor(v,x,y)
    local root=v.root
    local scale=root:GetScale()
    root:ClearAllPoints()
    root:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/scale,y/scale)
end
local function leftOverhang(v,outer)
    if not v.wrapped or v.side=="right" or (not outer and (v.leftBar or v.refillNeighbor)) then return 0 end
    return (v.layout.mouse or v.layout.family=="tartarus") and H.samplerCuff*v.units or 0
end
local function rightOverhang(v,outer)
    if not outer and (v.rightBar or v.thumbNeighbor) then return 0 end
    if not v.wrapped or v.side=="left" then
        if not v.showArtwork then return 0 end
        -- Preserve the visible edge that projects beyond the last key.
        return (v.layout.isThumb and .45 or v.layout.isRefill and H.refillOverhang or v.layout.rows and .18 or 0)*v.units
    end
    if v.layout.mouse or v.layout.family=="tartarus" then return H.samplerCuff*v.units end
    return (v.layout.wrapWidth-v.layout.width)*v.units
end
-- The secure frame reserves room for the roll even on unwrapped layers.
-- Only the chocolate body and header need to stay inside the screen.
local function extraTitle(v)
    return H.arranging and (v.deviceLive or H.live).headroom==0 and 20 or 0
end
local function verticalBounds(v,scale,screenHeight)
    local half=v.root:GetHeight()/2
    return (half-v.foilOverhang)*scale,screenHeight-(half+extraTitle(v))*scale
end
local function clamp(value,lower,upper)
    if lower>upper then return (lower+upper)/2 end
    return math.max(lower,math.min(upper,value))
end
local function sizeHandle(v)
    local extra=rightOverhang(v)
    v.handle:ClearAllPoints()
    v.handle:SetPoint("TOPLEFT",v.root,"TOPLEFT",-leftOverhang(v),0)
    v.handle:SetPoint("BOTTOMRIGHT",v.root,"BOTTOMRIGHT",extra,v.foilOverhang)
end
local function updateTools(v)
    local scale=v.root:GetScale()
    v.tools:SetScale(1/scale)
    v.sizeLabel:SetText((L("Size %d%%")):format(math.floor(scale*100+.5)))
    v.smaller:SetEnabled(scale>H.minViewScale)
    v.larger:SetEnabled(scale<H.maxViewScale)
    v.undo:SetEnabled(v.before~=nil)
    H.ui.refreshHelp()
end
-- Arrange follows the visible object. The layout grid and screen clamp
-- intentionally let the roll hang over the screen edge. In Arrange the
-- frame encloses it, with a uniform screen-space gap to each gold corner.
local arrangeGap=10
local function arrangeInsets(v)
    local l,r=leftOverhang(v),rightOverhang(v)
    local top,bottom=extraTitle(v),v.foilOverhang
    if v.showArtwork and not v.layout.mouse then
        local d,u=v.layout,v.units
        if v.paperHeader then
            local crimp=(d.rows and .087 or .108)*u
            if v.wrappedLeft then l=l+crimp end
            if v.wrappedRight then r=r+crimp end
            bottom=0
        else
            -- Only the paper uses the tall title allowance. The bare rail
            -- is exactly 20 units high even when normally hidden.
            top=20-v.deviceLive.headroom
        end
        if not v.wrappedLeft and not v.leftBar and not v.refillNeighbor then
            if d.rows and H.biteSide(v,H.ui.paletteFor(v.deck))=="left" then l=-.22*u
            elseif d.rows then l=-(v.paperHeader and d.seam or d.seam-.12)*u
            elseif not v.paperHeader and not d.isThumb then l=-.11*u end
        end
    end
    return l,r,top,bottom
end
local function groupBounds(first,arrange)
    local last=first
    while last.rightBar do last=last.rightBar end
    last=last.thumbNeighbor or last
    local scale=first.barScale
    local leftPad,rightPad=leftOverhang(first),rightOverhang(last)
    local upper,lower=extraTitle(first),first.foilOverhang
    if arrange then
        local a,_,c,d=arrangeInsets(first)
        leftPad,upper,lower=a,c,d
        rightPad=select(2,arrangeInsets(last))
    end
    local left=first.barX-(first.root:GetWidth()/2+leftPad)*scale
    local right=last.barX+(last.root:GetWidth()/2+rightPad)*scale
    local top=first.barY+(first.root:GetHeight()/2+upper)*scale
    local bottom=first.barY-(first.root:GetHeight()/2-lower)*scale
    return left,top,right,bottom
end

-- Use the same footprint as the grid, excluding the temporary Arrange title.
local function alignmentBounds(first)
    local l,t,r,b=groupBounds(first)
    return l,t-extraTitle(first)*first.barScale,r,b
end

-- The view pool can be reassigned during a rebuild. Follow the saved anchor
-- in this Edit Mode profile, even when a different segment is leftmost.
function edit.captureCenters()
    if edit.resize or profiles.isWaiting() then return end
    local centers={}
    for first in pairs(edit.handles) do
        if first.drag then return end
        if first.root:IsShown() and not first.leftBar and not first.refillNeighbor then
            local owner=first.dockRoot
            local p=owner and owner.anchorRecord
            if p and p.x==owner.savedX and p.y==owner.savedY then
                local l,t,r,b=alignmentBounds(first)
                centers[p]={x=(l+r)/2,y=(t+b)/2,left=l-owner.barX,right=r-owner.barX,
                    top=t-owner.barY,bottom=b-owner.barY}
            end
        end
    end
    return centers
end

-- A snapped group has one position, even when Base is attached to a
-- different anchor. Match independent groups by their first shared layer.
local function deviceAnchors(id)
    local group=H.viewSettings(id)
    local fixed=H.layouts[id].mouse and not group.follow
    local anchors={}
    for layer=1,fixed and 1 or #H.layers do
        local bar=H.barForLayer(group,layer)
        if bar then anchors[layer]=fixed and bar or scaleOwner(bar) end
    end
    if group.thumb and H.thumbMode(id)=="detached" then anchors.thumb=group.thumb end
    return anchors
end

function edit.replaceDevice(previous,replacement)
    local centers=edit.captureCenters()
    local before,after=deviceAnchors(previous),deviceAnchors(replacement)
    local used={}
    local function exchange(layer)
        local a,b=before[layer],after[layer]
        if not a or not b or used[a] or used[b] then return end
        used[a],used[b]=true,true
        local source,target=placement(a,true),placement(b,true)
        -- Exchange only the placement in this profile. Leave each device's
        -- docking links, thumb mode and bar settings with its own widgets.
        local center=centers and centers[source]
        source.x,target.x=target.x,source.x
        source.y,target.y=target.y,source.y
        source.scale,target.scale=target.scale,source.scale
        source.centerOnSwap,target.centerOnSwap=target.centerOnSwap,source.centerOnSwap
        if center then
            -- The new footprint is only known after layout, possibly after
            -- combat. Save the normalized group center until that first fit.
            target.x,target.y=center.x/UIParent:GetWidth(),center.y/UIParent:GetHeight()
            target.centerOnSwap=true
        end
    end
    for layer=1,#H.layers do exchange(layer) end
    exchange("thumb")
end

-- Use the same center as the alignment guides, but keep the visible foil
-- and wrapper crimps inside the screen when fitting a replacement.
local function fitReplacement(first,p,w,h)
    local l,t,r,b=alignmentBounds(first)
    local x,y=(l+r)/2,(t+b)/2
    local outerLeft,_,outerRight,outerBottom=groupBounds(first,true)
    l,r=math.min(l,outerLeft),math.max(r,outerRight)
    b,t=math.min(b,outerBottom),t+extraTitle(first)*first.barScale

    -- Keep the chosen scale unless moving alone cannot fit the new group.
    local fit=math.min(w/(r-l),h/(t-b))
    if fit<1 then p.scale=math.max(H.minViewScale,math.floor(p.scale*fit*100)/100) end
    local factor=p.scale/first.barScale
    local cx=clamp(p.x*w,(x-l)*factor,w-(r-x)*factor)
    local cy=clamp(p.y*h,(y-b)*factor,h-(t-y)*factor)
    local bar=first
    while bar do
        bar.barX=cx+(bar.barX-x)*factor
        bar.barY=cy+(bar.barY-y)*factor
        bar.barScale=p.scale
        bar=bar.rightBar or bar.thumbNeighbor
    end
    -- Persist the actual anchor, so subsequent refreshes and reloads are inert.
    local owner=first.dockRoot
    p.x,p.y,p.centerOnSwap=owner.barX/w,owner.barY/h,nil
    owner.savedX,owner.savedY=p.x,p.y
end

-- Resolve attachments first, then move the entire group once. Use the grid's
-- center, so the decorative roll and temporary Arrange title cannot shift it.
local function fitGroup(first,w,h,centers)
    local owner=first.dockRoot
    local p=owner.anchorRecord
    if p.centerOnSwap then return fitReplacement(first,p,w,h) end
    local old=centers and centers[p]
    local l,t,r,b=alignmentBounds(first)
    -- Compare extents relative to the anchor. A normal refresh must not
    -- bake a temporary screen clamp into the player's saved position.
    local keepX=old and (math.abs(l-owner.barX-old.left)>.001
        or math.abs(r-owner.barX-old.right)>.001)
    local keepY=old and (math.abs(t-owner.barY-old.top)>.001
        or math.abs(b-owner.barY-old.bottom)>.001)
    local dx=keepX and old.x-(l+r)/2 or 0
    local dy=keepY and old.y-(t+b)/2 or 0
    if r-l<=w then dx=clamp(dx,-l,w-r) end
    dy=clamp(first.barY+dy,verticalBounds(first,first.barScale,h))-first.barY
    local bar=first
    while bar do
        bar.barX,bar.barY=bar.barX+dx,bar.barY+dy
        bar=bar.rightBar or bar.thumbNeighbor
    end
    -- A height adjustment can turn the initial bottom anchor into a fixed
    -- position. Keep the default bottom inset until the height changes.
    if keepX and math.abs(dx)>.001 then p.x=owner.barX/w end
    if keepY and math.abs(dy)>.001 then p.y=owner.barY/h end
    owner.savedX,owner.savedY=p.x,p.y
end

-- Each profile stores a directed attachment to a stable bar ID. Resolve the
-- chain from its stationary anchor so a resolution or scale change keeps the
-- key pitch exact. Hidden members fall back to their last free placement.
local function positionDevice(deviceID,saveFallback,centers)
    if InCombatLockdown() or not H.live then return end
    local byID,thumb={},nil
    local ordered=H.viewSettings(deviceID).widgets
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    for v in pairs(edit.handles) do
        if v.layoutID==deviceID then
            v.leftBar,v.rightBar,v.dockRoot,v.dockParent=nil,nil,nil,nil
            v.refillNeighbor,v.thumbNeighbor=nil,nil
            if v.root:IsShown() then
                if v.isThumb then thumb=v else byID[v.settings.id]=v end
            end
        end
    end
    local visiting={}
    local function resolve(v)
        if v.dockRoot then return end
        visiting[v]=true
        local p=placement(v.settings)
        v.anchorRecord=p
        local drag=v.drag
        local parent,side=not v.isThumb and byID[p.dockTo],p.dockSide
        v.barScale=p.scale
        v.barX=p.x*w
        v.barY=p.y=="BOTTOM" and baseBottomInset+v.root:GetHeight()*p.scale/2 or p.y*h
        local r=edit.resize
        if r and r.owner==v then
            v.barScale=r.scale
            v.barX,v.barY=r.fixedX+r.dx*r.scale,r.fixedY+r.dy*r.scale
        end
        if drag then
            if v.layout.family=="tartarus" then parent,side=nil,nil else parent,side=drag.target,drag.side end
            v.barX,v.barY=drag.x,drag.y
        end
        if parent and not visiting[parent] and (side==1 or side==-1) then
            resolve(parent)
            local left,right=v,parent
            if side==1 then left,right=parent,v end
            if not left.rightBar and not right.leftBar then
                left.rightBar,right.leftBar=right,left
                v.dockRoot,v.dockParent=parent.dockRoot,parent
                v.barScale=parent.barScale
                v.barX=parent.barX+side*v.layout.dockPitch*v.units*v.barScale
                v.barY=parent.barY
            end
        end
        v.dockRoot=v.dockRoot or v
        visiting[v]=nil
    end
    for _,settings in ipairs(ordered) do
        local v=byID[settings.id]
        if v then resolve(v) end
    end
    -- A pending plate change can leave the old mouse on screen for one
    -- positioning pass after its saved widgets have moved to the new plate.
    for _,v in pairs(byID) do if not v.dockRoot then resolve(v) end end
    local thumbParent
    if thumb and H.thumbMode(deviceID)=="attached" and not thumb.drag then
        local p=placement(thumb.settings)
        thumbParent=byID[p.dockTo] or byID[ordered[1].id]
        while thumbParent and thumbParent.rightBar do thumbParent=thumbParent.rightBar end
    end
    if thumb then
        resolve(thumb)
        if thumbParent then
            thumb.refillNeighbor,thumbParent.thumbNeighbor=thumbParent,thumb
            thumb.dockParent,thumb.dockRoot=thumbParent,thumbParent.dockRoot
            thumb.barScale,thumb.barY=thumbParent.barScale,thumbParent.barY
            thumb.barX=thumbParent.barX+(thumb.root:GetWidth()+thumbParent.root:GetWidth())*thumb.barScale/2
        end
        thumb.thumbAttached=thumbParent~=nil
        byID[thumb.settings.id]=thumb
    end
    for _,v in pairs(byID) do
        if not v.leftBar and not v.refillNeighbor then fitGroup(v,w,h,centers) end
    end
    local base=ordered[1] and byID[ordered[1].id]
    for _,v in pairs(byID) do
        local extra=rightOverhang(v)
        if v.root.SetClampRectInsets then v.root:SetClampRectInsets(-leftOverhang(v),extra,-extraTitle(v),v.foilOverhang) end
        v.root:SetClampedToScreen(not (v.leftBar or v.rightBar or v.thumbAttached))
        v.root:SetScale(v.barScale); anchor(v,v.barX,v.barY)
        H.setBarJoins(v,v.leftBar or v.refillNeighbor,v.rightBar or v.thumbNeighbor)
        H.refreshGroupCaption(v,base)
        if saveFallback and v.dockParent then
            local p=placement(v.settings,true)
            p.x,p.y=v.barX/w,v.barY/h
        end
        if v.tools then sizeHandle(v); updateTools(v) end
    end
end
function H.positionBars(saveFallback,centers)
    if InCombatLockdown() or not H.live then return end
    for _,id in ipairs(H.live.order or {H.db.layout}) do positionDevice(id,saveFallback,centers) end
    H.updateWrapHems()
    H.refreshTitleBars()
    edit.refreshArrangeFrames()
end
function H.saveViewPosition(v,x,y)
    local p=placement(v.settings,true)
    p.x,p.y=x/UIParent:GetWidth(),y/UIParent:GetHeight()
    p.dockTo,p.dockSide=nil,nil
    H.positionBars(true)
end
function H.resetEditPositions()
    -- Reset also removes joins. Do not preserve the old group's midpoint
    -- when its anchor already happens to have the default coordinates.
    for v in pairs(edit.handles) do
        if v.layoutID==H.db.layout then v.anchorRecord=nil end
    end
    local settings=H.viewSettings(H.db.layout)
    if settings.thumb then
        local p=placement(settings.thumb,true)
        p.x,p.y,p.thumbMode,p.dockTo,p.dockSide,p.centerOnSwap=.76,.24,nil,nil,nil,nil
    end
    for _,w in ipairs(settings.widgets) do
        local p=placement(w,true)
        p.x,p.y=H.defaultPosition(w.slot)
        p.dockTo,p.dockSide,p.centerOnSwap=nil,nil,nil
    end
end
local function unselect()
    if edit.selected then
        edit.selected.tools:Hide()
        if edit.active and not InCombatLockdown() then edit.selected.handle:ShowHighlighted() end
        edit.selected=nil
    end
end
local function choose(v)
    unselect(); edit.selected=v
    v.handle:ShowSelected(); updateTools(v); v.tools:Show()
end
local function cursor()
    local x,y=GetCursorPosition()
    local scale=UIParent:GetEffectiveScale()
    return x/scale,y/scale
end
-- A drag previews one scale on the whole chain. Only the anchor's placement
-- is written on release, so a profile change or combat can discard the preview.
-- A carried shortcut takes priority over every grip. Use a single cursor
-- owner so crossing a corner never clears the icon or a native pickup.
local hoveredGrip,activeCursor
function edit.refreshCursor()
    local grip=edit.resize and edit.resize.grip or hoveredGrip
    local texture=H.shortcutCursor()
    if not texture and grip and H.canArrangeBars() and grip:IsVisible() and not InCombatLockdown()
        and not H.isDraggingAbility() and not GetCursorInfo() then
        texture=grip.cursorTexture
    end
    if texture~=activeCursor then
        activeCursor=texture
        SetCursor(texture)
    end
end
local function enterGrip(grip)
    hoveredGrip=grip
    edit.refreshCursor()
end
local function leaveGrip(grip)
    if hoveredGrip==grip then
        hoveredGrip=nil
        edit.refreshCursor()
    end
end

function H.cancelArrangeResize(keepHover)
    local r=edit.resize
    edit.resize=nil
    if not keepHover then hoveredGrip=nil end
    edit.refreshCursor()
    if not r then return end
    r.grip:SetScript("OnUpdate",nil)
    r.grip.readout:Hide()
    if InCombatLockdown() then H.pending=true end
    H.resetArrangeTimeout()
end

local function resizeGroup(grip,finish)
    local r=edit.resize
    if not r or r.grip~=grip then return end
    if InCombatLockdown() or not H.canArrangeBars() then H.cancelArrangeResize(); return end
    local x,y=cursor()
    -- Project onto the signed diagonal from the opposite, stationary corner.
    local scale=r.start+((x-r.x)*r.width+(y-r.y)*r.height)/(r.width^2+r.height^2)
    if IsControlKeyDown() then scale=math.floor(scale/H.viewScaleStep+.5)*H.viewScaleStep end
    scale=clamp(scale,H.minViewScale,H.maxViewScale)
    if scale~=r.scale then
        r.scale=scale
        grip.readout.text:SetText(L("Size %d%%"):format(math.floor(scale*100+.5)))
        H.positionBars()
    end
    if finish then
        if r.scale~=r.start then
            local owner=r.owner
            local p=placement(owner.settings,true)
            p.scale=r.scale
            p.x,p.y=owner.barX/UIParent:GetWidth(),owner.barY/UIParent:GetHeight()
        end
        H.cancelArrangeResize(true)
        H.positionBars(true)
        H.refreshEditor()
    end
end

local function beginResize(first,grip)
    if not H.canArrangeBars() or edit.resize or InCombatLockdown() or H.isDraggingAbility() or GetCursorInfo() then return end
    if GameTooltip:GetOwner()==grip then GameTooltip:Hide() end
    local left,top,right,bottom=groupBounds(first,true)
    local anchor,scale=first.dockRoot,first.barScale
    local x,y=cursor()
    local fixedX=grip.xSign>0 and left or right
    local fixedY=grip.ySign>0 and bottom or top
    edit.resize={first=first,owner=anchor,grip=grip,start=scale,scale=scale,x=x,y=y,
        width=grip.xSign*(right-left)/scale,height=grip.ySign*(top-bottom)/scale,
        fixedX=fixedX,fixedY=fixedY,dx=(anchor.barX-fixedX)/scale,dy=(anchor.barY-fixedY)/scale}
    edit.refreshCursor()
    grip.readout:ClearAllPoints()
    grip.readout:SetPoint(grip.corner,grip,grip.corner,-grip.xSign*16,-grip.ySign*16)
    grip.readout.text:SetText(L("Size %d%%"):format(math.floor(scale*100+.5)))
    grip.readout:Show()
    grip:SetScript("OnUpdate",function(self) resizeGroup(self,false) end)
    H.resetArrangeTimeout()
end

local function newArrangeFrame(first)
    -- Keep the gold handles and size readout outside the HUD's final fade.
    local f=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(first.root:GetFrameLevel()+20)
    first.root:HookScript("OnHide",function() f:Hide() end)
    f:EnableMouse(false)
    local white="Interface\\Buttons\\WHITE8X8"
    f:SetBackdrop({edgeFile=white,edgeSize=3})
    f:SetBackdropBorderColor(.19,.085,.035,.93)
    local gold=CreateFrame("Frame",nil,f,"BackdropTemplate")
    gold:EnableMouse(false)
    gold:SetPoint("TOPLEFT",1,-1); gold:SetPoint("BOTTOMRIGHT",-1,1)
    gold:SetBackdrop({edgeFile=white,edgeSize=1})
    gold:SetBackdropBorderColor(1,.77,.31,1)
    local readout=CreateFrame("Frame",nil,f,"BackdropTemplate")
    readout:SetSize(112,24)
    readout:SetBackdrop({edgeFile=white,bgFile=white,edgeSize=1})
    readout:SetBackdropColor(.16,.07,.035,.97); readout:SetBackdropBorderColor(1,.84,.43,1)
    readout.text=H.ui.text(readout,0,0,112,24,13,"hudInk","","CENTER")
    readout:EnableMouse(false); readout:Hide()
    -- Keep the plain gold border in abilities-only mode as an unlock cue.
    local corners=CreateFrame("Frame",nil,gold)
    corners:SetAllPoints(); corners:EnableMouse(false)
    f.corners=corners
    f.grips={}
    for _,corner in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
        local grip=CreateFrame("Button",nil,corners)
        f.grips[corner]=grip
        grip.corner,grip.readout=corner,readout
        grip.xSign=corner:find("RIGHT") and 1 or -1
        grip.ySign=corner:find("TOP") and 1 or -1
        -- .crosshair centers the arrow on the pointer's existing click point.
        grip.cursorTexture=grip.xSign==grip.ySign and [[Interface\Cursor\UI-Cursor-SizeLeft.crosshair]]
            or [[Interface\Cursor\UI-Cursor-SizeRight.crosshair]]
        grip:SetPoint(corner,gold,corner)
        -- Keep the corner artwork above the keys, but hit-test it underneath
        -- their drop targets. At small scales the last key can reach a corner.
        grip:SetFrameLevel(first.deck:GetFrameLevel())
        grip:SetSize(15,15)
        for _,horizontal in ipairs({true,false}) do
            local stripe=corners:CreateTexture(nil,"ARTWORK")
            stripe:SetPoint(corner); stripe:SetSize(horizontal and 13 or 3,horizontal and 3 or 13)
            stripe:SetColorTexture(1,.9,.58,1)
            grip:HookScript("OnEnter",function() stripe:SetColorTexture(1,1,.9,1) end)
            grip:HookScript("OnLeave",function() stripe:SetColorTexture(1,.9,.58,1) end)
        end
        grip:HookScript("OnEnter",enterGrip)
        grip:HookScript("OnLeave",leaveGrip)
        grip:HookScript("OnHide",function(self)
            if edit.resize and edit.resize.grip==self then H.cancelArrangeResize()
            else leaveGrip(self) end
        end)
        grip:RegisterForDrag("LeftButton")
        grip:SetScript("OnDragStart",function(self) beginResize(first,self) end)
        grip:SetScript("OnDragStop",function(self) resizeGroup(self,true) end)
        H.ui.help(grip,L("Bar size"),L("Drag any gold corner to resize the group. Hold Ctrl for 5% steps."))
    end
    return f
end

function edit.refreshArrangeFrames()
    for v in pairs(edit.handles) do
        if v.moveSurface and v.moveSurface:IsShown() and v.root:IsShown() then
            local left,right,upper,lower=arrangeInsets(v)
            local pad=arrangeGap/v.barScale
            -- Cover the entire group background, including the joined edges.
            v.moveSurface:SetPoint("TOPLEFT",v.root,"TOPLEFT",-left-pad,upper+pad)
            v.moveSurface:SetPoint("BOTTOMRIGHT",v.root,"BOTTOMRIGHT",right+pad,lower-pad)
        end
        local f=v.arrangeFrame
        if H.arranging and v.root:IsShown() and not v.leftBar and not v.refillNeighbor and not InCombatLockdown() then
            if not f then f=newArrangeFrame(v); v.arrangeFrame=f end
            f.corners:SetShown(H.canArrangeBars())
            local left,top,right,bottom=groupBounds(v,true)
            local scale=v.barScale
            -- Inset the border at the screen edge so all four corners stay reachable.
            local x,y=math.max(0,left-arrangeGap),math.min(UIParent:GetHeight(),top+arrangeGap)
            local rootLeft=v.barX-v.root:GetWidth()*scale/2
            local rootTop=v.barY+v.root:GetHeight()*scale/2
            f:SetPoint("TOPLEFT",v.root,"TOPLEFT",x-rootLeft,y-rootTop)
            f:SetSize(math.min(UIParent:GetWidth(),right+arrangeGap)-x,y-math.max(0,bottom-arrangeGap))
            f:Show()
        elseif f then f:Hide() end
    end
end

local function gridSpacing()
    local grid=EditModeManagerFrame and EditModeManagerFrame.Grid
    if grid and grid.gridSpacing and grid.gridSpacing>0 then return grid.gridSpacing end
    if C_EditMode and C_EditMode.GetAccountSettings and Enum.EditModeAccountSetting then
        for _,s in ipairs(C_EditMode.GetAccountSettings() or {}) do
            if s.setting==Enum.EditModeAccountSetting.GridSpacing and s.value>0 then return s.value end
        end
    end
end
local function gridCoordinate(value,origin,step,lower,upper)
    if lower>upper then return (lower+upper)/2 end
    local first=math.ceil((lower-origin)/step)
    local last=math.floor((upper-origin)/step)
    if first>last then return math.max(lower,math.min(upper,value)) end
    local cell=math.floor((value-origin)/step+.5)
    return origin+step*math.max(first,math.min(last,cell))
end
-- Project only the segments that travel with the dragged bar. When pulling a
-- child free, its old neighbours stay behind and its outer wrappers return.
local function movingWidths(v,scale)
    local left,right=v,v
    local low,high=v.root:GetWidth()/2,v.root:GetWidth()/2
    local pitch=v.layout.dockPitch*v.units
    while left.leftBar and left.leftBar.dockParent==left do left=left.leftBar; low=low+pitch end
    while right.rightBar and right.rightBar.dockParent==right do right=right.rightBar; high=high+pitch end
    if right.thumbNeighbor then
        right=right.thumbNeighbor
        high=high+right.root:GetWidth()
    end
    return (low+leftOverhang(left,true))*scale,(high+rightOverhang(right,true))*scale
end
local captureRadius,releaseRadius,epsilon=8,11,.001
local function newGuide(vertical)
    local guide=CreateFrame("Frame",nil,UIParent)
    guide:SetFrameStrata("HIGH")
    guide:EnableMouse(false)
    local edge=guide:CreateTexture(nil,"BACKGROUND")
    local x,y=vertical and 1 or 0,vertical and 0 or 1
    edge:SetPoint("TOPLEFT",-x,y); edge:SetPoint("BOTTOMRIGHT",x,-y)
    edge:SetColorTexture(.12,.06,.02,.48)
    local line=guide:CreateTexture(nil,"ARTWORK")
    line:SetAllPoints(); line:SetColorTexture(1,.83,.43,.93)
    return guide
end

-- Compare like edges and midpoints. Only the first segment of a stationary
-- group contributes, so a bar can't attract its own children or thumb bar.
local function alignment(v,vertical,lo,hi,held)
    local shift,mark,spanMin,spanMax,rank
    for other in pairs(edit.handles) do
        if other.layoutID==v.layoutID and other.root:IsVisible() and other.dockRoot~=v.dockRoot
            and not other.leftBar and not other.refillNeighbor then
            local l,t,r,b=alignmentBounds(other)
            local a,z,from,to=l,r,b,t
            if not vertical then a,z,from,to=b,t,l,r end
            -- Prefer a single center line when equally sized bars match on all three.
            for i=1,3 do
                local target=i==1 and (a+z)/2 or i==2 and a or z
                local delta=target-(i==1 and (lo+hi)/2 or i==2 and lo or hi)
                local distance=math.abs(delta)
                if distance<=(target==held and releaseRadius or captureRadius) then
                    if not shift or distance<math.abs(shift)-epsilon or
                        (math.abs(distance-math.abs(shift))<epsilon and (i<rank or i==rank and target<mark)) then
                        shift,mark,spanMin,spanMax,rank=delta,target,from,to,i
                    elseif i==rank and math.abs(target-mark)<epsilon then
                        spanMin,spanMax=math.min(spanMin,from),math.max(spanMax,to)
                    end
                end
            end
        end
    end
    return shift,mark,spanMin,spanMax
end

local function showAlignment(v,vertical,lo,hi,from,to)
    local key=vertical and "xGuide" or "yGuide"
    local line=edit[key]
    local delta,mark,start,finish=alignment(v,vertical,lo,hi)
    if not delta or math.abs(delta)>epsilon or (vertical and v.drag.centered) then
        if line then line:Hide() end
        return
    end
    if not line then line=newGuide(vertical); edit[key]=line end
    start,finish=math.min(start,from)-8,math.max(finish,to)+8
    local mid,length=(start+finish)/2,finish-start
    line:ClearAllPoints()
    line:SetPoint("CENTER",UIParent,"BOTTOMLEFT",vertical and mark or mid,vertical and mid or mark)
    line:SetSize(vertical and 2 or length,vertical and length or 2)
    line:Show()
    return mark
end

-- Check the final position after docking and screen clamping before drawing.
local function updateGuides(v)
    local first=v.refillNeighbor or v
    while first.leftBar do first=first.leftBar end
    local left,top,right,bottom=alignmentBounds(first)
    local centered=math.abs(left+right-UIParent:GetWidth())<epsilon
    v.drag.centered=centered
    local guide=edit.centerGuide
    if centered and not guide then
        guide=newGuide(true)
        edit.centerGuide=guide
        guide:SetPoint("TOP",UIParent,"TOP")
        guide:SetPoint("BOTTOM",UIParent,"BOTTOM")
        guide:SetWidth(2)
    end
    if guide and guide:IsShown()~=centered then guide:SetShown(centered) end
    v.drag.alignX=showAlignment(v,true,left,right,bottom,top)
    v.drag.alignY=showAlignment(v,false,bottom,top,left,right)
end

local function coordinates(v,x,y,snap,align)
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    local scale=placement(v.settings).scale
    local bottom,top=verticalBounds(v,scale,h)
    local low,high=movingWidths(v,scale)
    -- Align the center of the scaled bar, not the anchor frame. The foil
    -- below the bar and a temporary Arrange title are outside its play area.
    local dx,dy=(high-low)/2,v.foilOverhang*scale/2
    local step=snap and gridSpacing()
    local ox,oy=w/2,h/2
    local grid=EditModeManagerFrame and EditModeManagerFrame.Grid
    if step and grid and grid.GetCenter then
        local cx,cy=grid:GetCenter()
        if cx and cy then
            local ratio=grid:GetEffectiveScale()/UIParent:GetEffectiveScale()
            ox,oy,step=cx*ratio,cy*ratio,step*ratio
        end
    end
    local function place(value,origin,center,lower,upper,radius,vertical)
        -- Even a custom grid with an offset origin must allow screen center.
        if v.drag and not IsAltKeyDown() and math.abs(value-center)<=(step and step/2 or radius) then
            return clamp(center,lower,upper)
        end
        if align then
            local far=vertical and high or v.root:GetHeight()*scale/2
            local shift=alignment(v,vertical,value-lower,value+far,v.drag[vertical and "alignX" or "alignY"])
            if shift then return clamp(value+shift,lower,upper) end
        end
        if step then return gridCoordinate(value,origin,step,lower,upper) end
        return clamp(value,lower,upper)
    end
    -- On free drags, give the vertical guide a little extra release room
    -- so small hand movements along it won't make the line flicker.
    local radius=v.drag and v.drag.centered and releaseRadius or captureRadius
    return place(x,ox-dx,w/2-dx,low,w-high,radius,true),place(y,oy-dy,h/2-dy,bottom,top,5,false)
end
local function contactDistance(v,other,sign,freeScale,pitch)
    local layout=v.layout
    -- An already attached bar can be pulled directly away from its molded seam.
    if v.before.dockTo==other.settings.id and v.before.dockSide==sign then return pitch end
    local left,right,leftScale,rightScale=other,v,other.barScale,freeScale
    if sign==-1 then left,right,leftScale,rightScale=v,other,freeScale,other.barScale end
    if layout.family=="tartarus" then
        local a=left.showArtwork and left.wrappedRight and leftScale or 0
        local b=right.showArtwork and right.wrappedLeft and rightScale or 0
        return pitch+H.samplerCuff*v.units*(a+b)
    end
    if not left.showArtwork or not left.wrapped or left.side=="left" then return pitch end
    local inset=right.wrapped and right.side~="right" and .021 or layout.seam-.12
    local half=layout.width/2
    return math.max(pitch,((layout.wrapWidth-.021-half)*leftScale+(half-inset)*rightScale)*v.units)
end
local function snapTarget(v,x,y)
    if IsAltKeyDown() then return end
    local best,side,distance
    local freeScale=placement(v.settings).scale
    for other in pairs(edit.handles) do
        if other~=v and other.layoutID==v.layoutID and other.root:IsShown() and (other.layout==v.layout or v.isThumb and other.layout.family=="tartarus")
            and not other.isThumb and other.barX then
            local ancestor=other
            while ancestor and ancestor~=v do ancestor=ancestor.dockParent end
            if not ancestor then
                local pitch=(v.isThumb and (other.layout.width+v.layout.width)/2 or v.layout.dockPitch)*v.units*other.barScale
                local delta=math.abs(other.barScale-freeScale)
                local reach=18*other.barScale+v.root:GetWidth()*delta/2
                local rise=(v.layout.family=="tartarus" and v.root:GetHeight()*.38 or 16)*other.barScale+v.root:GetHeight()*delta/2
                for _,sign in ipairs({-1,1}) do
                    local port,inside=other.rightBar,v.leftBar
                    if sign==-1 then port,inside=other.leftBar,v.rightBar end
                    local separation=sign*(x-other.barX)
                    local contact=contactDistance(v,other,sign,freeScale,pitch)
                    local dx,dy=math.max(0,pitch-separation,separation-contact),y-other.barY
                    local d=dx*dx+dy*dy
                    if (not v.isThumb or sign==1) and (not port or port==v) and (not inside or inside==v.dockParent)
                        and math.abs(dx)<=reach and math.abs(dy)<=rise and (not distance or d<distance) then
                        best,side,distance=other,sign,d
                    end
                end
            end
        end
    end
    return best,side
end
-- A refill previews the exact footprint across a visible receiving edge.
-- Neither the saved link nor the stationary bars move until release.
local ghost
local function receivingEdges(moving)
    for v in pairs(edit.handles) do
        local eligible=moving and v~=moving and v.layoutID==moving.layoutID and v.layout and v.layout.family=="tartarus" and not v.isThumb and v.root:IsVisible()
        local ancestor=v
        while eligible and ancestor do
            if ancestor==moving then eligible=false end
            ancestor=ancestor.dockParent
        end
        if eligible and not v.snapEdges then
            v.snapEdges={}
            for _,edge in ipairs({"LEFT","RIGHT"}) do
                local t=v.root:CreateTexture(nil,"OVERLAY")
                t:SetColorTexture(1,.83,.44,.88)
                t:SetWidth(3); t:SetPoint("TOP"..edge,v.root,"TOP"..edge,0,-2)
                t:SetPoint("BOTTOM"..edge,v.root,"BOTTOM"..edge,0,2)
                v.snapEdges[edge]=t
            end
        end
        if v.snapEdges then
            for side,tex in pairs(v.snapEdges) do
                local left=side=="LEFT"
                local x=v.showArtwork and (left and v.wrappedLeft and -1 or not left and v.wrappedRight and 1 or 0)*H.samplerCuff*v.units or 0
                tex:ClearAllPoints()
                tex:SetPoint("TOP"..side,v.root,"TOP"..side,x,-2)
                tex:SetPoint("BOTTOM"..side,v.root,"BOTTOM"..side,x,2)
            end
            v.snapEdges.LEFT:SetShown(eligible and not moving.isThumb and (not v.leftBar or v.leftBar==moving))
            v.snapEdges.RIGHT:SetShown(eligible and (not v.rightBar or v.rightBar==moving))
        end
    end
end
local function showPreview(v,target,side)
    if not target then if ghost then ghost:Hide() end; return end
    if not ghost then
        ghost=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
        ghost:SetFrameStrata("DIALOG"); ghost:EnableMouse(false)
        local white="Interface\\Buttons\\WHITE8X8"
        ghost:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=2})
        ghost:SetBackdropColor(.96,.71,.34,.16); ghost:SetBackdropBorderColor(1,.85,.54,.95)
    end
    ghost:SetSize(v.root:GetWidth(),v.root:GetHeight())
    ghost:SetScale(target.barScale)
    ghost:ClearAllPoints()
    ghost:SetPoint(side==1 and "LEFT" or "RIGHT",target.root,side==1 and "RIGHT" or "LEFT")
    ghost:Show()
end
local function dragPosition(v)
    local drag=v.drag
    local x,y=cursor()
    x,y=x+drag.dx,y+drag.dy
    local grid=IsControlKeyDown()
    local target,side
    if not grid then target,side=snapTarget(v,x,y) end
    local align=not grid and not target and not IsAltKeyDown()
    local nativeGrid=edit.active and align and EditModeManagerFrame and EditModeManagerFrame:IsSnapEnabled()
    local detached=align and v.dockParent
    local rawX,rawY=x,y
    x,y=coordinates(v,x,y,grid or nativeGrid,align)
    if drag.x==x and drag.y==y and drag.target==target and drag.side==side then return false end
    if v.layout.family=="tartarus" then
        showPreview(v,target,side)
    elseif target~=drag.target or side~=drag.side then
        if drag.target then H.playBarSound("fracture") end
        if target then H.playBarSound("snap") end
    end
    drag.x,drag.y,drag.target,drag.side=x,y,target,side
    if detached then
        -- Only on separation, resolve the restored wrappers and thumb position
        -- so the former group is available as a target on this same frame.
        H.positionBars()
        drag.x,drag.y=coordinates(v,rawX,rawY,nativeGrid,true)
    end
    return true
end
local function stop(v,commit)
    local drag=v.drag
    if not drag then return end
    drag.surface:SetScript("OnUpdate",nil)
    drag.surface.dragOwner=nil
    if edit.centerGuide then edit.centerGuide:Hide() end
    if edit.xGuide then edit.xGuide:Hide() end
    if edit.yGuide then edit.yGuide:Hide() end
    if ghost then ghost:Hide() end
    receivingEdges(nil)
    if InCombatLockdown() then v.drag=nil; H.pending=true; return end
    if commit then
        dragPosition(v)
        local p=placement(v.settings,true)
        p.x,p.y=drag.x/UIParent:GetWidth(),drag.y/UIParent:GetHeight()
        if v.layout.family=="tartarus" then
            if drag.target~=drag.original then
                if drag.original then H.playBarSound("fracture") end
                if drag.target then H.playBarSound("snap") end
            end
            if v.isThumb then p.thumbMode=drag.target and "attached" or "detached" end
        end
        p.dockTo,p.dockSide=drag.target and drag.target.settings.id,drag.side
    end
    if ghost then ghost:Hide() end
    v.drag=nil
    H.resetArrangeTimeout()
    H.positionBars(commit)
    if v.isThumb and commit then H.refreshEditor() end
end
local function cancelBackgroundDrag(v)
    local owner=v.moveSurface and v.moveSurface.dragOwner
    if owner then stop(owner,false) end
end
function H.releaseEditView(v)
    cancelBackgroundDrag(v)
    if edit.resize and (edit.resize.owner==v or edit.resize.first==v) then H.cancelArrangeResize() end
    if edit.selected==v then unselect() end
    if v.drag then stop(v,false) end
    v.before=nil
end
local function remember(v,owner)
    owner=owner or v.settings
    local p=placement(owner)
    v.before={owner=owner,thumbMode=p.thumbMode,x=p.x,y=p.y,scale=p.scale,dockTo=p.dockTo,dockSide=p.dockSide}
    if v.tools then updateTools(v) end
    return p
end
local function start(v,surface)
    if InCombatLockdown() or edit.resize or v.drag then return end
    if surface==v.handle then
        choose(v)
    elseif not H.canArrangeBars() or H.isDraggingAbility() or GetCursorInfo() then
        return
    end
    if GameTooltip:GetOwner()==surface then GameTooltip:Hide() end
    local x,y=cursor(); remember(v)
    surface.dragOwner=v
    v.drag={surface=surface,dx=v.barX-x,dy=v.barY-y,x=v.barX,y=v.barY,original=v.dockParent,target=v.dockParent,side=v.isThumb and 1 or placement(v.settings).dockSide}
    H.resetArrangeTimeout()
    if v.layout.family=="tartarus" then receivingEdges(v) end
    updateGuides(v)
    surface:SetScript("OnUpdate",function()
        if InCombatLockdown() then stop(v,false); return end
        if dragPosition(v) then
            H.positionBars()
            updateGuides(v)
        end
    end)
end
function H.enableTitleDrag(v,enabled)
    if v.titleDraggable==enabled then return end
    v.titleDraggable=enabled
    local header=v.header
    header:EnableMouse(enabled)
    if header.SetMouseMotionEnabled then header:SetMouseMotionEnabled(true) end
    if enabled then
        if not v.moveSurface then
            -- Sit behind the key targets and title controls, even on a neighbouring
            -- segment whose staggered rows extend into this segment's rectangle.
            local surface=CreateFrame("Frame",nil,v.root)
            v.moveSurface=surface
            surface:SetFrameLevel(v.root:GetFrameLevel())
            surface:EnableMouse(true)
            surface:RegisterForDrag("LeftButton")
            -- Move the anchor even when grabbing a child or its attached thumb bar.
            -- A snap preview can change dockRoot before the mouse is released.
            surface:SetScript("OnDragStart",function() start(v.dockRoot or v,surface) end)
            surface:SetScript("OnDragStop",function()
                if surface.dragOwner then stop(surface.dragOwner,true) end
            end)
            H.registerDragSurface(surface)
        end
        v.moveSurface:Show()
        header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart",function() start(v,header) end)
        header:SetScript("OnDragStop",function() stop(v,true) end)
    else
        cancelBackgroundDrag(v)
        if v.drag and v.drag.surface~=v.handle then stop(v,false) end
        if v.moveSurface then v.moveSurface:Hide() end
        header:RegisterForDrag()
        header:SetScript("OnDragStart",nil); header:SetScript("OnDragStop",nil)
    end
end
local function nudge(v,dx,dy)
    if InCombatLockdown() then return end
    local root=v.dockRoot or v
    remember(v,root.settings)
    H.saveViewPosition(root,coordinates(root,root.barX+dx,root.barY+dy,false))
end
local function resize(v,step)
    if InCombatLockdown() then return end
    remember(v,scaleOwner(v.settings))
    H.setViewScale(v.settings,v.root:GetScale()+step)
end
local function handle(v)
    local b=CreateFrame("Frame",nil,v.root,"EditModeSystemSelectionTemplate")
    v.handle=b; sizeHandle(v)
    b:SetSystem({GetSystemName=function()
        return "ChocolateBars / "..H.deviceName(H.layouts[v.layoutID]).." / "..v.widgetName
    end})
    b:SetScript("OnMouseDown",function(_,key) if key=="LeftButton" then choose(v) end end)
    b:SetScript("OnDragStart",function() start(v,b) end)
    b:SetScript("OnDragStop",function() stop(v,true) end)
    H.ui.help(b,L("Move ChocolateBars"),L("Drag near either end of another ChocolateBars bar to snap them together. Move the anchor bar to move the group. Pull an attached bar away to separate it. Hold Ctrl to follow the global Edit Mode grid, or Alt to place freely. Use the toolbar for size, fine movement and Undo.")
        .." "..L("Gold guides help you line up bar edges and centers."))
    b:Hide()
    local f=CreateFrame("Frame",nil,b,"BackdropTemplate")
    v.tools=f; H.ui.surfaceFrame(f,"deep"); f:SetSize(315,30); f:SetPoint("BOTTOM",b,"TOP",0,3)
    f:SetClampedToScreen(true)
    for i,op in ipairs({{6,-1,0,L("left")},{2,1,0,L("right")},{0,0,1,L("up")},{4,0,-1,L("down")}}) do
        local b=H.ui.button(f,3+(i-1)*26,3,24,24,"",function() nudge(v,op[2],op[3]) end)
        H.ui.help(b,H.F("Nudge {1}",op[4]),H.F("Move this bar one UI unit {1} in the current Edit Mode profile. Use repeated clicks for precise placement or drag the bar for larger moves.",op[4]))
        local arrow=H.ui.image(b,"Directions",2,2,20,20)
        H.ui.setDirection(arrow,op[1],"secondary")
    end
    v.smaller=H.ui.button(f,113,3,24,24,"-",function() resize(v,-H.viewScaleStep) end)
    H.ui.help(v.smaller,L("Decrease bar size"),L("Shrink this bar by 5 percentage points in the current Edit Mode profile. Keys, icons and cooldown numbers scale together. The minimum size is 50%."))
    v.sizeLabel=H.ui.text(f,138,3,75,24,13,"ink","","CENTER")
    v.larger=H.ui.button(f,214,3,24,24,"+",function() resize(v,H.viewScaleStep) end)
    H.ui.help(v.larger,L("Increase bar size"),L("Enlarge this bar by 5 percentage points in the current Edit Mode profile. Keys, icons and cooldown numbers scale together. The maximum size is 150%."))
    v.undo=H.ui.button(f,247,3,64,24,L("Undo"),function()
        if v.before and not InCombatLockdown() then
            local p=placement(v.before.owner,true)
            p.x,p.y,p.scale=v.before.x,v.before.y,v.before.scale
            p.dockTo,p.dockSide,p.thumbMode=v.before.dockTo,v.before.dockSide,v.before.thumbMode
            v.before=nil
            H.positionBars(true)
        end
    end,nil,function()
        return v.before and L("Restore the position and size this bar had before your most recent drag, nudge or resize in Edit Mode.") or L("Move or resize this bar in Edit Mode to enable Undo for the most recent adjustment.")
    end)
    updateTools(v)
    f:Hide()
end
function H.editView(v)
    edit.handles[v]=true
    if edit.active and not InCombatLockdown() then
        if not v.handle then handle(v) end
        v.handle:ShowHighlighted()
    end
end
function H.endEditing()
    edit.active=false
    unselect()
    for v in pairs(edit.handles) do
        stop(v,false); v.before=nil
        if v.handle then v.handle:Hide() end
    end
end
local function saveBaseline()
    local group=profiles.group()
    edit.baselineGroup=group
    edit.baseline=group and CopyTable(group) or nil
    edit.fallback=nil
    if not group then
        edit.fallback={}
        for _,id in ipairs(H.activeDevices()) do
            local views=H.viewSettings(id)
            if views.thumb then
                local s=views.thumb
                edit.fallback[s]={x=s.x,y=s.y,scale=s.scale,dockTo=s.dockTo,dockSide=s.dockSide,thumbMode=s.thumbMode}
            end
            for _,s in ipairs(views.widgets) do
                edit.fallback[s]={x=s.x,y=s.y,scale=s.scale,dockTo=s.dockTo,dockSide=s.dockSide}
            end
        end
    end
end
local pendingSelection
local function enter()
    if InCombatLockdown() then return end
    H.layoutSwitched()
    H.setArranging(false)
    edit.active=true
    saveBaseline()
    for v in pairs(edit.handles) do
        if v.root:IsShown() then
            H.editView(v)
            if pendingSelection==v.settings then choose(v) end
        end
    end
    pendingSelection=nil
end
function H.layoutSwitched()
    local switched=profiles.refresh()
    if InCombatLockdown() then H.pending=true; return end
    if switched then
        H.cancelArrangeResize()
        H.cancelAbilityDrag()
        H.cancelCapture()
        H.closeEditorPopups()
        unselect()
    end
    for v in pairs(edit.handles) do
        if switched then stop(v,false); v.before=nil end
    end
    local visibleThumb,rebuild={},switched and H.live
    for v in pairs(edit.handles) do
        if v.isThumb and v.root:IsShown() then visibleThumb[v.layoutID]=true end
    end
    if H.live and H.live.enabled then
        for id,d in pairs(H.live.devices) do
            if d.layout.refill and (visibleThumb[id] or false)~=(H.thumbMode(id)~="hidden") then rebuild=true end
        end
    end
    if rebuild then H.apply() else H.positionBars() end
    if switched and edit.active then saveBaseline() end
    H.refreshEditor()
end
function H.queueLayoutRefresh()
    H.signal("Layout","changed")
end
local function layoutsSaved()
    profiles.observeCatalog(true)
    H.layoutSwitched()
    if edit.active then saveBaseline() end
end
function H.registerEditMode()
    EventRegistry:RegisterCallback("EditMode.Enter",enter,H)
    EventRegistry:RegisterCallback("EditMode.Exit",H.endEditing,H)
    EventRegistry:RegisterCallback("EditMode.SavedLayouts",layoutsSaved,H)
    profiles.refresh()
    H.attachEditManager()
end
function H.attachEditManager()
    local m=EditModeManagerFrame
    if not m or edit.attached then return end
    edit.attached=true
    profiles.observeCatalog(false)
    if m.UpdateLayoutInfo then
        hooksecurefunc(m,"UpdateLayoutInfo",function()
            profiles.observeCatalog(false)
            H.queueLayoutRefresh()
        end)
    end
    if m.ShowNewLayoutDialog then hooksecurefunc(m,"ShowNewLayoutDialog",profiles.captureCopy) end
    if m.MakeNewLayout then
        hooksecurefunc(m,"MakeNewLayout",function(...)
            if profiles.finishCopy(...) then
                H.layoutSwitched()
                if edit.active then saveBaseline() end
            end
        end)
    end
    H.queueLayoutRefresh()
    hooksecurefunc(m,"SelectSystem",unselect)
    hooksecurefunc(m,"RevertAllChanges",function()
        if not edit.active or not m:IsEditModeActive() or InCombatLockdown() then return end
        H.layoutSwitched()
        local group=profiles.group()
        if group and group==edit.baselineGroup and edit.baseline then
            wipe(group); for k,p in pairs(edit.baseline) do group[k]=CopyTable(p) end
        elseif not group and edit.fallback then
            for s,p in pairs(edit.fallback) do s.x,s.y,s.scale=p.x,p.y,p.scale; s.dockTo,s.dockSide,s.thumbMode=p.dockTo,p.dockSide,p.thumbMode end
        end
        unselect()
        for v in pairs(edit.handles) do stop(v,false); v.before=nil end
        H.layoutSwitched()
    end)
    if m:IsEditModeActive() then enter() end
end
function H.openEditMode(widget)
    if InCombatLockdown() then H.feedback(L("Open Edit Mode after combat."),false); return end
    if not EditModeManagerFrame and C_AddOns then C_AddOns.LoadAddOn("Blizzard_EditMode") end
    H.attachEditManager()
    pendingSelection=widget
    if edit.active and widget then
        for v in pairs(edit.handles) do
            if v.root:IsShown() and v.settings==widget then choose(v); pendingSelection=nil; break end
        end
    end
    if EditModeManagerFrame then
        if H.editor.panel and H.editor.panel:IsShown() then H.editor.panel:Hide() end
        ShowUIPanel(EditModeManagerFrame)
    end
end
