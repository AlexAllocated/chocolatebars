local _,H=...
local edit={active=false,handles={}}
H.editMode=edit

local function profile()
    local manager=EditModeManagerFrame
    local layout=manager and manager.GetActiveLayoutInfo and manager:GetActiveLayoutInfo()
    local index=manager and manager.layoutInfo and manager.layoutInfo.activeLayout
    if not layout and C_EditMode and C_EditMode.GetLayouts then
        local info=C_EditMode.GetLayouts()
        if not info or not info.activeLayout then return end
        index=info.activeLayout
        local count=0
        for _,name in ipairs({"EDIT_MODE_MODERN_SYSTEM_MAP","EDIT_MODE_CLASSIC_SYSTEM_MAP","EDIT_MODE_GAMEPAD_SYSTEM_MAP"}) do
            if _G[name] then count=count+1 end
        end
        layout=index<=count and {layoutType=Enum.EditModeLayoutType.Preset} or info.layouts[index-count]
        if not layout then return end
    elseif not layout then return end
    local preset=Enum.EditModeLayoutType and layout.layoutType==Enum.EditModeLayoutType.Preset
    local owner=Enum.EditModeLayoutType and layout.layoutType==Enum.EditModeLayoutType.Character and H.char or H.db
    local name=preset and ("preset:"..tostring(index or layout.layoutName)) or layout.layoutName
    if not name then return end
    owner.positions=owner.positions or {}
    owner.positions[name]=owner.positions[name] or {}
    return owner.positions[name]
end
H.minViewScale, H.maxViewScale, H.viewScaleStep = .5, 1.5, .05

local function placement(settings,fixed,write)
    local group=profile()
    if not group then return settings end
    local key=H.db.layout..":"..(fixed or "dynamic")
    if write and not group[key] then group[key]={x=settings.x,y=settings.y} end
    return group[key] or settings
end
function H.viewPosition(v)
    return placement(v.settings,v.fixed)
end
function H.viewScale(settings,fixed)
    return placement(settings,fixed).scale or settings.scale
end
function H.setViewScale(settings,fixed,value)
    local p=placement(settings,fixed,true)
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
end
function H.anchorView(v)
    local p=H.viewPosition(v)
    v.root:SetScale(p.scale or v.settings.scale)
    anchor(v,p.x*UIParent:GetWidth(),p.y*UIParent:GetHeight())
    if v.tools then updateTools(v) end
end
function H.saveViewPosition(v,x,y)
    local p=placement(v.settings,v.fixed,true)
    p.x,p.y=x/UIParent:GetWidth(),y/UIParent:GetHeight()
    anchor(v,x,y)
end
function H.resetEditPositions()
    local settings=H.viewSettings(H.db.layout)
    for i=0,8 do
        local fixed=i>0 and i or nil
        local p=placement(fixed and settings.fixed[fixed] or settings.dynamic,fixed,true)
        p.x,p.y=H.defaultPosition(fixed)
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
local function remember(v)
    local p=H.viewPosition(v)
    v.before={x=p.x,y=p.y,scale=p.scale}
    updateTools(v)
    return p
end
local function start(v)
    if InCombatLockdown() then return end
    choose(v)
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
    H.setViewScale(v.settings,v.fixed,v.root:GetScale()+step)
end
local function handle(v)
    local b=CreateFrame("Frame",nil,v.root,"EditModeSystemSelectionTemplate")
    b:SetAllPoints(v.root)
    b:SetSystem({GetSystemName=function()
        return "HandCaster / "..H.layouts[H.db.layout].name.." / "..(v.fixed and H.layers[v.fixed].name or "Dynamic")
    end})
    b:SetScript("OnMouseDown",function(_,key) if key=="LeftButton" then choose(v) end end)
    b:SetScript("OnDragStart",function() start(v) end)
    b:SetScript("OnDragStop",function() stop(v,true) end)
    b:Hide(); v.handle=b
    local f=CreateFrame("Frame",nil,b,"BackdropTemplate")
    v.tools=f; H.ui.surfaceFrame(f,H.ui.deep); f:SetSize(315,30); f:SetPoint("BOTTOM",b,"TOP",0,3)
    f:SetClampedToScreen(true)
    for i,op in ipairs({{6,-1,0},{2,1,0},{0,0,1},{4,0,-1}}) do
        local b=H.ui.button(f,3+(i-1)*26,3,24,24,"",function() nudge(v,op[2],op[3]) end)
        local arrow=H.ui.image(b,"Directions",2,2,20,20)
        H.ui.setDirection(arrow,op[1])
    end
    v.smaller=H.ui.button(f,113,3,24,24,"-",function() resize(v,-H.viewScaleStep) end)
    v.sizeLabel=H.ui.text(f,138,3,75,24,13,H.ui.ink,"","CENTER")
    v.larger=H.ui.button(f,214,3,24,24,"+",function() resize(v,H.viewScaleStep) end)
    v.undo=H.ui.button(f,247,3,64,24,"Undo",function()
        if v.before and not InCombatLockdown() then
            local p=placement(v.settings,v.fixed,true)
            p.x,p.y,p.scale=v.before.x,v.before.y,v.before.scale
            v.before=nil
            H.anchorView(v)
        end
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
    local group=profile()
    edit.baseline=group and CopyTable(group) or nil
    edit.fallback=nil
    if not group then
        local views=H.viewSettings(H.db.layout)
        edit.fallback={}
        for n=0,#H.layers do
            local s=n==0 and views.dynamic or views.fixed[n]
            edit.fallback[s]={x=s.x,y=s.y,scale=s.scale}
        end
    end
end
local function enter()
    if InCombatLockdown() then return end
    H.setArranging(false)
    edit.active=true
    saveBaseline()
    for v in pairs(edit.handles) do if v.root:IsShown() then H.editView(v) end end
end
function H.layoutSwitched()
    if InCombatLockdown() then H.pending=true; return end
    unselect()
    for v in pairs(edit.handles) do
        stop(v,false); v.before=nil
        if v.root:IsShown() then H.anchorView(v) end
    end
    if edit.active then enter() end
end
function H.registerEditMode()
    EventRegistry:RegisterCallback("EditMode.Enter",enter,H)
    EventRegistry:RegisterCallback("EditMode.Exit",H.endEditing,H)
    EventRegistry:RegisterCallback("EditMode.SavedLayouts",saveBaseline,H)
    H.attachEditManager()
end
function H.attachEditManager()
    local m=EditModeManagerFrame
    if not m or edit.attached then return end
    edit.attached=true
    hooksecurefunc(m,"SelectSystem",unselect)
    hooksecurefunc(m,"RevertAllChanges",function()
        if not edit.active or not m:IsEditModeActive() or InCombatLockdown() then return end
        local group=profile()
        if group and edit.baseline then
            wipe(group); for k,p in pairs(edit.baseline) do group[k]=CopyTable(p) end
        elseif not group and edit.fallback then
            for s,p in pairs(edit.fallback) do s.x,s.y,s.scale=p.x,p.y,p.scale end
        end
        H.layoutSwitched()
    end)
    if m:IsEditModeActive() then enter() end
end
function H.openEditMode()
    if InCombatLockdown() then H.feedback("Open Edit Mode after combat.",false); return end
    if not EditModeManagerFrame and C_AddOns then C_AddOns.LoadAddOn("Blizzard_EditMode") end
    H.attachEditManager()
    if EditModeManagerFrame then
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        ShowUIPanel(EditModeManagerFrame)
    end
end
