local _, H = ...
H.playerBarNames = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
    "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7"}
local holders = {}
local watchedMain
local mainVisibility = "[vehicleui][canexitvehicle][overridebar][possessbar][shapeshift][bonusbar:5] show; hide"

-- Blizzard continues to manage the bars' own shown state, anchors and slots.
-- A separate parent controls visibility without replacing their state drivers.
function H.showBlizzardBars(show)
    for _, name in ipairs(H.playerBarNames) do
        local bar = _G[name]
        if bar then
            local holder = holders[bar]
            local parent = bar:GetParent()
            if show then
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
        elseif H.live and H.db.enabled and H.db.hideBlizzardBars then H.showBlizzardBars(false) end
    end)
end
