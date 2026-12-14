local _,H=...
H.locale=GetLocale and GetLocale() or "enUS"
H.strings={}

function H.L(source)
    return H.strings[source] or source
end

-- Numbered arguments let each language put names and bindings in its own order.
function H.F(source,...)
    local values={...}
    return (H.L(source):gsub("{(%d+)}",function(index)
        return tostring(values[tonumber(index)])
    end))
end
