local _, H = ...
H.registerFeature({
    name = "Spells", depends = { "Assignments" },
    start = function(f)
        -- Global WoW notifications need a separate invalidation per data family.
        H.spellEvent=function(event)
            local topic=H.spellTopics[event]
            if topic then f:Changed(topic); return true end
        end
        f:Own(function() H.spellEvent=nil end)
    end,
})
