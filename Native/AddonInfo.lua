local _, H = ...
-- A missing or disabled addon still has a working showcase.
function H.isAddonLoaded(id)
    local query=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(query)~="function" then return false end
    local ok,loaded=pcall(query,id)
    return ok and H.LibChev.CanAccess(loaded) and loaded==true
end
