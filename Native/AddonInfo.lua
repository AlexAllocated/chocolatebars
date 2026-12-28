local _, H = ...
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
