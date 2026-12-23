local _,H=...
local P={}
H.editProfiles=P
local current,waiting,account,character,applied
local catalog,copySource

local function store(layout)
    local owner=layout.layoutType==Enum.EditModeLayoutType.Character and H.char or H.db
    owner.positions=owner.positions or {}
    return owner.positions
end
local function groupFor(layout,index)
    if not layout then return end
    local groups=store(layout)
    local key=layout.layoutName
    if layout.layoutType==Enum.EditModeLayoutType.Preset then
        key=index or layout.layoutIndex
        if not key then return end
        if not groups[key] and groups["preset:"..key] then
            groups[key]=CopyTable(groups["preset:"..key])
        end
    end
    if not key then return end
    groups[key]=groups[key] or {}
    return groups[key]
end
local function activeLayout()
    -- The engine list omits presets but activeLayout includes them. The
    -- manager's processed list contains both, and can lag behind a spec switch.
    local raw=C_EditMode and C_EditMode.GetLayouts and C_EditMode.GetLayouts()
    if raw and raw.activeLayout and raw.activeLayout>0 and raw.layouts then
        local presets=EditModePresetLayoutManager and EditModePresetLayoutManager.presetLayoutInfo
        local count=presets and #presets or Enum.EditModePresetLayoutsMeta and Enum.EditModePresetLayoutsMeta.NumValues
        local index=raw.activeLayout
        if count then
            if index<=count then return presets and presets[index] or {layoutType=Enum.EditModeLayoutType.Preset},index end
            if raw.layouts[index-count] then return raw.layouts[index-count],index end
        end
    end
    local manager=EditModeManagerFrame
    local info=manager and manager.layoutInfo
    if info and info.layouts and info.layouts[info.activeLayout] then
        return info.layouts[info.activeLayout],info.activeLayout
    end
    if manager and not manager.overrideLayoutInfo and manager.GetActiveLayoutInfo then return manager:GetActiveLayoutInfo() end
end
function P.refresh()
    if account~=H.db or character~=H.char then
        account,character,current,waiting,applied=H.db,H.char,nil,nil,nil
        P.name,copySource=nil,nil
    end
    local layout,index=activeLayout()
    local nextGroup=groupFor(layout,index)
    -- Retain the pre-upgrade device list for existing position-only layouts,
    -- including character layouts that have not been loaded on this client yet.
    if (nextGroup or C_EditMode) and not account.initialDevices then
        account.initialDevices=H.deviceSelection()
    end
    if nextGroup and not nextGroup.devices then
        if current and not next(nextGroup) then
            nextGroup.devices=H.deviceSelection()
        else
            nextGroup.devices=CopyTable(account.initialDevices)
        end
    end
    if nextGroup and waiting then
        for key,changes in pairs(waiting) do
            if key=="devices" then nextGroup.devices=changes
            else
                nextGroup[key]=nextGroup[key] or {}
                for field,value in pairs(changes) do nextGroup[key][field]=value end
            end
        end
        waiting=nil
    elseif not nextGroup and C_EditMode then
        -- During login keep the last known profile, or stage explicit changes
        -- until the first profile arrives. Never mutate shared defaults here.
        if current then return false end
        waiting=waiting or {}
    end
    -- Copy and Revert can replace the snapshot inside the same group.
    P.name=layout and layout.layoutName
    local selection=nextGroup and nextGroup.devices
    local switched=nextGroup~=current or selection~=applied
    current,applied=nextGroup,selection
    if switched and selection then H.restoreDevices(selection) end
    return switched
end
function P.group()
    if account~=H.db or character~=H.char then P.refresh() end
    return current or waiting
end
function P.saveDevices()
    local group=P.group()
    if not group then return end
    group.devices=H.deviceSelection()
    if group==current then applied=group.devices end
end
-- Before Blizzard supplies a layout, a read can return shared defaults.
-- Automatic positioning should never write through those fallback values.
function P.isWaiting()
    return waiting~=nil
end
local function placementPrefix(layoutID)
    local view=H.db.views[layoutID]
    return (view and view.placementID or layoutID)..":"
end
function P.placement(settings,write)
    local group=P.group()
    if not group then return settings end
    local key=placementPrefix(H.deviceOf(settings))..settings.id
    local p=group[key]
    if group==waiting then
        if not p and not write then return settings end
        p=p or {}
        group[key]=setmetatable(p,{__index=settings})
    else
        p=p or {}
        -- Complete old position-only records using the device's existing size.
        p.x,p.y,p.scale=p.x or settings.x,p.y or settings.y,p.scale or settings.scale
        group[key]=p
    end
    return p
end

function P.removeBar(layoutID,id)
    local prefix=placementPrefix(layoutID)
    local function detach(group)
        group[prefix..id]=nil
        for key,p in pairs(group) do
            if type(key)=="string" and key:sub(1,#prefix)==prefix and p.dockTo==id then
                p.dockTo,p.dockSide=nil,nil
            end
        end
    end
    for _,owner in ipairs({H.db,H.char}) do
        for _,group in pairs(owner.positions or {}) do detach(group) end
    end
    if waiting then detach(waiting) end
end

-- Blizzard mutates named layout records in place on Save. Track their previous
-- names so a rename carries its placements and a deleted name can start fresh.
function P.observeCatalog(saved)
    local info=EditModeManagerFrame and EditModeManagerFrame.layoutInfo
    if not info or not info.layouts then return end
    local nextCatalog,present={},{}
    for _,layout in ipairs(info.layouts) do
        if layout.layoutType~=Enum.EditModeLayoutType.Preset and layout.layoutName then
            local groups=store(layout)
            nextCatalog[layout]=layout.layoutName
            present[groups]=present[groups] or {}
            present[groups][layout.layoutName]=true
            local prior=saved and catalog and catalog[layout]
            if prior and prior~=layout.layoutName and groups[prior] then
                groups[layout.layoutName]=groups[prior]
            end
        end
    end
    if saved and catalog then
        for layout,prior in pairs(catalog) do
            local groups=store(layout)
            if not (present[groups] and present[groups][prior]) then groups[prior]=nil end
        end
    end
    catalog=nextCatalog
end
function P.captureCopy(manager,layout)
    local info=manager.layoutInfo
    if not info then return end
    layout=layout or info.layouts[info.activeLayout]
    for index,row in ipairs(info.layouts) do
        if row==layout then
            copySource=CopyTable(groupFor(row,index))
            if not copySource.devices then copySource.devices=CopyTable(account.initialDevices) end
            return
        end
    end
    copySource=nil
end
function P.finishCopy(manager,newLayout,_,_,imported)
    local source=copySource; copySource=nil
    if imported or not source or not manager.layoutInfo then return end
    for index,row in ipairs(manager.layoutInfo.layouts) do
        if row==newLayout then
            local group=groupFor(row,index)
            wipe(group)
            for key,position in pairs(source) do group[key]=position end
            return true
        end
    end
end
