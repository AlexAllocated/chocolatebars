local _, H = ...
local formSlots = {}
H.stances={}
H.stanceBySlot={}
H.stanceNames={}

local function baseSpell(id)
    return C_Spell.GetBaseSpell(id) or id
end

-- The roster belongs to the character. Slot numbers can change when forms are
-- learned or the specialization changes, so they never go into saved variables.
function H.refreshForms()
    local slots,stances,bySlot,names = {},{},{},{}
    for index = 1, GetNumShapeshiftForms() do
        local _, _, _, id = GetShapeshiftFormInfo(index)
        if H.public(id) and id and id > 0 then
            slots[id] = index
            local base = baseSpell(id)
            slots[base] = slots[base] or index
            local name=C_Spell.GetSpellName(id) or ("Stance "..index)
            bySlot[index]=base
            if not names[base] then stances[#stances+1]={id=base,name=name} end
            names[base]=name
        end
    end
    local prior = formSlots
    formSlots = slots
    H.stances,H.stanceBySlot,H.stanceNames=stances,bySlot,names
    for id, index in pairs(slots) do if index ~= prior[id] then return true end end
    for id in pairs(prior) do if not slots[id] then return true end end
    return false
end

function H.currentStance(bySlot)
    local slot=GetShapeshiftForm()
    return H.public(slot) and (bySlot or H.stanceBySlot)[slot] or 0
end

function H.layerName(layer,stance)
    return layer==1 and H.stanceNames[stance] or H.layers[layer].name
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

function H.spellDispatch(id)
    local base = baseSpell(id)
    local slot = formSlots[id] or formSlots[base]
    local button = slot and _G["StanceButton"..slot]
    if button and not button:HasAccessConstraints() and not button:HasAnyForbiddenAspects(Enum.ForbiddenAspect.ScriptedInput) then
        return "click", "clickbutton", button
    end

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
