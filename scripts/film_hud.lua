-- Offline only. Inspect a real addon frame tree from tests/runtime.lua.
-- Keep WoW paths distinct from shipped files. A missing CB texture is an
-- error, never an invitation to silently draw a substitute.
return function(env,H,trace)
    local files={}
    local function asset(texture)
        if not texture then return "" end
        if files[texture] then return files[texture] end
        assert(type(texture)=="string","Provide a named game icon for this fixture: "..tostring(texture))
        if texture:sub(1,#H.ui.media)~=H.ui.media then
            assert(texture:match("^Interface\\") and not texture:match("^Interface\\AddOns\\"),texture)
            return texture
        end
        local path="Media/"..texture:sub(#H.ui.media+1):gsub("\\","/")
        if not path:match("%.%w+$") then path=path..".tga" end
        local file=assert(io.open(path,"rb"))
        local header=file:read(18)
        file:close()
        assert(header and #header==18,path)
        if path:match("%.tga$") then
            assert((header:byte(3)==2 or header:byte(3)==10) and header:byte(17)>=24,path)
        else assert(header:sub(1,4)=="BLP2",path) end
        files[texture]=path
        return path
    end

    local function emit(...)
        for i=1,select("#",...) do
            local value=select(i,...)
            assert(H.public(value) and type(value)~="table","Unsupported field in offline capture")
        end
        if trace then
            local fields={}
            for i=1,select("#",...) do
                local value=select(i,...)
                fields[i]=tostring(value):gsub("%%","%%25"):gsub("\t","%%09"):gsub("\n","%%0A"):gsub("\r","%%0D")
            end
            print(table.concat(fields,"\t"))
        end
    end
    local function vector(t) return table.concat(t or {},",") end
    local function inspect(r)
        local layer,order=r:GetDrawLayer()
        -- The offline frame shim has no native mouse. A HIGHLIGHT region
        -- can report IsVisible even when the cursor is on another row.
        if layer=="HIGHLIGHT" and not r.parent:IsMouseOver() then return end
        emit("node",r.index,r.parent and r.parent.index or 0,r.kind,r:GetFrameLevel(),layer or "",
            order,r:GetWidth(),r:GetHeight(),r:GetScale(),r:GetAlpha(),r.allPoints and r.allPoints.index or "")
        for _,point in ipairs(r.points or {}) do
            local p,relative,q,x,y=unpack(point)
            if type(relative)=="number" then x,y,relative,q=relative,q,r.parent,p
            elseif type(q)=="number" then x,y,q=q,x,p end
            emit("point",r.index,p,(relative or r.parent).index,q or p,x or 0,y or 0)
        end
        if r.tex or r.color then
            emit("texture",r.index,asset(r.tex),vector(r.texCoord),vector(r.tint),vector(r.color),
                r.mask and r.mask.index or "")
        elseif r.kind=="Text" and r.text then
            emit("label",r.index,r.text,r.fontSize or "",vector(r.textColor),r.outline or "")
        end
    end
    -- Walk parentage on every sample. Pooled frames can move or be hidden
    -- between inputs, and the rank menu is a sibling of the bar.
    local function snapshot(name,view,menu)
        emit("state",name,view.root.index,menu and menu.index or "")
        for _,r in ipairs(env.all) do
            local owner=r
            while owner and owner~=view.root and owner~=menu do owner=owner.parent end
            if owner and r:IsVisible() and env.screenAlpha(r)>0 then inspect(r) end
        end
        for _,key in ipairs(view.tiles) do
            if key:IsVisible() then
                emit("key",key.key.id,key.index,key.legend.index,key.icon.index,key.rankMark.index,
                    key.displaySpellID or "",key.depressed and "down" or "up")
            end
        end
    end
    return snapshot,emit
end
