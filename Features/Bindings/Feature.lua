local _, H = ...
H.registerFeature({
    name = "Bindings", depends = { "Assignments", "Devices" },
    start = function(f)
        f:On("Bindings","routes",function()
            H.apply()
            H.refreshEditor()
        end)
    end,
})
