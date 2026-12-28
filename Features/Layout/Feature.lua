local _, H = ...
H.registerFeature({
    name = "Layout", depends = { "Devices", "Bindings" },
    start = function(f)
        f:On("Layout","changed",function() H.layoutSwitched() end)
    end,
})
