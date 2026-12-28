local _, H = ...
H.registerFeature({
    name = "Editor", depends = { "Assignments", "Spells", "Layout", "ButtonAppearance" },
    start = function(f)
        f:On("ButtonAppearance","style",function() H.refreshButtonOptions() end)
        f:On("Editor","settings",function() H.refreshEditor() end)
        f:On("Editor","book",function() H.refreshSpellBook() end)
    end,
})
