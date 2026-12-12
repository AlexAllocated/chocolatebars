local _,H=...
local edit={active=false,handles={}}
H.editMode=edit

local profiles=H.editProfiles
local placement=profiles.placement
local baseBottomInset=45 -- Blizzard's standard main action bar bottom inset, in UI units.
H.minViewScale, H.maxViewScale, H.viewScaleStep = .5, 1.5, .05

function H.viewPosition(v)
    return placement(v.settings)
end
function H.thumbMode()
    local thumb=H.viewSettings("tartarus").thumb
    return placement(thumb).thumbMode or "attached"
end
function H.setThumbMode(mode)
    local thumb=H.viewSettings("tartarus").thumb
    local p=placement(thumb,true)
    p.thumbMode=mode
    return H.changed()
end
local function scaleOwner(settings)
    local group=H.viewSettings(H.db.layout)
    if settings==group.thumb and H.thumbMode()=="attached" then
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
local function leftOverhang(v)
    if v.layout.family=="tartarus" and v.showArtwork and not (v.leftBar or v.refillNeighbor) then
        return H.samplerCuff*v.units
    end
    return 0
end
local function rightOverhang(v)
    if v.layout.family=="tartarus" then
        return v.showArtwork and not (v.rightBar or v.thumbNeighbor) and H.samplerCuff*v.units or 0
    end
    if v.rightBar or not v.showArtwork then return 0 end
    -- Leave room for a right cuff on any displayed layer before combat locks
    -- the frame geometry. Modifier changes then only repaint the artwork.
    for _,layer in ipairs(v.routes) do
        if H.wrapSide(v.settings,v.layoutID,layer)~="left" then
            return (v.layout.wrapWidth-v.layout.width)*v.units
        end
    end
    return 0
end
-- The secure frame reserves room for the roll even on unwrapped layers.
-- Only the chocolate body and header need to stay inside the screen.
local function verticalBounds(v,scale,screenHeight)
    local half=v.root:GetHeight()/2
    return (half-v.foilOverhang)*scale,screenHeight-half*scale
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
    v.sizeLabel:SetText(("Size %d%%"):format(math.floor(scale*100+.5)))
    v.smaller:SetEnabled(scale>H.minViewScale)
    v.larger:SetEnabled(scale<H.maxViewScale)
    v.undo:SetEnabled(v.before~=nil)
    H.ui.refreshHelp()
end
-- Each profile stores a directed attachment to a stable bar ID. Resolve the
-- chain from its stationary anchor so a resolution or scale change keeps the
-- key pitch exact. Hidden members fall back to their last free placement.
function H.positionBars(saveFallback)
    if InCombatLockdown() or not H.live then return end
    local byID,thumb={},nil
    local ordered=H.viewSettings(H.db.layout).widgets
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    for v in pairs(edit.handles) do
        v.leftBar,v.rightBar,v.dockRoot,v.dockParent=nil,nil,nil,nil
        v.refillNeighbor,v.thumbNeighbor=nil,nil
        if v.root:IsShown() and v.layoutID==H.db.layout then
            if v.isThumb then thumb=v else byID[v.settings.id]=v end
        end
    end
    local visiting={}
    local function resolve(v)
        if v.dockRoot then return end
        visiting[v]=true
        local p=placement(v.settings)
        local drag=v.drag
        local parent,side=not v.isThumb and byID[p.dockTo],p.dockSide
        v.barScale=p.scale
        v.barX=p.x*w
        v.barY=p.y=="BOTTOM" and baseBottomInset+v.root:GetHeight()*p.scale/2 or p.y*h
        if drag then
            if v.layout.family=="tartarus" then parent,side=nil,nil else parent,side=drag.target,drag.side end
            v.barX,v.barY=drag.x,drag.y
        end
        v.barY=clamp(v.barY,verticalBounds(v,v.barScale,h))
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
    local thumbParent
    if thumb and H.thumbMode()=="attached" and not thumb.drag then
        local p=placement(thumb.settings)
        thumbParent=byID[p.dockTo] or byID[ordered[1].id]
        while thumbParent and thumbParent.rightBar do thumbParent=thumbParent.rightBar end
    end
    for _,v in pairs(byID) do
        if not v.leftBar and (v.rightBar or thumbParent==v) then
            local last=v
            while last.rightBar do last=last.rightBar end
            local half=v.root:GetWidth()*v.barScale/2
            local allowance=rightOverhang(last)*last.barScale
            if last==thumbParent then allowance=(thumb.root:GetWidth()+rightOverhang(thumb))*v.barScale end
            local lo,hi=v.barX-half-leftOverhang(v)*v.barScale,last.barX+half+allowance
            local dx=0
            if hi-lo<=w then dx=math.max(-lo,math.min(w-hi,0)) end
            local bar=v
            while bar do bar.barX=bar.barX+dx; bar=bar.rightBar end
        end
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
        local extra=rightOverhang(v)
        if v.root.SetClampRectInsets then v.root:SetClampRectInsets(-leftOverhang(v),extra,0,v.foilOverhang) end
        if not v.leftBar and not v.rightBar and not (v==thumbParent or v.thumbAttached) then
            local half=v.root:GetWidth()*v.barScale/2
            v.barX=math.max(half+leftOverhang(v)*v.barScale,math.min(w-half-extra*v.barScale,v.barX))
        end
        v.root:SetClampedToScreen(not (v.leftBar or v.rightBar or v.thumbAttached))
        v.root:SetScale(v.barScale); anchor(v,v.barX,v.barY)
        H.setBarJoins(v,v.leftBar or v.refillNeighbor,v.rightBar or v.thumbNeighbor)
        if v.displayLayer and (v.thumbNeighbor or v.isThumb) then H.refreshThumbCaption(v) end
        if saveFallback and v.dockParent then
            local p=placement(v.settings,true)
            p.x,p.y=v.barX/w,v.barY/h
        end
        if v.tools then sizeHandle(v); updateTools(v) end
    end
    H.updateWrapHems()
    H.refreshTitleBars()
end
function H.saveViewPosition(v,x,y)
    local p=placement(v.settings,true)
    p.x,p.y=x/UIParent:GetWidth(),y/UIParent:GetHeight()
    p.dockTo,p.dockSide=nil,nil
    H.positionBars(true)
end
function H.resetEditPositions()
    local settings=H.viewSettings(H.db.layout)
    if settings.thumb then
        local p=placement(settings.thumb,true)
        p.x,p.y,p.thumbMode,p.dockTo,p.dockSide=.76,.24,nil,nil,nil
    end
    for _,w in ipairs(settings.widgets) do
        local p=placement(w,true)
        p.x,p.y=H.defaultPosition(w.slot)
        p.dockTo,p.dockSide=nil,nil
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
local function coordinates(v,x,y,snap)
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    local scale=placement(v.settings).scale
    local bottom,top=verticalBounds(v,scale,h)
    local step=snap and gridSpacing()
    if step then
        local ox,oy=w/2,h/2
        local grid=EditModeManagerFrame and EditModeManagerFrame.Grid
        if grid and grid.GetCenter then
            local cx,cy=grid:GetCenter()
            if cx and cy then
                local ratio=grid:GetEffectiveScale()/UIParent:GetEffectiveScale()
                ox,oy,step=cx*ratio,cy*ratio,step*ratio
            end
        end
        -- Drop on the last reachable grid intersection, including any bars
        -- that follow the dragged anchor, so screen clamping preserves the grid.
        local left,right=v,v
        local low,high=v.root:GetWidth()/2,v.root:GetWidth()/2
        local pitch=v.layout.dockPitch*v.units
        while left.leftBar and left.leftBar.dockParent==left do left=left.leftBar; low=low+pitch end
        while right.rightBar and right.rightBar.dockParent==right do right=right.rightBar; high=high+pitch end
        low=low+leftOverhang(left); high=high+rightOverhang(right)
        return gridCoordinate(x,ox,step,low*scale,w-high*scale),
            gridCoordinate(y,oy,step,bottom,top)
    end
    local halfWidth=v.root:GetWidth()*v.root:GetScale()/2
    return clamp(x,halfWidth,w-halfWidth),clamp(y,bottom,top)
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
        if other~=v and other.root:IsShown() and (other.layout==v.layout or v.isThumb and other.layout.family=="tartarus")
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
        local eligible=moving and v~=moving and v.layout and v.layout.family=="tartarus" and not v.isThumb and v.root:IsVisible()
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
local function dragPosition(v,commit)
    local drag=v.drag
    local x,y=cursor()
    x,y=x+drag.dx,y+drag.dy
    local grid=IsControlKeyDown()
    local target,side
    if not grid then target,side=snapTarget(v,x,y) end
    local nativeGrid=commit and edit.active and not target and not IsAltKeyDown()
        and EditModeManagerFrame and EditModeManagerFrame:IsSnapEnabled()
    x,y=coordinates(v,x,y,grid or nativeGrid)
    if drag.x==x and drag.y==y and drag.target==target and drag.side==side then return false end
    if v.layout.family=="tartarus" then
        showPreview(v,target,side)
    elseif target~=drag.target or side~=drag.side then
        if drag.target then H.playBarSound("fracture") end
        if target then H.playBarSound("snap") end
    end
    drag.x,drag.y,drag.target,drag.side=x,y,target,side
    return true
end
local function stop(v,commit)
    local drag=v.drag
    if not drag then return end
    drag.surface:SetScript("OnUpdate",nil)
    if ghost then ghost:Hide() end
    receivingEdges(nil)
    if InCombatLockdown() then v.drag=nil; H.pending=true; return end
    if commit then
        dragPosition(v,true)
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
    v.drag=nil; H.positionBars(commit)
    if v.isThumb and commit then H.refreshEditor() end
end
function H.releaseEditView(v)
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
    if InCombatLockdown() or v.drag then return end
    if surface==v.handle then
        choose(v)
    elseif not H.arranging or H.isDraggingAbility() or GetCursorInfo() then
        return
    end
    if GameTooltip:GetOwner()==surface then GameTooltip:Hide() end
    local x,y=cursor(); remember(v)
    v.drag={surface=surface,dx=v.barX-x,dy=v.barY-y,x=v.barX,y=v.barY,original=v.dockParent,target=v.dockParent,side=v.isThumb and 1 or placement(v.settings).dockSide}
    if v.layout.family=="tartarus" then receivingEdges(v) end
    surface:SetScript("OnUpdate",function()
        if InCombatLockdown() then stop(v,false); return end
        if dragPosition(v,false) then H.positionBars() end
    end)
end
function H.enableTitleDrag(v,enabled)
    if v.titleDraggable==enabled then return end
    v.titleDraggable=enabled
    local header=v.header
    header:EnableMouse(enabled)
    if header.SetMouseMotionEnabled then header:SetMouseMotionEnabled(true) end
    if enabled then
        header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart",function() start(v,header) end)
        header:SetScript("OnDragStop",function() stop(v,true) end)
    else
        if v.drag and v.drag.surface==header then stop(v,false) end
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
        return "ChocolateBars / "..H.deviceName(H.layouts[H.db.layout]).." / "..v.widgetName
    end})
    b:SetScript("OnMouseDown",function(_,key) if key=="LeftButton" then choose(v) end end)
    b:SetScript("OnDragStart",function() start(v,b) end)
    b:SetScript("OnDragStop",function() stop(v,true) end)
    H.ui.help(b,"Move ChocolateBars","Drag near either end of another ChocolateBars bar to snap them together. Move the anchor bar to move the group. Pull an attached bar away to separate it. Hold Ctrl to follow the global Edit Mode grid, or Alt to place freely. Use the toolbar for size, fine movement and Undo.")
    b:Hide()
    local f=CreateFrame("Frame",nil,b,"BackdropTemplate")
    v.tools=f; H.ui.surfaceFrame(f,"deep"); f:SetSize(315,30); f:SetPoint("BOTTOM",b,"TOP",0,3)
    f:SetClampedToScreen(true)
    for i,op in ipairs({{6,-1,0,"left"},{2,1,0,"right"},{0,0,1,"up"},{4,0,-1,"down"}}) do
        local b=H.ui.button(f,3+(i-1)*26,3,24,24,"",function() nudge(v,op[2],op[3]) end)
        H.ui.help(b,"Nudge "..op[4],"Move this bar one UI unit "..op[4].." in the current Edit Mode profile. Use repeated clicks for precise placement or drag the bar for larger moves.")
        local arrow=H.ui.image(b,"Directions",2,2,20,20)
        H.ui.setDirection(arrow,op[1],"secondary")
    end
    v.smaller=H.ui.button(f,113,3,24,24,"-",function() resize(v,-H.viewScaleStep) end)
    H.ui.help(v.smaller,"Decrease bar size","Shrink this bar by 5 percentage points in the current Edit Mode profile. Keys, icons and cooldown numbers scale together. The minimum size is 50%.")
    v.sizeLabel=H.ui.text(f,138,3,75,24,13,"ink","","CENTER")
    v.larger=H.ui.button(f,214,3,24,24,"+",function() resize(v,H.viewScaleStep) end)
    H.ui.help(v.larger,"Increase bar size","Enlarge this bar by 5 percentage points in the current Edit Mode profile. Keys, icons and cooldown numbers scale together. The maximum size is 150%.")
    v.undo=H.ui.button(f,247,3,64,24,"Undo",function()
        if v.before and not InCombatLockdown() then
            local p=placement(v.before.owner,true)
            p.x,p.y,p.scale=v.before.x,v.before.y,v.before.scale
            p.dockTo,p.dockSide,p.thumbMode=v.before.dockTo,v.before.dockSide,v.before.thumbMode
            v.before=nil
            H.positionBars(true)
        end
    end,nil,function()
        return v.before and "Restore the position and size this bar had before your most recent drag, nudge or resize in Edit Mode." or "Move or resize this bar in Edit Mode to enable Undo for the most recent adjustment."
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
        local views=H.viewSettings(H.db.layout)
        edit.fallback={}
        if views.thumb then
            local s=views.thumb
            edit.fallback[s]={x=s.x,y=s.y,scale=s.scale,dockTo=s.dockTo,dockSide=s.dockSide,thumbMode=s.thumbMode}
        end
        for _,s in ipairs(views.widgets) do
            edit.fallback[s]={x=s.x,y=s.y,scale=s.scale,dockTo=s.dockTo,dockSide=s.dockSide}
        end
    end
end
local pendingSelection
local function enter()
    if InCombatLockdown() then return end
    profiles.refresh()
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
    if switched then unselect() end
    for v in pairs(edit.handles) do
        if switched then stop(v,false); v.before=nil end
    end
    local visibleThumb=false
    for v in pairs(edit.handles) do if v.isThumb and v.root:IsShown() then visibleThumb=true end end
    if H.live and H.live.enabled and H.live.layout.family=="tartarus" and visibleThumb~=(H.thumbMode()~="hidden") then
        H.apply()
    else H.positionBars() end
    if switched and edit.active then saveBaseline() end
    H.refreshEditor()
end
local refreshQueued=false
function H.queueLayoutRefresh()
    if refreshQueued then return end
    refreshQueued=true
    C_Timer.After(0,function()
        refreshQueued=false
        H.layoutSwitched()
    end)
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
    if InCombatLockdown() then H.feedback("Open Edit Mode after combat.",false); return end
    if not EditModeManagerFrame and C_AddOns then C_AddOns.LoadAddOn("Blizzard_EditMode") end
    H.attachEditManager()
    pendingSelection=widget
    if edit.active and widget then
        for v in pairs(edit.handles) do
            if v.root:IsShown() and v.settings==widget then choose(v); pendingSelection=nil; break end
        end
    end
    if EditModeManagerFrame then
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        ShowUIPanel(EditModeManagerFrame)
    end
end
