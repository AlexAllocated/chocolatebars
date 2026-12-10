local _, H = ...
local pickup

local function positive(n)
    return type(n) == "number" and n > 0 and n == math.floor(n)
end
local function carried()
    local kind, id, book, extra = GetCursorInfo()
    if kind then return {kind=kind, id=id, book=book, extra=extra} end
end
local function matches(a,b)
    return a and b and a.kind==b.kind and a.id==b.id and a.book==b.book and a.extra==b.extra
end
function H.watchPickups()
    if not hooksecurefunc or type(PickupAction) ~= "function" then return end
    -- Track only the current user-initiated pickup. No binding or bar enumeration.
    hooksecurefunc("PickupAction", function(slot, copy)
        pickup=nil
        if H.db.enabled and not InCombatLockdown() and positive(slot) then
            local cursor=carried()
            if cursor then pickup={slot=slot, copy=copy, cursor=cursor} end
        end
    end)
end
function H.cursorChanged()
    if GetCursorInfo() then H.cancelAbilityDrag() end
    if pickup and not matches(pickup.cursor,carried()) then pickup=nil end
    H.refreshDropTargets()
end
local function macro(id)
    local name=type(id)=="string" and id or (positive(id) and GetMacroInfo(id))
    if name and H.macro(name) then return {kind="macro",id=name} end
    return nil,"Give the macro a unique name before assigning it."
end
local function slotAction(slot)
    if not positive(slot) or not GetActionInfo then return end
    local ok,kind,id=pcall(GetActionInfo,slot)
    if not ok then return end
    if kind=="macro" then
        local text=C_ActionBar and C_ActionBar.GetActionText and C_ActionBar.GetActionText(slot)
        return macro(text or id)
    end
    if (kind=="spell" or kind=="item") and positive(id) then return {kind=kind,id=id} end
end
local function cursorAction(cursor)
    if cursor.kind=="action" then return slotAction(cursor.id) end
    if cursor.kind=="macro" then return macro(cursor.id) end
    if cursor.kind=="item" and positive(cursor.id) then return {kind="item",id=cursor.id} end
    if cursor.kind=="spell" then
        local id=cursor.extra
        if not positive(id) and positive(cursor.id) and C_SpellBook then
            local banks=Enum.SpellBookSpellBank
            local bank=cursor.book=="pet" and banks.Pet or (type(cursor.book)=="number" and cursor.book or banks.Player)
            local ok,info=pcall(C_SpellBook.GetSpellBookItemInfo,cursor.id,bank)
            id=ok and info and info.spellID
        end
        if positive(id) then return {kind="spell",id=id} end
    end
end

-- The secure cast button is never used as a click-to-place target while carrying an action.
function H.receiveCursor(control,layer,stance)
    if InCombatLockdown() then return nil,"Drop actions after combat." end
    local cursor=carried()
    if not cursor then return nil,"Pick up a spell, item, or macro first." end
    local layout,inputs,records=H.current()
    if not layout.byID[control] or not H.layers[layer] then return nil,"Select a visible control first." end
    stance=layer==1 and (stance or H.currentStance()) or 0
    if stance~=0 and not H.stanceNames[stance] then return nil,"This stance is no longer available." end
    local allowed,why=H.canAssign(layout,inputs,records,control,layer)
    if not allowed then return nil,why end

    local source=pickup and matches(pickup.cursor,cursor) and pickup
    local action,reason=cursorAction(cursor)
    local supported=cursor.kind=="action" or cursor.kind=="spell" or cursor.kind=="item" or cursor.kind=="macro"
    if not action and source and source.copy and supported then action=slotAction(source.slot) end
    if not action and not (source and supported and not source.copy) then
        return nil,reason or "This action cannot be copied. Choose a learned spell in the editor."
    end
    local restored=false
    if source and not source.copy then
        local existing=slotAction(source.slot)
        local occupied=C_ActionBar.HasAction(source.slot)
        if occupied and not (action and existing and existing.kind==action.kind and existing.id==action.id) then
            return nil,"The source slot changed. Return the carried action to your bar."
        elseif not occupied then
            -- Restore only the emptied slot that supplied this exact cursor payload.
            if not PlaceAction then return nil,"Return the action to your bar and use Choose spell." end
            PlaceAction(source.slot)
            existing=slotAction(source.slot)
            if GetCursorInfo() or not existing or (action and action.kind~=existing.kind) then
                return nil,"Could not confirm the source action. Choose the spell from the editor."
            end
            action,restored=existing,true
        end
    end
    if not action then return nil,"This action cannot be copied." end
    local ok,why=H.put(control,layer,action,stance)
    if not ok then return nil,why end
    if not restored then ClearCursor() end
    pickup=nil
    local applied,err=H.apply()
    if not applied then return nil,tostring(err) end
    local input=H.live.inputs[control]
    if layout.family=="keyboard" and input then
        return true,H.actionLabel(action).." assigned to "..H.layers[layer].prefix:upper()..input..(stance~=0 and (" in "..H.stanceNames[stance]) or "").."."
    end
    return true,H.actionLabel(action).." / "..layout.byID[control].label.." / "..H.layerName(layer,stance)
end

function H.learnedSpells()
    local spells,seen={},{}
    local bank=Enum.SpellBookSpellBank.Player
    for line=1,C_SpellBook.GetNumSpellBookSkillLines() do
        local tab=C_SpellBook.GetSpellBookSkillLineInfo(line)
        if tab and not tab.shouldHide and not tab.offSpecID then
            for slot=tab.itemIndexOffset+1,tab.itemIndexOffset+tab.numSpellBookItems do
                local info=C_SpellBook.GetSpellBookItemInfo(slot,bank)
                if info and info.itemType==Enum.SpellBookItemType.Spell and positive(info.spellID)
                    and not info.isPassive and not info.isOffSpec and not seen[info.spellID] then
                    local name=info.name or C_Spell.GetSpellName(info.spellID)
                    if name and name~="" then
                        spells[#spells+1]={id=info.spellID,name=name,detail=info.subName~="" and info.subName or tab.name,
                            icon=info.iconID,group=tab.name}
                        seen[info.spellID]=true
                    end
                end
            end
        end
    end
    table.sort(spells,function(a,b)
        if a.name==b.name then return a.id>b.id end
        return a.name<b.name
    end)
    return spells
end
