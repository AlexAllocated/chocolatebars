local _, H = ...
H.registerFeature({
    name = "HUD", depends = { "Layout", "Devices", "Spells", "Assignments", "ButtonAppearance" },
    start = function(f)
        local enabled=f:Select("Devices","enabled")
        f:On("ButtonAppearance","style",function()
            H.commitButtonStyles()
            H.refreshButtonStyles()
        end)
        local function checkRange()
            if not enabled() or not H.hasRangeTargets() then return end
            H.refreshRange()
            H.refreshFlyouts()
            if H.assistedChanged() then H.invalidateActions(true) end
            H.updateRangeSchedule()
        end
        function H.updateRangeSchedule()
            if enabled() and H.hasRangeTargets() then f:At("range",GetTime()+.35,checkRange)
            else f:Cancel("range") end
        end
        f:On("Devices","enabled",H.updateRangeSchedule)
        f:On("Devices","showRankBadges",H.refreshRankBadges)
        f:On("Assignments","actions",function()
            if enabled() then H.refreshHUD(true); H.refreshFlyouts() end
        end)
        for _,topic in ipairs({"cooldown","usability","lockout","petCooldown","petUsability","itemCooldown"}) do
            f:On("Spells",topic,function()
                if enabled() then H.refreshActionState(topic) end
            end)
        end
        f:Own(function() H.updateRangeSchedule=nil end)
    end,
})
