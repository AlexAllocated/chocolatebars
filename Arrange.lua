local _,H=...
local targets,surfaces={},{}
local drag,catcher,missingIcon
local idleTimer

local function arrangeDragInProgress()
    if drag or GetCursorInfo() then return true end
    for view in pairs(H.editMode.handles) do
        if view.drag then return true end
    end
    return false
end

function H.resetArrangeTimeout()
    if idleTimer then idleTimer:Cancel(); idleTimer=nil end
    if not H.arranging or arrangeDragInProgress() then return end
    idleTimer=C_Timer.NewTimer(30,function()
        idleTimer=nil
        if H.arranging and not arrangeDragInProgress() then H.setArranging(false) end
    end)
end

function H.registerDragTarget(frame,tile)
    targets[frame]=tile
end
function H.registerDragSurface(frame)
    surfaces[frame]=true
end

-- Pick up a copy using the same APIs as the spellbook and collection panels.
-- These calls give both internal drags and displaced abilities a native cursor.
local function pickUp(action)
    local kind,id=action.kind,action.id
    if kind=="spell" then C_Spell.PickupSpell(id)
    elseif kind=="item" then C_Item.PickupItem(id)
    elseif kind=="macro" then
        local macro=H.macro(id)
        if macro then PickupMacro(macro.index) end
    elseif kind=="equipmentset" then C_EquipmentSet.PickupEquipmentSet(id)
    elseif kind=="toy" then C_ToyBox.PickupToyBoxItem(id)
    elseif kind=="mount" then
        for i=1,C_MountJournal.GetNumDisplayedMounts() do
            if C_MountJournal.GetDisplayedMountID(i)==id then C_MountJournal.Pickup(i); return end
        end
        local spell=select(4,H.collectionInfo(kind,id))
        if spell then C_Spell.PickupSpell(spell) end
    elseif kind=="flyout" then
        local bank=Enum.SpellBookSpellBank.Player
        for i=1,C_SpellBook.GetNumSpellBookSkillLines() do
            local tab=C_SpellBook.GetSpellBookSkillLineInfo(i)
            for slot=tab.itemIndexOffset+1,tab.itemIndexOffset+tab.numSpellBookItems do
                local info=C_SpellBook.GetSpellBookItemInfo(slot,bank)
                if info and info.itemType==Enum.SpellBookItemType.Flyout and info.actionID==id then
                    C_SpellBook.PickupSpellBookItem(slot,bank); return
                end
            end
        end
    end
end

local function currentSource(from)
    local _,_,records=H.current()
    if InCombatLockdown() or H.db.layout~=from.layout or records~=from.records then return false end
    if from.slot then
        local slot,command=H.linkedCell(from.id,from.layer,from.stance)
        if not slot or slot.id~=from.slot or command~=from.command then return false end
        local current=H.slotAssignment(slot.id)
        return current and current.kind==from.action.kind and current.id==from.action.id
    end
    local saved=H.cellAction(records[from.id],from.layer,from.stance)
    return saved==from.savedAction and saved.kind==from.action.kind and H.effectiveSpellAction(saved).id==from.action.id
end

function H.isDraggingAbility()
    return drag~=nil
end
-- A displaced mapping has no source key. Its saved identity matters when
-- the client supplies a mount spell or cannot pick up a missing macro.
function H.displacedAbility(cursor)
    if drag and not drag.id and (H.sameCursorPayload(drag.cursor,cursor) or (not drag.cursor and not cursor)) then
        return drag.action
    end
end
function H.hasDropPayload()
    return GetCursorInfo()~=nil or (drag~=nil and not drag.id and not drag.cursor)
end
function H.cancelAbilityDrag()
    if not drag then return end
    local cursor=drag.cursor
    drag=nil
    catcher:Hide()
    if missingIcon then missingIcon:Hide() end
    if H.sameCursorPayload(cursor,H.cursorPayload()) then ClearCursor() end
    H.resetArrangeTimeout()
    H.refreshDropTargets()
end

function H.abilityCursorChanged(cursor)
    -- Empty cursor notifications also fire while hovering. Only a held payload
    -- or a timer waiting for a drag to finish changes the idle countdown.
    if H.arranging and (cursor or not idleTimer) then H.resetArrangeTimeout() end
    if not drag or H.sameCursorPayload(drag.cursor,cursor) then return end
    if cursor then H.cancelAbilityDrag()
    elseif drag.cursor then
        -- The client may clear its cursor during the same right-click that
        -- removes the assignment. Give GLOBAL_MOUSE_DOWN time to arrive.
        local from=drag
        C_Timer.After(0,function()
            if drag==from and not GetCursorInfo() then H.cancelAbilityDrag() end
        end)
    end
end

local function removeOffLayer()
    local from=drag
    if not from then return end
    for frame in pairs(surfaces) do
        if frame:IsVisible() and frame:IsMouseOver() then return end
    end
    local cursor=H.cursorPayload()
    H.cancelAbilityDrag()
    if not from.id or (cursor and not H.sameCursorPayload(from.cursor,cursor)) or not currentSource(from) then return end
    local replacement=H.vacatedCellValue(from.records[from.id],from.layer,from.stance)
    local ok,msg
    if from.slot then ok,msg=H.unbindLinkedCell(from.id,from.layer,from.stance)
    else ok,msg=H.assignAbility(from.id,from.layer,replacement,from.stance) end
    if ok then
        local layout=H.current()
        msg="Removed "..H.actionLabel(from.action).." from "..H.layerName(from.layer,from.stance).." "..layout.byID[from.id].label.."."
        H.refreshEditor()
    end
    H.feedback(msg,ok)
end

local function startCatching()
    if not catcher then
        -- Catch world drops below normal UI frames so the engine doesn't
        -- discard the payload when the player releases the left button.
        catcher=CreateFrame("Frame",nil,UIParent)
        catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("BACKGROUND"); catcher:SetFrameLevel(0)
        catcher:EnableMouse(true); catcher:EnableKeyboard(true)
        catcher:SetScript("OnReceiveDrag",function() end)
        catcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
        catcher:SetScript("OnEvent",function(_,_,button)
            if button=="RightButton" then removeOffLayer() end
        end)
        catcher:SetScript("OnKeyDown",function(self,key)
            if InCombatLockdown() then return end
            self:SetPropagateKeyboardInput(key~="ESCAPE")
            if key=="ESCAPE" then H.cancelAbilityDrag() end
        end)
    end
    catcher:SetPropagateKeyboardInput(true)
    catcher:Show()
end

-- An unlearned spell or deleted macro can still have a saved assignment.
-- Keep it movable/removable when the client cannot supply a native cursor.
local function showMissingIcon(action)
    if not missingIcon then
        missingIcon=CreateFrame("Frame",nil,UIParent)
        missingIcon:SetFrameStrata("TOOLTIP"); missingIcon:SetSize(38,38); missingIcon:EnableMouse(false)
        missingIcon.icon=missingIcon:CreateTexture(nil,"ARTWORK"); missingIcon.icon:SetAllPoints()
        missingIcon:SetScript("OnUpdate",function(self)
            local x,y=GetCursorPosition()
            local scale=UIParent:GetEffectiveScale()
            self:ClearAllPoints(); self:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMLEFT",x/scale-2,y/scale+2)
        end)
    end
    missingIcon.icon:SetTexture(H.actionIcon(action)); missingIcon:Show()
end

local function beginCarry(from)
    GameTooltip:Hide()
    pcall(pickUp,from.id and from.action or H.effectiveSpellAction(from.action))
    from.cursor=H.cursorPayload()
    drag=from
    H.resetArrangeTimeout()
    startCatching()
    if not from.cursor then showMissingIcon(from.action) end
    H.refreshDropTargets()
end

function H.carryDisplacedAbility(action)
    beginCarry({action=action})
end

function H.startAbilityDrag(tile)
    if drag or InCombatLockdown() or GetCursorInfo() or not tile.displayAction then return end
    local _,_,records=H.current()
    local from={layout=H.db.layout,records=records,id=tile.key.id,layer=tile.displayLayer,stance=tile.displayStance or 0,action=tile.displayAction}
    if from.action.kind=="native" then
        from.slot,from.command=from.action.id,tile.displayBinding
        from.action=H.slotAssignment(from.slot)
        if not from.command or not from.action then return end
    else
        from.savedAction=H.cellAction(records[from.id],from.layer,from.stance)
        if not from.savedAction then return end
    end
    if currentSource(from) then beginCarry(from) end
end

function H.dropAbilityOn(tile,releaseLayer)
    if not drag or not drag.id then return false end
    local from,cursor=drag,H.cursorPayload()
    H.cancelAbilityDrag()
    if (from.cursor or cursor) and not H.sameCursorPayload(from.cursor,cursor) then return true end
    if not tile or not tile:IsVisible() or not currentSource(from) then return true end
    local layout=H.current()
    local layer=tile.fixedLayer or tile.widget.routes[releaseLayer or H.layerNow()]
    local stance=layer==1 and (tile.fixedLayer and tile.displayStance or H.currentStance()) or 0
    if from.id==tile.key.id and from.layer==layer and from.stance==stance then return true end
    local ok,why=H.transferAbility(from.id,from.layer,tile.key.id,layer,"swap",from.stance,stance)
    if ok then
        if not H.isDraggingAbility() then
            local function cell(id,n,form) return H.layerName(n,form).." "..layout.byID[id].label end
            why="Moved "..cell(from.id,from.layer,from.stance).." to "..cell(tile.key.id,layer,stance).."."
        end
        H.refreshEditor()
    end
    H.feedback(why,ok)
    return true
end

function H.finishAbilityDrag()
    if not drag or not drag.id then return end
    local released,layer=drag,H.layerNow()
    -- OnReceiveDrag can arrive first. Only act on the topmost target once.
    C_Timer.After(0,function()
        if drag~=released then return end
        local tile=targets[GetMouseFoci()[1]]
        if tile then H.dropAbilityOn(tile,layer) end
    end)
end

function H.setArranging(enabled)
    if enabled and (InCombatLockdown() or not H.db.enabled or H.editMode.active) then
        H.feedback("Arrange abilities outside combat and Edit Mode.",false); return
    end
    H.arranging=enabled
    H.cancelAbilityDrag()
    H.resetArrangeTimeout()
    H.refreshDropTargets(true)
    H.updateArrangeButtons()
    if enabled then
        local move=H.live and H.live.titleBars=="hidden" and "Move bars in Edit Mode." or "Drag a title to move its bar."
        H.feedback(move.." Drag an ability to move it. Replaced abilities go on your cursor.",true)
    end
end
