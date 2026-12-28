local _, H = ...
H.registerFeature({
    name = "Editor", depends = { "Assignments", "Spells", "Layout" },
    start = function(f)
        f:On("Editor","settings",function() H.refreshEditor() end)
        f:On("Editor","book",function() H.refreshSpellBook() end)
    end,
})
