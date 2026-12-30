local _, H = ...
local L=H.L

H.scopeNames={shared=L("Shared"),spec=L("Per specialization"),loadout=L("Per talent loadout"),blizzard=L("Follow WoW loadouts")}

local function specialization()
    if PlayerUtil and PlayerUtil.GetCurrentSpecID then
        local id=PlayerUtil.GetCurrentSpecID()
        if id and id>0 then return id end
    end
    local getIndex=C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
    local getInfo=C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
    local index=getIndex and getIndex()
    if index and getInfo then
        local id=getInfo(index)
        if id then return id end
    end
    return GetActiveTalentGroup and GetActiveTalentGroup()
end

H.currentSpecialization=specialization

function H.nativeSlotScope()
    local spec=specialization()
    local config=spec and C_ClassTalents and C_ClassTalents.GetLastSelectedSavedConfigID and C_ClassTalents.GetLastSelectedSavedConfigID(spec)
    if C_ClassTalents and C_ClassTalents.GetStarterBuildActive and C_ClassTalents.GetStarterBuildActive() then config=nil end
    if config and C_Traits and C_Traits.GetConfigInfo then
        local info=C_Traits.GetConfigInfo(config)
        if info and info.usesSharedActionBars then config=nil end
    end
    return tostring(spec or 0).."/"..tostring(config or 0)
end

function H.selectMappingScope()
    if InCombatLockdown() then H.pending=true; return end
    local char=H.char
    if not H.scopeNames[char.mappingScope] then char.mappingScope="shared" end
    local mode=char.mappingScope
    local spec=mode~="shared" and specialization()
    local key,source="shared",char.assignments
    if spec then
        local specKey="spec:"..spec
        char.scopes=char.scopes or {}
        char.scopes[specKey]=char.scopes[specKey] or CopyTable(source)
        key,source=specKey,char.scopes[specKey]
        local config=C_ClassTalents and C_ClassTalents.GetLastSelectedSavedConfigID and C_ClassTalents.GetLastSelectedSavedConfigID(spec)
        local starter=C_ClassTalents and C_ClassTalents.GetStarterBuildActive and C_ClassTalents.GetStarterBuildActive()
        if starter and mode=="loadout" then
            key=specKey..":starter"
            char.scopes[key]=char.scopes[key] or CopyTable(source)
            source=char.scopes[key]
        elseif not starter and config and config>0 and (mode=="loadout" or mode=="blizzard") then
            local info=C_Traits and C_Traits.GetConfigInfo(config)
            if mode=="loadout" or (info and not info.usesSharedActionBars) then
                key=specKey..":config:"..config
                char.scopes[key]=char.scopes[key] or CopyTable(source)
                source=char.scopes[key]
            end
        end
    end
    if H.scopeKey~=key or H.scopedAssignments~=source then
        H.scopeKey,H.scopedAssignments=key,source
        if H.editor and H.editor.picker then H.editor.picker:Hide() end
        if H.arranging then H.setArranging(false) end
        if H.editor then
            H.editor.transfer,H.editor.confirm=nil,nil
            if H.editor.popup then H.editor.popup:Hide() end
        end
        if H.cancelCapture then H.cancelCapture() end
        if H.cancelAbilityDrag then H.cancelAbilityDrag() end
        return true
    end
end
