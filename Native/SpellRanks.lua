local _,H=...
-- Only display a cost when the native spell data identifies the power
-- and the player meets any form or aura requirement.
local resources={MANA=true,RAGE=true,FOCUS=true,ENERGY=true,RUNIC_POWER=true}
function H.rankPowerCost(id)
    local read=C_Spell and C_Spell.GetSpellPowerCost
    if not read then return end
    local ok,costs=pcall(read,id)
    if not ok or not H.public(costs) or type(costs)~="table" then return end
    for _,row in ipairs(costs) do
        if H.public(row) and type(row)=="table" then
            local name,amount,aura=row.name,row.cost,row.requiredAuraID
            if H.public(name) and H.public(amount) and H.public(aura) and resources[name]
                and type(amount)=="number" and amount>=0 and type(_G[name])=="string"
                and (not aura or aura==0 or (H.public(row.hasRequiredAura) and row.hasRequiredAura)) then
                return amount.." ".._G[name]
            end
        end
    end
end

-- GetSpellLevelLearned describes the caster. There is no corresponding
-- target-level contract, so only offer estimates for friendly ranged spells.
local function friendlyLevel(id)
    local helpful,harmful=C_Spell.IsSpellHelpful(id),C_Spell.IsSpellHarmful(id)
    if not H.public(helpful) or not helpful or not H.public(harmful) or harmful then return end
    if C_Spell.IsSelfBuff then
        local selfOnly=C_Spell.IsSelfBuff(id)
        if not H.public(selfOnly) or selfOnly then return end
    end
    local info=C_Spell.GetSpellInfo(id)
    if not H.public(info) or not info or not H.public(info.maxRange) or not info.maxRange or info.maxRange<=0 then return end
    if C_Spell.GetSpellLevelLearned then
        local learned=C_Spell.GetSpellLevelLearned(id)
        if H.public(learned) and learned and learned>0 then return learned end
    end
    if C_SpellBook.FindSpellBookSlotForSpell and C_SpellBook.GetSpellBookItemLevelLearned then
        local slot,bank=C_SpellBook.FindSpellBookSlotForSpell(id,true,false)
        if H.public(slot) and slot and H.public(bank) and bank==Enum.SpellBookSpellBank.Player then
            local entry=C_SpellBook.GetSpellBookItemInfo(slot,bank)
            if H.public(entry) and entry and H.public(entry.spellID) and entry.spellID==id then
                return C_SpellBook.GetSpellBookItemLevelLearned(slot,bank)
            end
        end
    end
end

function H.friendlyRankLevel(id)
    if not (C_Spell.IsSpellHelpful and C_Spell.IsSpellHarmful
        and C_Spell.GetSpellInfo) then return end
    local ok,value=pcall(friendlyLevel,id)
    if ok and H.public(value) and type(value)=="number" and value>0 then return value end
end

local function targetLevel()
    local player,friendly=UnitIsPlayer("target"),UnitCanAssist("player","target")
    if H.public(player) and player and H.public(friendly) and friendly then return UnitLevel("target") end
end
function H.friendlyTargetLevel()
    if not (UnitIsPlayer and UnitCanAssist and UnitLevel) then return end
    local ok,value=pcall(targetLevel)
    if ok and H.public(value) and type(value)=="number" and value>0 then return value end
end
