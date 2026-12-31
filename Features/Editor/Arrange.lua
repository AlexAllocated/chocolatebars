local _,H=...
local L=H.L
local targets,surfaces={},{}
local drag,catcher,missingIcon
local nativeTargets={}
local nativeDropInProgress,justDropped

local function arrangeDragInProgress()
    if drag or H.editMode.resize or GetCursorInfo() then return true end
    for view in pairs(H.editMode.handles) do
        if view.drag then return true end
    end
    return false
end

function H.resetArrangeTimeout()
    if H.runtime then H.runtime.features.Editor:Cancel("idle") end
    if not H.arranging or arrangeDragInProgress() then return end
    H.defer("Editor","idle",30,function()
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
    elseif kind=="petaction" then H.pickupPetAbility(id)
    elseif kind=="special" then H.pickupSpecial(id)
    elseif kind=="item" then C_Item.PickupItem(id)
    elseif kind=="macro" then
        local macro=H.macro(id,action.scope)
        if macro then PickupMacro(macro.index) end
    elseif kind=="equipmentset" then C_EquipmentSet.PickupEquipmentSet(id)
    elseif kind=="battlepet" and C_PetJournal and C_PetJournal.PickupPet then C_PetJournal.PickupPet(id)
    elseif kind=="outfit" and C_TransmogOutfitInfo and C_TransmogOutfitInfo.PickupOutfit then C_TransmogOutfitInfo.PickupOutfit(id)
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

-- Drags and the Key mappings menu both retain the source even when the
-- player selects a destination on another device or modifier layer.
function H.transferSource(id,layer,stance,action,command)
    if not action then return end
    local _,_,records=H.current()
    local from={layout=H.db.layout,records=records,id=id,layer=layer,stance=stance or 0,action=action}
    if action.kind=="native" then
        from.slot,from.command=action.id,command
        from.action=H.slotAssignment(from.slot)
        if not from.command or not from.action then return end
    elseif action.kind~="binding" then
        from.savedAction=H.cellAction(records[id],layer,stance)
        if not from.savedAction then return end
    end
    return from
end

function H.transferSourceUnchanged(from)
    local _,_,records=H.current(from.layout)
    if records~=from.records then return false end
    if from.action.kind=="binding" then return H.shortcutUnchanged(from.action,from.id,from.layer) end
    if from.slot then
        local slot,command=H.linkedCell(from.id,from.layer,from.stance,from.layout)
        if not slot or slot.id~=from.slot or command~=from.command then return false end
        local current=H.slotAssignment(slot.id)
        return H.sameMapping(current,from.action)
    end
    local saved=H.cellAction(records[from.id],from.layer,from.stance)
    return saved==from.savedAction and H.sameMapping(H.effectiveSpellAction(saved),from.action)
end

local function currentSource(from)
    return not InCombatLockdown() and H.db.layout==from.layout and H.transferSourceUnchanged(from)
end

function H.draggedCommand()
    return drag and drag.action.kind=="binding" and drag.action.id or nil
end
function H.shortcutCursor()
    return drag and drag.shortcutCursor
end
function H.isDraggingAbility()
    return drag~=nil
end
-- Displaced mappings and copies have no source to vacate. Preserve their
-- saved identity even when the client supplies a different cursor or none.
function H.displacedAbility(cursor)
    if drag and not drag.id and (H.sameCursorPayload(drag.cursor,cursor) or (not drag.cursor and not cursor)) then
        return drag.action,drag.copyOf
    end
end
function H.hasDropPayload()
    return GetCursorInfo()~=nil or (drag~=nil and not drag.id and not drag.cursor)
end
local function endCarry(keepCursor)
    if not drag then return end
    local cursor,source=drag.cursor,drag.id
    drag=nil
    catcher:Hide()
    if missingIcon then missingIcon:Hide() end
    if source then H.setCarriedCell(nil) end
    for _,target in pairs(nativeTargets) do target:Hide() end
    if not keepCursor and H.sameCursorPayload(cursor,H.cursorPayload()) then ClearCursor() end
    H.resetArrangeTimeout()
    H.refreshDropTargets()
    H.refreshKeyTooltip()
end

function H.cancelAbilityDrag()
    endCarry(false)
end

function H.abilityCursorChanged(cursor)
    if nativeDropInProgress then return end
    -- Empty cursor notifications also fire while hovering. Only a held payload
    -- or a timer waiting for a drag to finish changes the idle countdown.
    if H.arranging and (cursor or not H.runtime.features.Editor:Pending("idle")) then H.resetArrangeTimeout() end
    if not drag or H.sameCursorPayload(drag.cursor,cursor) then return end
    if cursor then H.cancelAbilityDrag()
    elseif drag.cursor then
        -- The client may clear its cursor during the same right-click that
        -- removes the assignment. Give GLOBAL_MOUSE_DOWN time to arrive.
        local from=drag
        H.defer("Editor",{},0,function()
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
    if from.action.kind=="binding" then
        ok,msg=H.clearShortcut(from.id,from.layer,from.action)
    elseif from.slot then ok,msg=H.unbindLinkedCell(from.id,from.layer,from.stance)
    else ok,msg=H.assignAbility(from.id,from.layer,replacement,from.stance) end
    if ok then
        local layout=H.current()
        msg=H.F("Removed {1} from {2} {3}.",H.actionLabel(from.action), H.layerName(from.layer,from.stance), layout.byID[from.id].label)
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

-- Keep unlearned spells and deleted macros visible if pickup failed.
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
    missingIcon.icon:SetTexture(H.actionIcon(action))
    missingIcon:Show()
end

local function showNativeTargets()
    for _,barName in ipairs(H.playerBarNames) do
        local bar=_G[barName]
        if bar and bar:IsVisible() then
            for i=1,12 do
                local name=barName=="MainActionBar" and ("ActionButton"..i) or (barName.."Button"..i)
                local button=(bar.actionButtons and bar.actionButtons[i]) or _G[name]
                if button and button.OnReceiveDrag then
                    local target=nativeTargets[button]
                    if not target then
                        target=CreateFrame("Button",nil,button)
                        nativeTargets[button]=target
                        target:SetAllPoints(button)
                        target:EnableMouse(true)
                        -- Let the native slot handle hover while this target owns the drop.
                        target:SetPropagateMouseMotion(true)
                        target:RegisterForClicks("LeftButtonUp")
                        local function drop() H.dropOnBlizzardButton(button) end
                        target:SetScript("OnReceiveDrag",drop)
                        target:SetScript("OnClick",drop)
                    end
                    target:Show()
                end
            end
        end
    end
end

local function trackCarry(from)
    from.cursor=H.cursorPayload()
    drag=from
    H.resetArrangeTimeout()
    startCatching()
    if from.cursor then showNativeTargets()
    elseif from.action.kind=="binding" then from.shortcutCursor=H.bindingCursorTexture(from.action.id)
    else showMissingIcon(from.action) end
    if from.id then H.setCarriedCell(from) end
    H.refreshDropTargets()
    H.refreshKeyTooltip()
end

local function beginCarry(from)
    if from.action.kind=="binding" then return trackCarry(from) end
    from.nativeAction=from.id and from.action or H.effectiveSpellAction(from.action)
    pcall(pickUp,from.nativeAction)
    trackCarry(from)
end

local function placedActionMatches(action,slot)
    local placed=H.slotAssignment(slot)
    if not placed then return false end
    if H.sameMapping(placed,action) then return true end
    if action.kind=="petaction" and placed.kind=="spell" and action.id==placed.id then return true end
    -- Some mount cursors place the summon spell rather than the journal ID.
    return action.kind=="mount" and placed.kind=="spell" and placed.id==select(4,H.collectionInfo("mount",action.id))
end

function H.dropOnBlizzardButton(button)
    local from=drag
    if not from or not from.cursor or nativeDropInProgress or InCombatLockdown() or not button:IsVisible()
        or not H.sameCursorPayload(from.cursor,H.cursorPayload()) or (from.id and not currentSource(from)) then return end
    from.dropAttempted=true
    if justDropped and justDropped.button==button and justDropped.carry==from then return end
    local slot=button.action
    if not H.public(slot) or type(slot)~="number" or slot<1 then return end
    if from.slot==slot or (from.copyOf and from.copyOf.slot==slot) then H.cancelAbilityDrag(); return end

    local expected=from.nativeAction or from.action
    local previous=H.slotAssignment(slot)
    local wasOccupied=C_ActionBar.HasAction(slot)
    local alreadyMatched=placedActionMatches(expected,slot)
    local nativePickup
    -- Wait for Blizzard's own handler to accept the drop before vacating the
    -- source. Its cursor events may fire inside the call, including on swaps.
    nativeDropInProgress=true
    local function place()
        if from.slot then
            -- A mirrored ChocolateBars key represents the live Blizzard slot.
            -- Move its actual contents, keeping its native keybindings intact.
            ClearCursor()
            PickupAction(from.slot)
            nativePickup=H.cursorPayload()
            if C_ActionBar.HasAction(from.slot) or not nativePickup then return false end
        end
        local held=H.cursorPayload()
        button:OnReceiveDrag()
        return placedActionMatches(expected,slot) and (not alreadyMatched or not H.sameCursorPayload(held,H.cursorPayload()))
    end
    local ran,placed=pcall(place)
    if not ran or not placed then
        if from.slot then
            if not C_ActionBar.HasAction(from.slot) and H.sameCursorPayload(nativePickup,H.cursorPayload()) then
                pcall(PlaceAction,from.slot)
            end
            endCarry(true)
        elseif not H.sameCursorPayload(from.cursor,H.cursorPayload()) then
            endCarry(true)
        end
        nativeDropInProgress=nil
        H.feedback(L("WoW could not confirm the drop onto that action slot."),false)
        return
    end
    local displaced=H.cursorPayload()
    -- The player now owns the destination, even if it previously backed
    -- the same held spell. Cleanup must not remove their placement.
    local owned=H.heldSlotOwnership()
    local previousOwner=owned[slot]
    owned[slot]=nil
    if from.slot then owned[from.slot]=false end
    endCarry(true)
    if from.id and not from.slot then
        local value=H.vacatedCellValue(from.records[from.id],from.layer,from.stance)
        local ok,why=H.assignAbility(from.id,from.layer,value,from.stance)
        if not ok then
            -- The source edit rolled back. Undo the native placement as well,
            -- but only while the destination and cursor still belong to us.
            local cursor=H.cursorPayload()
            if placedActionMatches(expected,slot) and (H.sameCursorPayload(displaced,cursor) or (not displaced and not cursor)) then
                local restored
                if wasOccupied and displaced then
                    restored=pcall(PlaceAction,slot) and previous and placedActionMatches(previous,slot)
                elseif not wasOccupied and not displaced then
                    restored=pcall(PickupAction,slot) and not C_ActionBar.HasAction(slot)
                end
                if restored then
                    owned[slot]=previousOwner
                    if GetCursorInfo() then ClearCursor() end
                end
            end
            nativeDropInProgress=nil
            H.feedback(why,false)
            H.resetArrangeTimeout()
            H.refreshDropTargets()
            return
        end
    end
    nativeDropInProgress=nil
    if previous and GetCursorInfo() then
        -- Keep Blizzard's actual displaced cursor, including opaque slot tokens.
        trackCarry({action=previous})
        local completed={button=button,carry=drag}
        justDropped=completed
        H.defer("Editor",{},0,function() if justDropped==completed then justDropped=nil end end)
    end
    H.refreshEditor()
end

-- Copy a chosen rank using the normal cursor, cancellation and drop
-- transaction. The flyout has no source cell to vacate.
function H.carrySpellRank(id)
    if drag or GetCursorInfo() or InCombatLockdown() then return end
    local menu=H.spellRankMenu(id)
    if not menu then return end
    H.closeFlyouts()
    beginCarry({action={kind="spell",id=id,pinnedRank=menu[1].id~=id or nil},copyOf={rank=id}})
end

function H.carryDisplacedAbility(action)
    beginCarry({action=action})
end

local function pickupSource(tile)
    if drag or InCombatLockdown() or GetCursorInfo() or not tile.key then return end
    if tile.widget then H.focusDevice(tile.widget.layoutID) end
    local action=tile.displayAction
    if not action then
        local command=H.draggableShortcut(tile)
        if not command then return end
        action=H.shortcutAt(tile.key.id,tile.displayLayer,command,tile.displayStance or 0)
    end
    local from=H.transferSource(tile.key.id,tile.displayLayer,tile.displayStance,action,tile.displayBinding)
    if from and currentSource(from) then return from end
end

function H.startAbilityDrag(tile)
    local from=pickupSource(tile)
    if from then beginCarry(from) end
end

function H.copyAbility(tile)
    if not H.arranging then return end
    local from=pickupSource(tile)
    if not from then return end
    -- Only a move carries an id. A copy never hides the key or removes
    -- its mapping, even on a world right-click or a Blizzard bar drop.
    -- Shortcut descriptors retain their binding context and bank identity.
    local action=from.action
    if action.kind~="binding" then action=CopyTable(from.savedAction or action) end
    beginCarry({action=action,copyOf=from})
    H.feedback(H.F("Place {1} on another key, or press Escape.",H.actionLabel(action)),true)
end

function H.copyDropProblem(tile)
    if not drag or not drag.copyOf then return end
    local device=tile.widget.layoutID
    local layout,inputs,records=H.current(device)
    local layer=tile.widget.routes[H.layerNow()]
    local _,why=H.canAssign(layout,inputs,records,tile.key.id,layer,device,H.draggedCommand())
    return why
end

function H.dropAbilityOn(tile,releaseLayer)
    if not drag or not (drag.id or drag.copyOf) then return false end
    local from,cursor=drag,H.cursorPayload()
    from.dropAttempted=true
    if from.id then H.cancelAbilityDrag() end
    if (from.cursor or cursor) and not H.sameCursorPayload(from.cursor,cursor) then return true end
    if not tile or not tile:IsVisible() or InCombatLockdown() then return true end
    -- Resolve the actual drop target before changing anything. Editor focus
    -- and the native cursor do not identify the destination of a copy.
    local device=tile.widget and tile.widget.layoutID or tile.cellDevice or H.db.layout
    local layout,_,records=H.current(device)
    local layer=tile.fixedLayer or tile.widget.routes[releaseLayer or H.layerNow()]
    local stance=tile.fixedLayer and tile.displayStance or H.currentStance()
    layer,stance=H.mappingPage(tile.key.id,layer,stance,device)
    if from.copyOf then
        local ok,why=H.placeCopy(tile.key.id,layer,stance,from.action,from.copyOf,device)
        if ok then H.refreshEditor() end
        H.feedback(why,ok)
        return true
    end
    local shortcut=from.action.kind=="binding"
    if not shortcut and not currentSource(from) then
        H.feedback(L("The source mapping changed. Start the transfer again."),false)
        return true
    end
    if records==from.records and from.id==tile.key.id and from.layer==layer and from.stance==stance then return true end
    local ok,why
    if shortcut then
        ok,why=H.moveShortcut(from.action,tile.key.id,layer,stance,from.id,from.layer,device)
    else
        ok,why=H.transferAbility(from.id,from.layer,tile.key.id,layer,"swap",from.stance,stance,from.layout,device)
    end
    if ok then
        if not shortcut and not H.isDraggingAbility() then
            local function cell(view,id,n,form)
                local prefix=from.layout~=device and (H.deviceName(view).." / ") or ""
                return prefix..H.layerName(n,form).." "..view.byID[id].label
            end
            why=H.F("Moved {1} to {2}.",cell(H.current(),from.id,from.layer,from.stance),cell(layout,tile.key.id,layer,stance))
        end
        H.refreshEditor()
    end
    H.feedback(why,ok)
    return true
end

function H.finishAbilityDrag()
    if not drag or not (drag.id or drag.copyOf) then return end
    local released,layer=drag,H.layerNow()
    -- A rejected copy stays on the cursor. Only fall back if no target
    -- handled this release, regardless of the order of the two events.
    H.defer("Editor",{},0,function()
        if drag~=released or released.dropAttempted then return end
        local frame=GetMouseFoci()[1]
        if targets[frame] then H.dropAbilityOn(targets[frame],layer); return end
        for button,target in pairs(nativeTargets) do
            if frame==target and target:IsVisible() then H.dropOnBlizzardButton(button); return end
        end
    end)
end

function H.canArrangeBars()
    return H.arranging==true and H.db.arrangeMode=="both"
end

function H.arrangeHint()
    if H.db.arrangeMode=="abilities" then
        return L("Bar positions and sizes are locked. Use WoW Edit Mode to change them.")
    end
    return L("Drag empty space to move the group, an attached bar's title to separate it, or a gold corner to resize.")
end

function H.setArranging(enabled)
    if enabled and (InCombatLockdown() or not H.db.enabled or H.editMode.active) then
        H.feedback(L("Arrange abilities outside combat and Edit Mode."),false); return
    end
    local changed=(H.arranging==true)~=enabled
    H.arranging=enabled
    if enabled then H.closeFlyouts() end
    H.cancelAbilityDrag()
    H.resetArrangeTimeout()
    H.refreshDropTargets(true)
    H.updateArrangeButtons()
    if changed then
        H.refreshTitleBars()
        if InCombatLockdown() then
            H.editMode.refreshArrangeFrames()
            if H.live and H.live.headroom==0 then H.pending=true end
        else
            H.positionBars()
        end
    end
    if enabled then
        local move=H.arrangeHint()
        H.feedback(H.F("{1} Drag to move. Middle-click to copy.",move),true)
    end
end
