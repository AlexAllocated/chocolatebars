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
local function viewKey(v) return H.db.layout..":"..(v.fixed or "dynamic") end
function H.viewPosition(v)
    local group=profile()
    return (group and group[viewKey(v)]) or v.settings
end
local function anchor(v,x,y)
    local root=v.root
    root:ClearAllPoints()
    root:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/v.settings.scale,y/v.settings.scale)
end
function H.anchorView(v)
    local p=H.viewPosition(v)
    anchor(v,p.x*UIParent:GetWidth(),p.y*UIParent:GetHeight())
end
function H.saveViewPosition(v,x,y)
    local group=profile()
    local nx,ny=x/UIParent:GetWidth(),y/UIParent:GetHeight()
    if group then group[viewKey(v)]={x=nx,y=ny} else v.settings.x,v.settings.y=nx,ny end
    anchor(v,x,y)
end
function H.resetEditPositions()
    local group=profile()
    if not group then H.resetPositions(); return end
    for i=0,8 do
        local layer=i>0 and i or nil
        local x,y=H.defaultPosition(layer)
        group[H.db.layout..":"..(layer or "dynamic")]={x=x,y=y}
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
    v.handle:ShowSelected(); v.tools:Show()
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
    return clamp(x,v.root:GetWidth()*v.settings.scale,w),clamp(y,v.root:GetHeight()*v.settings.scale,h)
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
local function start(v)
    if InCombatLockdown() then return end
    choose(v)
    local x,y=cursor(); local p=H.viewPosition(v)
    v.before={x=p.x,y=p.y}
    v.drag={dx=p.x*UIParent:GetWidth()-x,dy=p.y*UIParent:GetHeight()-y}
    v.handle:SetScript("OnUpdate",function()
        if InCombatLockdown() then stop(v,false); return end
        local px,py=cursor(); anchor(v,coordinates(v,px+v.drag.dx,py+v.drag.dy,false))
    end)
end
local function nudge(v,dx,dy)
    if InCombatLockdown() then return end
    local p=H.viewPosition(v); v.before={x=p.x,y=p.y}
    H.saveViewPosition(v,coordinates(v,p.x*UIParent:GetWidth()+dx,p.y*UIParent:GetHeight()+dy,false))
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
    v.tools=f; H.ui.surfaceFrame(f,H.ui.deep); f:SetSize(176,30); f:SetPoint("BOTTOM",b,"TOP",0,3)
    f:SetClampedToScreen(true)
    for i,op in ipairs({{6,-1,0},{2,1,0},{0,0,1},{4,0,-1}}) do
        local b=H.ui.button(f,3+(i-1)*26,3,24,24,"",function() nudge(v,op[2],op[3]) end)
        local arrow=H.ui.image(b,"Directions",2,2,20,20)
        H.ui.setDirection(arrow,op[1])
    end
    H.ui.button(f,109,3,64,24,"Undo",function()
        if v.before and not InCombatLockdown() then
            H.saveViewPosition(v,v.before.x*UIParent:GetWidth(),v.before.y*UIParent:GetHeight()); v.before=nil
        end
    end)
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
local function enter()
    if InCombatLockdown() then return end
    edit.active=true
    local group=profile(); edit.baseline=group and CopyTable(group) or nil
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
    EventRegistry:RegisterCallback("EditMode.SavedLayouts",function()
        local group=profile(); edit.baseline=group and CopyTable(group) or nil
    end,H)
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
            H.layoutSwitched()
        end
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
