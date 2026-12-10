local _,H=...
local edit={active=false,handles={}}
H.editMode=edit

local profiles=H.editProfiles
local placement=profiles.placement
H.minViewScale, H.maxViewScale, H.viewScaleStep = .5, 1.5, .05

function H.viewPosition(v)
    return placement(v.settings)
end
function H.viewScale(settings)
    return placement(settings).scale or settings.scale
end
function H.setViewScale(settings,value)
    local p=placement(settings,true)
    p.scale=math.min(H.maxViewScale,math.max(H.minViewScale,math.floor(value*100+.5)/100))
    H.applyAppearance()
end
local function anchor(v,x,y)
    local root=v.root
    local scale=root:GetScale()
    root:ClearAllPoints()
    root:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/scale,y/scale)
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
function H.anchorView(v)
    local p=H.viewPosition(v)
    v.root:SetScale(p.scale or v.settings.scale)
    anchor(v,p.x*UIParent:GetWidth(),p.y*UIParent:GetHeight())
    if v.tools then updateTools(v) end
end
function H.saveViewPosition(v,x,y)
    local p=placement(v.settings,true)
    p.x,p.y=x/UIParent:GetWidth(),y/UIParent:GetHeight()
    anchor(v,x,y)
end
function H.resetEditPositions()
    local settings=H.viewSettings(H.db.layout)
    for _,w in ipairs(settings.widgets) do
        local p=placement(w,true)
        p.x,p.y=H.defaultPosition(w.slot)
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
local function clamp(value,extent,limit)
    if extent>=limit then return limit/2 end
    return math.min(limit-extent/2,math.max(extent/2,value))
end
local function coordinates(v,x,y,snap)
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    local m=EditModeManagerFrame
    if snap and m:IsSnapEnabled() then
        local step=m.Grid and m.Grid.gridSpacing
        if step and step>0 then
            x=w/2+math.floor((x-w/2)/step+.5)*step
            y=h/2+math.floor((y-h/2)/step+.5)*step
        end
    end
    local scale=v.root:GetScale()
    return clamp(x,v.root:GetWidth()*scale,w),clamp(y,v.root:GetHeight()*scale,h)
end
local function stop(v,commit)
    local drag=v.drag
    if not drag then return end
    v.drag=nil; v.handle:SetScript("OnUpdate",nil)
    if InCombatLockdown() then H.pending=true; return end
    if commit then
        local x,y=cursor()
        x,y=coordinates(v,x+drag.dx,y+drag.dy,true)
        H.saveViewPosition(v,x,y)
    else H.anchorView(v) end
end
function H.releaseEditView(v)
    if edit.selected==v then unselect() end
    if v.drag then stop(v,false) end
    v.before=nil
end
local function remember(v)
    local p=H.viewPosition(v)
    v.before={x=p.x,y=p.y,scale=p.scale}
    updateTools(v)
    return p
end
local function start(v)
    if InCombatLockdown() then return end
    choose(v)
    if GameTooltip:GetOwner()==v.handle then GameTooltip:Hide() end
    local x,y=cursor(); local p=remember(v)
    v.drag={dx=p.x*UIParent:GetWidth()-x,dy=p.y*UIParent:GetHeight()-y}
    v.handle:SetScript("OnUpdate",function()
        if InCombatLockdown() then stop(v,false); return end
        local px,py=cursor(); anchor(v,coordinates(v,px+v.drag.dx,py+v.drag.dy,false))
    end)
end
local function nudge(v,dx,dy)
    if InCombatLockdown() then return end
    local p=remember(v)
    H.saveViewPosition(v,coordinates(v,p.x*UIParent:GetWidth()+dx,p.y*UIParent:GetHeight()+dy,false))
end
local function resize(v,step)
    if InCombatLockdown() then return end
    remember(v)
    H.setViewScale(v.settings,v.root:GetScale()+step)
end
local function handle(v)
    local b=CreateFrame("Frame",nil,v.root,"EditModeSystemSelectionTemplate")
    b:SetAllPoints(v.root)
    b:SetSystem({GetSystemName=function()
        return "ChocolateBars / "..H.layouts[H.db.layout].name.." / "..v.widgetName
    end})
    b:SetScript("OnMouseDown",function(_,key) if key=="LeftButton" then choose(v) end end)
    b:SetScript("OnDragStart",function() start(v) end)
    b:SetScript("OnDragStop",function() stop(v,true) end)
    H.ui.help(b,"Move ChocolateBars","Drag this view to position it in the active Blizzard Edit Mode profile. Select it for fine movement, size controls and Undo. Each widget has its own placement.")
    b:Hide(); v.handle=b
    local f=CreateFrame("Frame",nil,b,"BackdropTemplate")
    v.tools=f; H.ui.surfaceFrame(f,"deep"); f:SetSize(315,30); f:SetPoint("BOTTOM",b,"TOP",0,3)
    f:SetClampedToScreen(true)
    for i,op in ipairs({{6,-1,0,"left"},{2,1,0,"right"},{0,0,1,"up"},{4,0,-1,"down"}}) do
        local b=H.ui.button(f,3+(i-1)*26,3,24,24,"",function() nudge(v,op[2],op[3]) end)
        H.ui.help(b,"Nudge "..op[4],"Move this view one UI unit "..op[4].." in the current Edit Mode profile. Use repeated clicks for precise placement or drag the view for larger moves.")
        local arrow=H.ui.image(b,"Directions",2,2,20,20)
        H.ui.setDirection(arrow,op[1],"secondary")
    end
    v.smaller=H.ui.button(f,113,3,24,24,"-",function() resize(v,-H.viewScaleStep) end)
    H.ui.help(v.smaller,"Decrease view size","Shrink this view by 5 percentage points in the current Edit Mode profile. Keys, icons and cooldown numbers scale together. The minimum size is 50%.")
    v.sizeLabel=H.ui.text(f,138,3,75,24,13,"ink","","CENTER")
    v.larger=H.ui.button(f,214,3,24,24,"+",function() resize(v,H.viewScaleStep) end)
    H.ui.help(v.larger,"Increase view size","Enlarge this view by 5 percentage points in the current Edit Mode profile. Keys, icons and cooldown numbers scale together. The maximum size is 150%.")
    v.undo=H.ui.button(f,247,3,64,24,"Undo",function()
        if v.before and not InCombatLockdown() then
            local p=placement(v.settings,true)
            p.x,p.y,p.scale=v.before.x,v.before.y,v.before.scale
            v.before=nil
            H.anchorView(v)
        end
    end,nil,function()
        return v.before and "Restore the position and size this view had before your most recent drag, nudge or resize in Edit Mode." or "Move or resize this view in Edit Mode to enable Undo for the most recent adjustment."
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
        for _,s in ipairs(views.widgets) do
            edit.fallback[s]={x=s.x,y=s.y,scale=s.scale}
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
        if v.root:IsShown() and not v.drag then H.anchorView(v) end
    end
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
            for s,p in pairs(edit.fallback) do s.x,s.y,s.scale=p.x,p.y,p.scale end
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
