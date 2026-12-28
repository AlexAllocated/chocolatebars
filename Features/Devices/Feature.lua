local _, H = ...
H.registerFeature({
    name = "Devices", depends = {  },
    start = function(f)
        -- Saved choices may advance while the secure projection stays fixed in combat.
        H.publishActive=f:Store("enabled",false)
        H.activeEnabled=f:Select("Devices","enabled")
        f:Own(function() H.publishActive,H.activeEnabled=nil,nil end)
    end,
})
