local _, H = ...
H.playerBarNames = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
    "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7"}
local holders = {}
local watchedMain, detachedLeaveButton
local mainVisibility = "[vehicleui][overridebar][possessbar][shapeshift][bonusbar:5] show; hide"

-- Blizzard uses this same button to request an early landing on flight paths.
-- Its Edit Mode anchor and click handler belong to Blizzard.
local function updateVehicleLeaveButton(showBars)
    local button = MainMenuBarVehicleLeaveButton
    if showBars then
        if detachedLeaveButton and detachedLeaveButton:GetParent() == UIParent then
            detachedLeaveButton:SetParent(MainActionBar)
        end
        detachedLeaveButton = nil
    elseif button and MainActionBar and button:GetParent() == MainActionBar then
        button:SetParent(UIParent)
        detachedLeaveButton = button
    end
end

-- Blizzard continues to manage the bars' own shown state, anchors and slots.
-- A separate parent controls visibility without replacing their state drivers.
function H.setBlizzardBarMode(mode)
    updateVehicleLeaveButton(mode=="show")
    for _, name in ipairs(H.playerBarNames) do
        local bar = _G[name]
        if bar then
            local holder = holders[bar]
            local parent = bar:GetParent()
            if mode=="show" or (mode=="main" and name~="MainActionBar") then
                if holder and parent == holder then bar:SetParent(holder:GetParent()) end
                if holder and holder.driven then
                    UnregisterStateDriver(holder, "visibility")
                    holder.driven = nil
                    holder:Hide()
                end
            elseif parent ~= holder and not (name == "MainActionBar" and bar.attachedFrame) then
                if not holder then
                    holder = CreateFrame("Frame", nil, parent, "SecureHandlerStateTemplate")
                    holders[bar] = holder
                else
                    holder:SetParent(parent)
                end
                holder:ClearAllPoints()
                holder:SetAllPoints(parent)
                if name == "MainActionBar" then
                    RegisterStateDriver(holder, "visibility", mainVisibility)
                    holder.driven = true
                else
                    holder:Hide()
                end
                bar:SetParent(holder)
            end
        end
    end
end

-- Blizzard temporarily reparents the main bar for some native interfaces.
function H.watchBlizzardBars()
    local bar = MainActionBar
    if not bar or watchedMain == bar or not bar.DetachFromFrame then return end
    watchedMain = bar
    hooksecurefunc(bar, "DetachFromFrame", function()
        if InCombatLockdown() then H.pending = true
        elseif H.live and H.live.enabled then H.setBlizzardBarMode(H.db.blizzardBarMode) end
    end)
end
