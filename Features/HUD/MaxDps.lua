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

local function usableSpell(id)
    if not H.public(id) or type(id)~="number" or id<=0 then return end
    -- Like MaxDps, skip Blizzard's single-button assistant. Its picture
    -- changes to another spell even though pressing it invokes the assistant.
    if id==1229376 or H.isAssistantSpell(id) then return end
    return id
end

local function spellOnKey(key)
    if not H.public(key.displaySpellID) or not H.public(key.assignedSpellID)
        or H.isAssistantSpell(key.assignedSpellID) then return end
    return usableSpell(key.displaySpellID or key.effectSpellID)
end

local function removeButton(id,anchor)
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
    if rotation.db then rotation:HideGlow(anchor,id) end
end

local function unregister(anchor)
    local id=anchor.registeredSpell
    if not id then return end
    anchor:Hide()
    anchor.registeredSpell,anchor.cbList=nil,nil
    removeButton(id,anchor)
    if rotation.db then rotation:HideGlow(anchor,"next") end
end

-- Resolve the recommendation once per change, including a layer swap
-- where MaxDps has not issued another next-cast notification.
local spell,base,override,name
local function readRecommendation()
    spell,base,override,name=nil,nil,nil,nil
    if not rotation.rotationEnabled or not rotation.db or rotation.db.global.cdOnlyMode then return end
    spell=usableSpell(rotation.Spell)
    if not spell then return end
    base,override=C_Spell.GetBaseSpell(spell),C_Spell.GetOverrideSpell(spell)
    name=C_Spell.GetSpellName(spell)
end

local function recommended(id)
    if not spell then return false end
    if rotation.SpellsGlowing[id]==1 or id==spell then return true end
    if (H.public(base) and base==id) or (H.public(override) and override==id) then return true end
    local shown=C_Spell.GetSpellName(id)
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

-- A hint uses the key's own die, independently of the normal MaxDps
-- overlay. In particular the visible spell must never look recommended.
local labels={}
for n,layer in ipairs(H.layers) do
    labels[n]=layer.name:upper()
end
-- Use compact legends for chords, as on the outlined keys.
labels[4],labels[6],labels[7],labels[8]="C+S","A+S","A+C","A+C+S"
function H.fitMaxDpsHint(hint,mold,v)
    local path=H.ui.media..mold.."Rims.blp"
    hint.rim:SetTexture(path)
    hint.rim:SetTexCoord(.75,.875,v,v+.5)
    hint.halo:SetTexture(path)
    hint.halo:SetTexCoord(.875,1,v,v+.5)
end

local function hintFor(key)
    if key.maxDpsHint then return key.maxDpsHint end
    local hint=CreateFrame("Frame",nil,key.legend:GetParent())
    hint:EnableMouse(false)
    hint.rim=hint:CreateTexture(nil,"BACKGROUND")
    hint.rim:SetAllPoints(key.discovery)
    hint.rim:SetVertexColor(1,.87,.31)
    hint.halo=hint:CreateTexture(nil,"BACKGROUND",nil,-1)
    hint.halo:SetAllPoints(key.discovery)
    hint.halo:SetBlendMode("ADD")
    hint.halo:SetVertexColor(1,.61,.08,.42)
    H.fitMaxDpsHint(hint,key.rimFlavor,key.depressed and .5 or 0)
    local edge=hint:CreateTexture(nil,"BORDER")
    edge:SetAllPoints()
    edge:SetColorTexture(.13,.06,.02,1)
    local fill=hint:CreateTexture(nil,"ARTWORK")
    fill:SetPoint("TOPLEFT",hint,"TOPLEFT",.8,-.8)
    fill:SetPoint("BOTTOMRIGHT",hint,"BOTTOMRIGHT",-.8,.8)
    fill:SetColorTexture(1,.87,.31,1)
    -- Reuse the rounded square mask even on a heart or an angled key.
    for _,region in ipairs({edge,fill}) do
        local mask=hint:CreateMaskTexture()
        mask:SetTexture(H.ui.media..H.pieceMasks.Chocolate[0]..".blp","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(region)
        region:AddMaskTexture(mask)
    end
    local text=hint:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    text:SetPoint("CENTER",hint,"CENTER",0,0)
    text:SetTextColor(.13,.06,.02,1)
    text:SetWordWrap(false)
    hint.text=text
    key.maxDpsHint=hint
    return hint
end

local function showHint(key,layer)
    local hint=hintFor(key)
    local size=key.keyExtent
    local text=hint.text
    if hint.layer~=layer or hint.size~=size then
        local font=layer==1 and STANDARD_TEXT_FONT or H.ui.media.."Fonts\\DejaVuSans-Bold.ttf"
        text:SetFont(font,math.max(6,math.floor(size*.19+.5)),"")
        text:SetText(labels[layer])
        text:SetScale(1)
        local width=text:GetStringWidth()
        if width>size-5 then text:SetScale((size-5)/width) end
        hint:SetSize(math.min(size,math.max(size*.62,width+5)),size*.29)
        hint:SetPoint("CENTER",key.icon,"CENTER",0,-size*.32)
        hint.layer,hint.size=layer,size
    end
    hint:Show()
end

-- One invisible registration per distinct hidden spell keeps MaxDps aware
-- of reachable bindings without attaching its glow to an unrelated icon.
-- The same inert frame can accept every hidden spell. No click handlers,
-- key bindings or secure state are involved.
local proxy
local hidden,visible,registered,marked={},{},{},{}
local order={1,2,3,5,4,6,7,8}
local function indexLayers(key)
    for _,layer in ipairs(order) do
        local id=usableSpell(H.hiddenLayerSpell(key,layer))
        if id then
            local base=C_Spell.GetBaseSpell(id)
            if H.public(base) and base then
                local override=C_Spell.GetOverrideSpell(base)
                if usableSpell(override) then id=override end
            end
            local entries=hidden[id]
            if not entries then entries={}; hidden[id]=entries end
            -- Prefer a single modifier over a chord on the same key.
            entries[key]=entries[key] or layer
        end
    end
end

local function clearHints()
    for key in pairs(marked) do key.maxDpsHint:Hide() end
    wipe(marked)
end

local function updateHints()
    clearHints()
    if not spell or visible[spell] or not next(hidden) then return end
    -- Prefer an existing visible glow over another copy on a hidden layer.
    -- On a new cast, MaxDps already matched ranks and replacements for us.
    local entries=hidden[spell]
    for id,active in pairs(rotation.SpellsGlowing) do
        if active==1 then
            if visible[id] then return end
            entries=entries or hidden[id]
        end
    end
    if not entries then
        for id,targets in pairs(hidden) do
            if recommended(id) then entries=targets; break end
        end
    end
    if entries then
        for key,layer in pairs(entries) do
            showHint(key,layer)
            marked[key]=true
        end
    end
end

local function syncHidden()
    for id,entries in pairs(hidden) do
        if not next(entries) then hidden[id]=nil end
    end
    for id,list in pairs(registered) do
        if not hidden[id] or visible[id] or rotation.Spells[id]~=list then
            if rotation.db and rotation.SpellsGlowing[id]==1 then rotation:HideGlow(proxy,"next") end
            removeButton(id,proxy)
            registered[id]=nil
        end
    end
    for id in pairs(hidden) do
        if not visible[id] and not registered[id] then
            if not proxy then
                proxy=CreateFrame("Frame",nil,UIParent)
                proxy:EnableMouse(false)
                proxy:SetSize(36,36)
                proxy:Hide()
            end
            rotation:AddButton(id,proxy)
            registered[id]=rotation.Spells[id]
        end
    end
    updateHints()
end

local function connect(views)
    local addon=_G.MaxDps
    if type(addon)~="table" or type(addon.Spells)~="table" or type(addon.SpellsGlowing)~="table" then return end
    for _,method in ipairs({"FetchBlizzard","AddButton","Glow","HideGlow","DisableRotation","GlowClear","GlowNextSpell"}) do
        if type(addon[method])~="function" then return end
    end
    rotation=addon
    hooksecurefunc(addon,"GlowClear",clearHints)
    hooksecurefunc(addon,"GlowNextSpell",function() H.syncMaxDps(views,"next") end)
    -- FetchBlizzard runs after the index is reset but before MaxDps tries
    -- its first recommendation, including spells only on ChocolateBars.
    hooksecurefunc(addon,"FetchBlizzard",function() H.syncMaxDps(views,"scan") end)
    hooksecurefunc(addon,"DisableRotation",function() H.syncMaxDps(views,"stop") end)
end

local function sync(views,reason)
    if not rotation then connect(views) end
    if not rotation then return end
    if reason=="next" and not next(hidden) then return end
    readRecommendation()
    if reason=="next" then return updateHints() end
    wipe(visible)
    for _,entries in pairs(hidden) do wipe(entries) end
    -- EnableRotation runs its first scan before setting rotationEnabled.
    local clear=reason=="stop" or (rotation.rotationEnabled==false and reason~="scan")
    for _,v in ipairs(views) do
        local shown=not clear and v.root:IsShown()
        for _,key in ipairs(v.tiles) do
            local id
            if shown and key:IsShown() then
                id=spellOnKey(key)
                if id then visible[id]=true end
                if key.cellRecord and not key.cellRecord.fixedThumb then indexLayers(key) end
            end
            if id or key.maxDpsAnchor then syncKey(key,id) end
        end
    end
    syncHidden()
end

function H.syncMaxDps(views,reason)
    if failed or not _G.MaxDps then return end
    -- An incompatible optional addon must never interrupt bar setup or
    -- release the player's keybindings.
    local ok,why=pcall(sync,views,reason)
    if not ok then
        failed=true
        clearHints()
        for id in pairs(registered) do pcall(removeButton,id,proxy) end
        for _,v in ipairs(views) do
            for _,key in ipairs(v.tiles) do
                if key.maxDpsAnchor then pcall(unregister,key.maxDpsAnchor) end
            end
        end
        H.debug:Append(H.LibChev.Text(why,"MaxDps"),"MAXDPS")
    end
end
