local _,H=...
local rotation,failed

-- Use MaxDps's own overlays and custom glow settings. Give it only an
-- unprotected, mouse-transparent frame that travels with the spell icon.
local function anchorFor(key)
    local anchor=key.maxDpsAnchor
    if not anchor then
        anchor=CreateFrame("Frame",nil,key.face)
        anchor:EnableMouse(false)
        anchor:SetAllPoints(key.icon)
        key.maxDpsAnchor=anchor
    end
    return anchor
end

local function spellOnKey(key)
    local id=key.displaySpellID
    if not H.public(id) or not H.public(key.assignedSpellID) then return end
    if not id then id=key.effectSpellID end
    if not H.public(id) or type(id)~="number" or id<=0 then return end
    -- Like MaxDps, skip Blizzard's single-button assistant. Its picture
    -- changes to another spell even though pressing it invokes the assistant.
    if id==1229376 or H.isAssistantSpell(id) or H.isAssistantSpell(key.assignedSpellID) then return end
    return id
end

local function unregister(anchor)
    local id=anchor.registeredSpell
    if not id then return end
    anchor:Hide()
    anchor.registeredSpell,anchor.cbList=nil,nil
    -- MaxDps has AddButton but no RemoveButton. A fetch replaces the entire
    -- index. Only remove our own entry, preserving other bars and duplicates.
    local list=rotation.Spells[id]
    if list then
        for i=#list,1,-1 do
            if list[i]==anchor then
                table.remove(list,i)
                if not next(list) then
                    -- GlowClear iterates Spells[id] for each active entry.
                    rotation.SpellsGlowing[id]=nil
                    rotation.Spells[id]=nil
                end
                break
            end
        end
    end
    if rotation.db then
        rotation:HideGlow(anchor,"next")
        rotation:HideGlow(anchor,id)
    end
end

local function recommended(id)
    local spell=rotation.Spell
    if not rotation.rotationEnabled or not H.public(spell) or type(spell)~="number" or spell<=0 then return false end
    if not rotation.db or rotation.db.global.cdOnlyMode then return false end
    if rotation.SpellsGlowing[id]==1 or spell==id then return true end
    -- A newly visible key may be another rank or a replacement spell.
    local base,override=C_Spell.GetBaseSpell(spell),C_Spell.GetOverrideSpell(spell)
    if (H.public(base) and base==id) or (H.public(override) and override==id) then return true end
    local name,shown=C_Spell.GetSpellName(spell),C_Spell.GetSpellName(id)
    return H.public(name) and H.public(shown) and name and name==shown
end

local function syncKey(key,id)
    local anchor=key.maxDpsAnchor
    if anchor and anchor.registeredSpell==id and (not id or anchor.cbList==rotation.Spells[id]) then return end
    if anchor then unregister(anchor) end
    if not id then return end
    anchor=anchorFor(key)
    anchor.registeredSpell=id
    rotation:AddButton(id,anchor)
    anchor.cbList=rotation.Spells[id]
    anchor:Show()
    -- MaxDps only repaints when the recommendation changes. The player
    -- can switch layers/forms or move that same spell in the meantime.
    if recommended(id) then
        rotation:Glow(anchor,"next",nil,"normal")
        rotation.SpellsGlowing[id]=1
    end
end

local function connect(views)
    local addon=_G.MaxDps
    if type(addon)~="table" or type(addon.Spells)~="table" or type(addon.SpellsGlowing)~="table" then return end
    for _,method in ipairs({"FetchBlizzard","AddButton","Glow","HideGlow","DisableRotation"}) do
        if type(addon[method])~="function" then return end
    end
    rotation=addon
    -- FetchBlizzard runs after the index is reset but before MaxDps tries
    -- its first recommendation, including spells only on ChocolateBars.
    hooksecurefunc(addon,"FetchBlizzard",function() H.syncMaxDps(views,"scan") end)
    hooksecurefunc(addon,"DisableRotation",function() H.syncMaxDps(views,"stop") end)
end

local function sync(views,reason)
    if not rotation then connect(views) end
    if not rotation then return end
    -- EnableRotation runs its first scan before setting rotationEnabled.
    local clear=reason=="stop" or (rotation.rotationEnabled==false and reason~="scan")
    for _,v in ipairs(views) do
        local shown=not clear and v.root:IsShown()
        for _,key in ipairs(v.tiles) do
            local id
            if shown and key:IsShown() then id=spellOnKey(key) end
            if id or key.maxDpsAnchor then syncKey(key,id) end
        end
    end
end

function H.syncMaxDps(views,reason)
    if failed or not _G.MaxDps then return end
    -- An incompatible optional addon must never interrupt bar setup or
    -- release the player's keybindings.
    local ok,why=pcall(sync,views,reason)
    if not ok then
        failed=true
        for _,v in ipairs(views) do
            for _,key in ipairs(v.tiles) do
                if key.maxDpsAnchor then pcall(unregister,key.maxDpsAnchor) end
            end
        end
        H.debug:Append(H.LibChev.Text(why,"MaxDps"),"MAXDPS")
    end
end
