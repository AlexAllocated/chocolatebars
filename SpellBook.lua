local _,H=...
local book
local hooked={}
local function newIndex() return {slots={},spells={},flyouts={},petButtons={},petActions={}} end
local mapped,scratch=newIndex(),newIndex()

local function id(value)
    return H.public(value) and type(value)=="number" and value>0
end
local function onScreen(frame)
    if not frame then return false end
    local shown=frame:IsVisible()
    if not H.public(shown) or not shown then return false end
    local alpha=frame:GetEffectiveAlpha()
    return H.public(alpha) and alpha>0
end
local function addSpell(spellID)
    if id(spellID) and not scratch.spells[spellID] then
        scratch.spells[spellID]=true
        local base=C_Spell.GetBaseSpell(spellID)
        if id(base) then scratch.spells[base]=true end
    end
end
local function addSlot(slot)
    if scratch.slots[slot] then return end
    scratch.slots[slot]=true
    local kind,actionID=GetActionInfo(slot)
    if not H.public(kind) then return end
    if kind=="spell" then addSpell(actionID); addSpell(H.nativeSpellID(slot))
    elseif kind=="macro" then
        local action=H.slotAssignment(slot)
        local m=action and H.macro(action.id,action.scope)
        if m then addSpell(GetMacroSpell(m.index)) end
    end
end
local function hudAction(action)
    if action.kind=="spell" then addSpell(action.id)
    elseif action.kind=="petaction" then
        scratch.petActions[action.id]=true
        addSpell(action.id)
    elseif (action.kind=="native" or action.kind=="slot") and id(action.id) then
        addSlot(action.id)
    elseif action.kind=="flyout" then scratch.flyouts[action.id]=true
    elseif action.kind=="mount" or action.kind=="special" then addSpell(select(4,H.collectionInfo(action.kind,action.id)))
    elseif action.kind=="macro" then
        local macro=H.macro(action.id,action.scope)
        if macro then addSpell(GetMacroSpell(macro.index)) end
    end
end
local function actionButton(button)
    if not onScreen(button) then return end
    local slot=button.action
    if not id(slot) then return end
    addSlot(slot)
end
local function collectBar(bar)
    if onScreen(bar) then
        for _,button in ipairs(bar.actionButtons or {}) do actionButton(button) end
    end
end
local function collect()
    for _,set in pairs(scratch) do wipe(set) end
    H.forEachMappedHUDAction(hudAction)
    for _,name in ipairs(H.playerBarNames) do
        collectBar(_G[name])
    end
    if onScreen(OverrideActionBar) then
        for i=1,NUM_OVERRIDE_BUTTONS do actionButton(OverrideActionBar["SpellButton"..i]) end
    end
    actionButton(ExtraActionButton1)
    if onScreen(StanceBar) then
        for _,button in ipairs(StanceBar.actionButtons) do
            if onScreen(button) then addSpell(select(4,GetShapeshiftFormInfo(button:GetID()))) end
        end
    end
    if onScreen(PetActionBar) then
        for _,button in ipairs(PetActionBar.actionButtons) do
            if onScreen(button) then
                local index=button:GetID()
                scratch.petButtons[index]=true
                addSpell(select(7,GetPetActionInfo(index)))
            end
        end
    end
    if onScreen(PossessActionBar) then
        for _,button in ipairs(PossessActionBar.actionButtons) do
            if onScreen(button) then addSpell(select(2,GetPossessInfo(button:GetID()))) end
        end
    end
    if onScreen(GamepadMainActionBarFrame) then
        for _,bar in pairs(GamepadMainActionBarFrame:GetActionBars() or {}) do collectBar(bar) end
    end
end
local function changed()
    for key,prior in pairs(mapped) do
        local current=scratch[key]
        for value in pairs(prior) do if not current[value] then return true end end
        for value in pairs(current) do if not prior[value] then return true end end
    end
    return false
end
local function intersects(set,slots)
    if slots then
        for _,slot in ipairs(slots) do if id(slot) and set[slot] then return true end end
    end
    return false
end

-- Hook only the spellbook's displayed rows. Blizzard owns the synchronized
-- glow, tooltip, click binding and pickup states on those pooled frames.
local function updateItem(item)
    if not H.live or not H.live.enabled or not book:IsVisible() or not item:HasValidData()
        or not item.elementData.showActionBarStatus or item.spellGrabbed or item.inClickBindMode
        or item.isUnlearned or item.isTrainable then return end
    local info=item.spellBookItemInfo
    if not info or info.isPassive or info.isOffSpec or not id(info.actionID) then return end
    local types=Enum.SpellBookItemType
    local status=ActionButtonUtil.ActionBarActionStatus
    local found
    if info.itemType==types.Spell then
        local spell=info.spellID
        if not id(spell) or C_Spell.IsAutoAttackSpell(spell) or C_Spell.IsRangedAutoAttackSpell(spell)
            or C_Spell.IsSpellPassive(info.actionID) then return end
        found=mapped.spells[spell] or mapped.spells[info.actionID]
            or intersects(mapped.slots,C_ActionBar.FindSpellActionButtons(info.actionID))
    elseif info.itemType==types.Flyout then
        found=mapped.flyouts[info.actionID] or intersects(mapped.slots,C_ActionBar.FindFlyoutActionButtons(info.actionID))
    elseif info.itemType==types.PetAction then
        if C_PetInfo.IsPetActionPassive(info.actionID) then return end
        found=mapped.petActions[H.petActionID(info.actionID)] or (id(info.spellID) and mapped.spells[info.spellID])
            or intersects(mapped.slots,C_ActionBar.FindPetActionButtons(info.actionID))
            or intersects(mapped.petButtons,C_ActionBar.GetPetActionPetBarIndices(info.actionID))
    else return end
    local result=found and status.NotMissing or status.MissingFromAllBars
    if not found and info.itemType==types.Spell then
        result=ActionButtonUtil.OverrideStatusForUnplacedSpell(result,info.actionID,true)
    end
    if item.actionBarStatus~=result then
        item.actionBarStatus=result
        item:UpdateActionBarAnim()
    end
end
local function refreshRow(item)
    if not item.spellBookItemInfo or not item.UpdateActionBarStatus then return end
    if not hooked[item] then
        hooksecurefunc(item,"UpdateActionBarStatus",updateItem)
        hooked[item]=true
    end
    item:UpdateActionBarStatus()
end
local function refresh(force)
    if not book or not book:IsVisible() then return end
    if H.live and H.live.enabled then
        collect()
        local dirty=force or changed()
        mapped,scratch=scratch,mapped
        if not dirty then return end
    elseif not force then return end
    book:ForEachDisplayedSpell(refreshRow)
end
function H.refreshSpellBook() refresh(true) end
local watched={}
local function watchHighlights()
    local function observe(name,callback)
        if not watched[name] and type(_G[name])=="function" then
            hooksecurefunc(name,callback)
            watched[name]=true
        end
    end
    observe("UpdateOnBarHighlightMarksBySpell",function(id) H.findOnBars("spell",id) end)
    observe("UpdateOnBarHighlightMarksByFlyout",function(id) H.findOnBars("flyout",id) end)
    observe("UpdateOnBarHighlightMarksByPetAction",function(id) H.findOnBars("petaction",H.petActionID(id)) end)
    observe("ClearOnBarHighlightMarks",function() H.findOnBars() end)
end
function H.attachSpellBook()
    watchHighlights()
    local frame=PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame
    if not frame or frame==book then return end
    book=frame
    EventRegistry:RegisterCallback("PlayerSpellsFrame.SpellBookFrame.DisplayedSpellsChanged",H.refreshSpellBook,H)
    frame:HookScript("OnShow",H.refreshSpellBook)
    frame:HookScript("OnHide",function() H.findOnBars() end)
    -- Blizzard bar visibility, paging and opacity can change without a slot
    -- changing. Observe those transitions only while the spellbook is open.
    local elapsed=0
    frame:HookScript("OnUpdate",function(_,seconds)
        if not H.live or not H.live.enabled then return end
        elapsed=elapsed+seconds
        if elapsed>=.5 then elapsed=0; refresh(false) end
    end)
    H.refreshSpellBook()
end
