local _, H = ...

-- The two scopes upgrade independently. An alt's first login may be much
-- later than the account upgrade. Move the original tables before validation
-- so even a newer, unsupported schema is retained if setup has to pause.
function H.migrateSavedVariables()
    local previous="HandCaster"
    for _,suffix in ipairs({"DB","CharacterDB"}) do
        local old,new=previous..suffix,"ChocolateBars"..suffix
        if _G[new]==nil and type(_G[old])=="table" then
            _G[new],_G[old]=_G[old],nil
        end
    end
end

-- A missing or disabled addon still has a working showcase.
function H.isAddonLoaded(id)
    local query=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(query)~="function" then return false end
    local ok,loaded=pcall(query,id)
    return ok and H.LibChev.CanAccess(loaded) and loaded==true
end

-- The two embedded libraries have separate lifetimes. Ask only for the
-- companion's public setup status, including when its login is deferred.
function H.waitForQuestTogetherSetup()
    local qt=QuestTogether
    if type(qt)~="table" or not H.LibChev.CanAccess(qt) then return false end
    local status=qt.IsPresetSetupActive or qt.IsWelcomeSetupPending
    if type(status)~="function" then return false end
    local ok,pending=pcall(status,qt)
    return ok and H.LibChev.CanAccess(pending) and pending==true
end

function H.presetTextInputActive()
    return type(GetCurrentKeyBoardFocus)=="function" and GetCurrentKeyBoardFocus()~=nil
end
