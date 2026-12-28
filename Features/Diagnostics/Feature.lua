local _, H = ...
H.registerFeature({
    name = "Diagnostics", depends = { "HUD", "Editor" },
    start = function(f)
        function H.performanceFacts()
            return f.runtime:Metrics({},"",H.LibChev.DiagnosticValue)
        end
        f:Own(function() H.performanceFacts=nil end)
    end,
})
