local _, H = ...
local L=H.L
local formSlots = {}
H.stances={}
H.stanceBySlot={}
H.stanceNames={}
H.stanceIcons={}

local function baseSpell(id)
    return C_Spell.GetBaseSpell(id) or id
end

-- An active stance button can show the same cancel icon for every form.
-- Keep the live texture on the key and use the spell's original art in titles.
local function stanceBadge(id,base,buttonIcon,active)
    local current,original=C_Spell.GetSpellTexture(id)
    if H.public(original) and original and original>0 then return original end
    if H.public(active) and not active and H.public(buttonIcon) and buttonIcon then return buttonIcon end
    -- Spell data can briefly be unavailable during a roster refresh.
    if H.stanceIcons[base] then return H.stanceIcons[base] end
    if H.public(current) and current and H.public(buttonIcon) and current~=buttonIcon then return current end
end

-- The roster belongs to the character. Slot numbers can change when forms are
-- learned or the specialization changes, so they never go into saved variables.
function H.refreshForms()
    local slots,stances,bySlot,names,icons = {},{},{},{},{}
    for index = 1, GetNumShapeshiftForms() do
        local icon, active, _, id = GetShapeshiftFormInfo(index)
        if H.public(id) and id and id > 0 then
            slots[id] = index
            local base = baseSpell(id)
            slots[base] = slots[base] or index
            local name=C_Spell.GetSpellName(id) or (H.F("Stance {1}",index))
            bySlot[index]=base
            if not names[base] then stances[#stances+1]={id=base,name=name} end
            names[base]=name
            icons[base]=stanceBadge(id,base,icon,active)
        end
    end
    local prior = formSlots
    formSlots = slots
    H.stances,H.stanceBySlot,H.stanceNames,H.stanceIcons=stances,bySlot,names,icons
    for id, index in pairs(slots) do if index ~= prior[id] then return true end end
    for id in pairs(prior) do if not slots[id] then return true end end
    return false
end

function H.currentStance(bySlot)
    local slot=GetShapeshiftForm()
    return H.public(slot) and (bySlot or H.stanceBySlot)[slot] or 0
end

function H.layerName(layer,stance)
    local form=H.stanceNames[stance]
    if not form then return H.layers[layer].name end
    if layer==1 then return form end
    return H.layers[layer].name.." ("..form..")"
end

-- Tooltip ranks belong to the exact mapping. An override or another learned
-- rank with the same name can have a different spell ID.
function H.keySpellSubtext(key)
    local id=key.assignedSpellID or key.displaySpellID
    if not H.public(id) or not id then return end
    local text=C_Spell.GetSpellSubtext(id)
    if H.public(text) and type(text)=="string" and text~="" then return text end
    if C_SpellBook.FindSpellBookSlotForSpell then
        local slot,bank=C_SpellBook.FindSpellBookSlotForSpell(id,true,false)
        if H.public(slot) and H.public(bank) and slot and bank then
            local info=C_SpellBook.GetSpellBookItemInfo(slot,bank)
            if H.public(info) and info and H.public(info.spellID) and info.spellID==id then
                text=info.subName
                if H.public(text) and type(text)=="string" and text~="" then return text end
            end
        end
    end
end

-- The spell subtext is client data. The translated talent/profession rank
-- format strings use different wording in several locales.
local rankWords={Rank=true,Rang=true,Rango=true,Grau=true,Grado=true,
    ["Уровень"]=true,["레벨"]=true,["等级"]=true,["等級"]=true}
local function rankNumber(text)
    if type(text)~="string" then return end
    local word,number=text:match("^([^%d%s]+)%s*(%d+)$")
    if not word then number,word=text:match("^(%d+)%s*([^%d%s]+)$") end
    if rankWords[word] then return tonumber(number) end
end

local byName,byID
local rankMenus={}
local choices,awaiting,missingText={},{},{}
local dirty,autoUpgrade,savedRevision=true,nil,nil

function H.invalidateSpellRanks()
    dirty=true
end

-- Commit the rank preference and spellbook generation with the secure routes.
function H.syncSpellRanks()
    if dirty then byName,byID=nil,nil; wipe(missingText); wipe(rankMenus) end
    if dirty or autoUpgrade~=H.db.autoUpgradeRanks then wipe(choices); savedRevision=nil end
    dirty,autoUpgrade=false,H.db.autoUpgradeRanks
end

local function indexSpellBook()
    byName,byID={},{}
    H.forEachLearnedSpell(function(info,name)
        local list=byName[name] or {}
        byName[name],byID[info.spellID]=list,info
        list[#list+1]=info
    end)
end

local function spellRank(id,info)
    local text=info and info.subName
    if not H.public(text) or not text or text=="" then text=C_Spell.GetSpellSubtext(id) end
    if not H.public(text) or not text or text=="" then
        missingText[id]=true
        if C_Spell.IsSpellDataCached and not C_Spell.IsSpellDataCached(id) and not awaiting[id] then
            awaiting[id]=true
            C_Spell.RequestLoadSpellData(id)
        end
    end
    if H.public(text) then return rankNumber(text),text end
end

function H.rankDataLoaded(id,success)
    if not awaiting[id] then return end
    awaiting[id]=nil
    if success then H.invalidateSpellRanks(); return true end
end

function H.rankTextReady()
    for id in pairs(missingText) do
        local text=C_Spell.GetSpellSubtext(id)
        if H.public(text) and text and text~="" then
            missingText[id]=nil
            if rankNumber(text) then return true end
        end
    end
end

-- Only exact, learned player-book entries qualify. A name with two
-- different IDs at one rank is ambiguous and cannot be pinned safely.
local function descending(a,b) return a.level>b.level end
function H.spellRankMenu(id)
    if not H.public(id) or not id then return end
    if not byID then
        if InCombatLockdown() then return end
        indexSpellBook()
    end
    local original=byID[id]
    if not original then return end
    local name=original.name or C_Spell.GetSpellName(id)
    local family=byName[name]
    if not family or #family<2 then return end
    local menu=rankMenus[name]
    if menu==nil and not InCombatLockdown() then
        local seen={}
        menu={name=name,ids={}}
        local known=C_SpellBook.IsSpellKnown
        for _,info in ipairs(family) do
            local other=info.spellID
            local level,label=spellRank(other,info)
            if level and level>=1 and level<=32 and (not known or known(other,Enum.SpellBookSpellBank.Player)) then
                if seen[level] then menu=false; break end
                seen[level]=true
                menu[#menu+1]={id=other,level=level,label=label}
            end
        end
        if menu and #menu>=2 then
            table.sort(menu,descending)
            for i,rank in ipairs(menu) do menu.ids[rank.id]=i end
        else menu=false end
        rankMenus[name]=menu
    end
    if menu and menu.ids[id] then return menu end
end

local function upgradedSpell(id)
    if not byID then indexSpellBook() end
    local original=byID[id]
    local rank=spellRank(id,original)
    if not rank then return end
    local bank=Enum.SpellBookSpellBank.Player
    local known=C_SpellBook.IsSpellKnown
    -- The spellbook's Show all spell ranks checkbox only filters the UI.
    -- A retained, castable lower rank still has an exact player-book entry.
    if not autoUpgrade and original and (not known or known(id,bank)) then return end
    local name=original and original.name or C_Spell.GetSpellName(id)
    local family=byName[name]
    if not family then return end
    local bestRank,bestID=rank,nil
    for _,info in ipairs(family) do
        local other=info.spellID
        local level=spellRank(other,info)
        if level and level>rank and (not known or known(other,bank)) then
            if level>bestRank then bestRank,bestID=level,other
            elseif level==bestRank and other~=bestID then bestID=nil end
        end
    end
    if bestID then return {kind="spell",id=bestID} end
end

-- Resolve the secure plan first. Retired ranks still need a live fallback
-- when the player has opted out of changing their saved spell ranks.
function H.effectiveSpellAction(action)
    if not action or action.kind~="spell" or autoUpgrade==nil then return action end
    -- A pin survives missing spell data. If WoW actually retires that
    -- rank, keep the existing live fallback without rewriting the pin.
    if action.pinnedRank then
        if not byID and not InCombatLockdown() then indexSpellBook() end
        if not byID or (byID[action.id] and (not C_SpellBook.IsSpellKnown
            or C_SpellBook.IsSpellKnown(action.id,Enum.SpellBookSpellBank.Player))) then return action end
    end
    local choice=choices[action.id]
    if choice==nil and not InCombatLockdown() then
        choice=upgradedSpell(action.id) or false
        choices[action.id]=choice
    end
    return choice or action
end

-- Only persist after a successful out-of-combat apply. A new spellbook,
-- a preference change or a spell edit invalidates the previous pass.
function H.commitSpellRanks()
    if autoUpgrade and H.db.enabled and not InCombatLockdown() then
        savedRevision=H.upgradeSavedSpells(H.effectiveSpellAction,savedRevision)
    end
end

function H.spellDispatch(id)
    local base = baseSpell(id)
    local slot = formSlots[id] or formSlots[base]
    local button = slot and _G["StanceButton"..slot]
    if button and not button:HasAccessConstraints() and not button:HasAnyForbiddenAspects(Enum.ForbiddenAspect.ScriptedInput) then
        return "click", "clickbutton", button
    end

    -- Two retained ranks can resolve to the same base. In that case a
    -- qualified base name could cast the wrong rank on an unpinned key.
    local menu=base~=id and H.spellRankMenu(id)
    if menu and menu.ids[base] then return "spell","spell",id end

    -- Let WoW resolve replacements at keypress, even during combat. Use the ID
    -- when the localized name and rank cannot identify the assigned spell.
    local name = C_Spell.GetSpellName(base)
    if name then
        local rank = C_Spell.GetSpellSubtext(base)
        local identifier = rank and rank ~= "" and (name.."("..rank..")") or name
        local resolved = C_Spell.GetSpellIDForSpellIdentifier(identifier)
        if resolved and (resolved == id or resolved == base or resolved == C_Spell.GetOverrideSpell(base)) then
            return "spell", "spell", identifier
        end
    end
    return "spell", "spell", id
end

function H.spellAppearance(id)
    local base = baseSpell(id)
    local current = C_Spell.GetOverrideSpell(base) or id
    if H.public(current) and current~=id then
        local menu=H.spellRankMenu(id)
        if menu and menu.ids[current] then current=id end
    end
    local icon, _, conditional = C_Spell.GetSpellTexture(current)
    local slot = formSlots[id] or formSlots[base]
    if slot then
        local formIcon, active, _, formID = GetShapeshiftFormInfo(slot)
        if H.public(formID) and formID and (formID == id or baseSpell(formID) == base) then
            if current == id then icon = formIcon or icon end
            return current, conditional or icon or 134400, active
        end
    end
    return current, conditional or icon or 134400, C_Spell.IsActiveSpell(current)
end
