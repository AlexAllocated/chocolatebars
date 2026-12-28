local _, H = ...
H.registerFeature({
    name = "Assignments", depends = { "Devices" },
    start = function(f)
        f:On("Assignments","macros",function()
            H.reindexMacros()
            H.apply()
            H.refreshEditor()
            H.refreshMappingPicker("UPDATE_MACROS")
        end)
    end,
})
