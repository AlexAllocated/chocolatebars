local _,H=...
-- An order is identified by its Blizzard token, a pet spell by spell ID.
-- A slot is only used to query the *current* pet, never as a saved action.
local orders={
    PET_ATTACK="/petattack", PET_FOLLOW="/petfollow", PET_WAIT="/petstay",
    PET_STAY="/petstay", PET_MOVE_TO="/petmoveto", PET_ASSIST="/petassist",
    PET_DEFENSIVE="/petdefensive", PET_PASSIVE="/petpassive", PET_AGGRESSIVE="/petaggressive",
    PET_MODE_DEFENSIVE="/petdefensive", PET_MODE_PASSIVE="/petpassive",
    PET_MODE_ASSIST="/petassist", PET_MODE_AGGRESSIVE="/petaggressive",
}
local actions,indices,book,slots={},{},{},{}
local function number(n) return H.public(n) and type(n)=="number" and n>0 end
local function byName(name)
    for token in pairs(orders) do
        if name and (token==name or _G[token]==name) then return token end
    end
end
local function fromBar(i)
    local name,texture,token,_,_,_,spell=GetPetActionInfo(i)
    if not H.public(name) or not name or not H.public(token) then return end
    if token then
        if orders[name] then return name,_G[name] or name,_G[texture] or texture end
    elseif number(spell) then return spell,name,texture end
end
function H.indexPetActions()
    wipe(actions); wipe(indices); wipe(book); wipe(slots)
    if GetPetActionInfo then
        for i=1,NUM_PET_ACTION_SLOTS or 10 do
            local id,name,icon=fromBar(i)
            if id then
                actions[id]={name=name,icon=icon,slot=i}
                slots[i]=id
            end
        end
    end
    local bank=Enum.SpellBookSpellBank.Pet
    local count=C_SpellBook.HasPetSpells and C_SpellBook.HasPetSpells()
    if not number(count) then return end
    for i=1,count do
        local info=C_SpellBook.GetSpellBookItemInfo(i,bank)
        if info and not info.isPassive and H.public(info.actionID) and H.public(info.name) then
            local key=info.actionID
            local id=byName(info.name)
            if not id and key and C_ActionBar.GetPetActionPetBarIndices then
                local found=C_ActionBar.GetPetActionPetBarIndices(key)
                id=found and slots[found[1]]
            end
            if not id and number(info.spellID) then id=info.spellID end
            if not id and key and C_PetInfo and C_PetInfo.GetSpellForPetAction then
                local spell=C_PetInfo.GetSpellForPetAction(key)
                if number(spell) then id=spell end
            end
            if id then
                local entry=actions[id] or {name=info.name,icon=info.iconID}
                actions[id],entry.index,book[i]=entry,i,id
                if key then indices[key]=id end
            end
        end
    end
end
function H.eachPetAction(add)
    for id in pairs(actions) do add("petaction",id) end
end
function H.petActionInfo(id)
    local p=actions[id]
    if p then
        local active
        if p.slot then active=select(4,GetPetActionInfo(p.slot)) end
        return p.name,p.icon,active
    end
end
function H.petActionID(key)
    if not H.public(key) then return end
    return indices[key] or (actions[key] and key)
end
function H.pickupPetAbility(id)
    local p=actions[id]
    if p and p.index then C_SpellBook.PickupSpellBookItem(p.index,Enum.SpellBookSpellBank.Pet)
    elseif number(id) and p then C_Spell.PickupSpell(id) end
end

-- Pickups may have already emptied the Blizzard button by the time we see
-- the cursor. Remember its identity before the drag and expire on cursor change.
local last,pressed
function H.watchPetPickups()
    if C_SpellBook.PickupSpellBookItem then
        hooksecurefunc(C_SpellBook,"PickupSpellBookItem",function(index,bank)
            last=nil
            if bank~=Enum.SpellBookSpellBank.Pet or InCombatLockdown() then return end
            local cursor=H.cursorPayload()
            if cursor and (cursor.kind=="petaction" or cursor.kind=="spell") and book[index] then
                last={cursor=cursor,id=book[index]}
            end
        end)
    end
    if not PickupPetAction or not GetPetActionInfo then return end
    for i=1,NUM_PET_ACTION_SLOTS or 10 do
        local b=_G["PetActionButton"..i]
        if b and b.HookScript then
            b:HookScript("OnMouseDown",function()
                pressed={slot=i,id=fromBar(i)}
            end)
            b:HookScript("OnMouseUp",function() pressed=nil end)
        end
    end
    hooksecurefunc("PickupPetAction",function(slot)
        last=nil
        local cursor=H.cursorPayload()
        if cursor and cursor.kind=="petaction" and not InCombatLockdown() then
            local id=pressed and pressed.slot==slot and pressed.id or slots[slot]
            if id then last={cursor=cursor,id=id} end
        end
    end)
end
function H.petCursorChanged(cursor)
    if last and not H.sameCursorPayload(last.cursor,cursor) then last=nil end
end
function H.petCursorAction(c)
    if last and H.sameCursorPayload(last.cursor,c) then return {kind="petaction",id=last.id} end
    if c.kind=="petaction" then
        local id=H.petActionID(c.id)
        if number(c.book) and book[c.book] then
            if id and id~=book[c.book] then return end
            id=book[c.book]
        end
        if id then return {kind="petaction",id=id} end
    elseif c.kind=="spell" and (c.book=="pet" or c.book==Enum.SpellBookSpellBank.Pet) then
        local id=book[c.id] or H.petActionID(c.extra)
        if id then return {kind="petaction",id=id} end
    end
end

function H.petDispatch(id)
    if orders[id] then return "macro","macrotext",orders[id] end
    if number(id) then return "spell","spell",id end
end
function H.petToggle(id)
    if not number(id) then return end
    -- Only spell data supplied by the client may enter the command.
    local name=C_Spell.GetSpellName(id)
    if H.public(name) and name and not name:find("[\r\n;]") then
        return (SLASH_PET_AUTOCASTTOGGLE1 or "/petautocasttoggle").." "..name
    end
end
function H.petUsability(id)
    local p=actions[id]
    if not p then return false end
    if p.slot then
        if fromBar(p.slot)~=id then return false end
        local _,_,_,_,_,_,_,checks,range=GetPetActionInfo(p.slot)
        if H.public(checks) and not checks then range=nil end
        return GetPetActionSlotUsable(p.slot),nil,range
    end
    if number(id) then
        local usable,low=C_Spell.IsSpellUsable(id)
        return usable,low,C_Spell.IsSpellInRange(id,"target")
    end
    return true
end
function H.paintPetAction(tile,id)
    local p=actions[id]
    tile.petActionID=id
    if number(id) then tile.displaySpellID=id end
    tile.icon:SetTexture(p and p.icon or (number(id) and C_Spell.GetSpellTexture(id)) or 134400)
    if not p then return end
    local allowed,enabled
    if p.slot then
        local _,_,_,active,can,on=GetPetActionInfo(p.slot)
        allowed,enabled=can,on
        if not H.public(active) or active~=nil then tile.activeGlow:SetAlphaFromBoolean(active) end
        local start,duration=GetPetActionCooldown(p.slot)
        if H.public(start) and H.public(duration) and start and duration then tile.cd:SetCooldown(start,duration) end
    elseif p.index then
        if C_SpellBook.GetSpellBookItemAutoCast then
            allowed,enabled=C_SpellBook.GetSpellBookItemAutoCast(p.index,Enum.SpellBookSpellBank.Pet)
        end
        if number(id) then H.spellCooldown(tile,id) end
    end
    if H.public(allowed) and allowed and H.public(enabled) then tile.petAuto=not not enabled end
end
