local _, H = ...
H.registerFeature({
    name = "Assignments", depends = { "Devices" },
    start = function(f)
        -- Repair old wardrobe drops before the first secure binding plan.
        local clear=H.clearOutfitSpellID()
        if clear then
            H.forEachSavedAction(function(action)
                if action.kind=="spell" and action.id==clear then
                    action.kind,action.id="outfit",0
                end
            end)
        end
        f:On("Assignments","macros",function()
            H.reindexMacros()
            H.apply()
            H.refreshEditor()
            H.refreshMappingPicker("UPDATE_MACROS")
        end)
    end,
})
