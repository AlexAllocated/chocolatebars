local _, H = ...
local L=H.L
local pickup

local function positive(n)
    return type(n) == "number" and n > 0 and n == math.floor(n)
end
function H.cursorPayload()
    local kind, id, book, extra = GetCursorInfo()
    if kind then return {kind=kind, id=id, book=book, extra=extra} end
end
function H.sameCursorPayload(a,b)
    return a and b and a.kind==b.kind and a.id==b.id and a.book==b.book and a.extra==b.extra
end
function H.watchPickups()
    if not hooksecurefunc or type(PickupAction) ~= "function" then return end
    H.watchJournalPickups(); H.watchPetPickups()
    -- Track only the current user-initiated pickup. No binding or bar enumeration.
    hooksecurefunc("PickupAction", function(slot, copy)
        pickup=nil
        if H.db.enabled and not H.managingSlots and not InCombatLockdown() and positive(slot) then
            local cursor=H.cursorPayload()
            if cursor then pickup={slot=slot, copy=copy, cursor=cursor} end
        end
    end)
end
function H.cursorChanged()
    local cursor=H.cursorPayload()
    H.petCursorChanged(cursor); H.journalCursorAction(cursor)
    H.abilityCursorChanged(cursor)
    if pickup and not H.sameCursorPayload(pickup.cursor,cursor) then pickup=nil end
    H.refreshDropTargets()
    if H.arranging then H.refreshKeyTooltip() end
end
local function macro(id)
    local m=positive(id) and H.macroAt(id) or type(id)=="string" and H.macro(id)
    if m then return {kind="macro",id=type(id)=="string" and id or m.name,scope=m.scope} end
    return nil,L("Give the macro a unique name before assigning it.")
end
function H.slotAssignment(slot)
    if not positive(slot) or not GetActionInfo then return end
    local ok,kind,id,subtype=pcall(GetActionInfo,slot)
    if not ok or not H.public(kind) or not H.public(id) then return end
    if kind=="macro" then
        local text=C_ActionBar and C_ActionBar.GetActionText and C_ActionBar.GetActionText(slot)
        -- A resolved macro can report its spell or item ID in place of the index.
        if not H.public(text) or not H.public(subtype) then return end
        local m=positive(id) and H.macroAt(id)
        if m and (not subtype or subtype=="macro") and (not text or text=="" or text==m.name) then return macro(id) end
        return macro(text)
    end
    if kind=="spell" and H.public(subtype) and subtype=="pet" then kind="petaction" end
    if kind=="spell" then id=H.nativeSpellID(slot) end
    local special=H.specialAssignment(kind,id)
    if special then return special end
    if kind=="summonpet" then kind="battlepet" end
    if kind=="summonmount" then kind="mount" end
    local collection=H.collectionAction(kind,id)
    if collection then return collection end
    if (kind=="spell" or kind=="item") and positive(id) then return {kind=kind,id=id} end
end
local function cursorAction(cursor)
    local known=H.journalCursorAction(cursor) or H.petCursorAction(cursor) or (cursor.kind~="spell" and H.specialAssignment(cursor.kind,cursor.id))
    if known then return known end
    if cursor.kind=="petaction" or (cursor.kind=="spell" and (cursor.book=="pet" or cursor.book==Enum.SpellBookSpellBank.Pet)) then return end
    local collection=H.collectionAction(cursor.kind,cursor.id)
    if collection then return collection end
    -- An action cursor identifies a slot, which may now hold a different
    -- action after a swap. Resolve only a pickup with a known source below.
    if cursor.kind=="macro" then return macro(cursor.id) end
    if cursor.kind=="item" and positive(cursor.id) then return {kind="item",id=cursor.id} end
    if cursor.kind=="spell" then
        local id=cursor.extra
        if not positive(id) and positive(cursor.id) and C_SpellBook then
            local banks=Enum.SpellBookSpellBank
            local bank=cursor.book=="pet" and banks.Pet or (type(cursor.book)=="number" and cursor.book or banks.Player)
            local ok,info=pcall(C_SpellBook.GetSpellBookItemInfo,cursor.id,bank)
            if ok and info and info.itemType==Enum.SpellBookItemType.Flyout then return H.collectionAction("flyout",info.actionID) end
            id=ok and info and info.spellID
        end
        if positive(id) then return H.specialAssignment("spell",id) or {kind="spell",id=id} end
    end
end

local function applyEdit()
    local ran,ok,why=pcall(H.apply)
    if not ran then return nil,ok end
    return ok,why
end

-- One transaction for both ends of a drag. WoW's binding sets are read-only.
function H.commitAssignments(ids,edit,devices)
    H.refreshNativeBindings()
    local backups={}
    for i,id in ipairs(ids) do
        local _,inputs,records=H.current(devices and devices[i])
        -- Control names can repeat across banks (e.g. M1 on two mice).
        backups[i]={records=records,inputs=inputs,record=records[id] and CopyTable(records[id]),input=inputs[id]}
    end
    local ok,why=edit()
    if not ok then return nil,why end
    if InCombatLockdown() then H.pending=true; return true,L("Saved. Applies when combat ends.") end
    ok,why=applyEdit()
    if not ok then
        H.debug:Append(why or L("Assignment failed"),"BINDINGS")
        for i,backup in ipairs(backups) do
            local id=ids[i]
            backup.records[id],backup.inputs[id]=backup.record,backup.input
        end
        H.refreshNativeBindings(); H.apply()
        return nil,why
    end
    H.resetArrangeTimeout()
    return true,L("Saved.")
end

function H.assignAbility(id,layer,action,stance,deviceID)
    layer,stance=H.mappingPage(id,layer,stance,deviceID)
    return H.commitAssignments({id},function() return H.put(id,layer,action,stance,deviceID) end,{deviceID})
end

local lastDrop
local function carryReplacement(control,layer,stance,previous,deviceID)
    H.carryDisplacedAbility(previous)
    -- A receive-drag and click for the same release must not swap it back.
    local notice=H.F("Place {1} on another key, or press Escape.",H.actionLabel(previous))
    local drop={deviceID=deviceID or H.db.layout,control=control,layer=layer,stance=stance,action=previous,notice=notice}
    lastDrop=drop
    H.defer("Assignments","drop",0,function() if lastDrop==drop then lastDrop=nil end end)
    return true,notice
end

-- Resolve the source again at drop time. A page, binding or macro may have
-- changed since pickup. Never put the transient slot number in saved mappings.
function H.linkedCell(id,layer,stance,deviceID)
    layer,stance=H.mappingPage(id,layer,stance,deviceID)
    local layout,inputs,saved=H.current(deviceID)
    inputs=H.effectiveInputs(layout,inputs,saved)
    local record=H.resolveRecords(layout,inputs,saved,deviceID)[id]
    local action=H.displayCellAction(record,layer,stance)
    if not action or action.kind~="native" then return end
    local command=H.cellBinding(record,layer,stance)
    if command then return action,command end
end

-- Drag only the visible route, never a saved command hidden underneath it.
function H.shortcutAt(id,layer,expected,stance,deviceID)
    local layout,inputs,records=H.current(deviceID)
    if not layout.byID[id] or not H.layers[layer] then return end
    layer,stance=H.mappingPage(id,layer,stance,deviceID)
    inputs=H.effectiveInputs(layout,inputs,records)
    local token=inputs[id]
    if not token or H.modKeys[token] then return end
    local r=H.resolveRecords(layout,inputs,records,deviceID)[id]
    local move=H.cellMovement(r,layer,stance)
    if move and not r.canReplaceMove and stance and stance~=0 then return end
    local command=H.cellBinding(r,layer,stance) or (move and (r.canReplaceMove or H.keyboardMovement(id,move)) and move)
    if not command or (expected and command~=expected) then return end
    local context=H.shortcutContext(command)
    return {kind="binding",id=command,stance=stance or 0,key=H.layers[layer].prefix:upper()..token,
        keys=H.commandKeys(command,context),context=context,set=GetCurrentBindingSet(),
        deviceID=deviceID or H.db.layout,layout=layout,records=records}
end

-- Picking up movement is independent of accepting an ability drop.
-- Thumb directions remain reserved.
function H.draggableShortcut(tile)
    if tile.displayAction or tile.displayModifier or tile.key.pair then return end
    local move=tile.displayMove and tile.displayMove[1]
    if move and not tile.canReplaceMove and tile.displayStance and tile.displayStance~=0 then return end
    local command=tile.displayBinding or (move and (tile.canReplaceMove or H.keyboardMovement(tile.key.id,move)) and move)
    if command and not H.isActionBarSlotOrPage(command) then return command end
end

function H.shortcutUnchanged(action,id,layer)
    -- A displaced shortcut can be carried on to a third device. Its
    -- covered cell still belongs to the device where it was picked up.
    if id and action.deviceID~=H.db.layout then return false end
    local layout,inputs,records=H.current(action.deviceID)
    if action.layout~=layout or action.records~=records or GetCurrentBindingSet()~=action.set
        or H.shortcutContext(action.id)~=action.context then return false end
    if action.context and not (C_KeyBindings.IsBindingContextActive and C_KeyBindings.IsBindingContextActive(action.context)) then return false end
    local keys=H.commandKeys(action.id,action.context)
    if #keys~=#action.keys then return false end
    for i,key in ipairs(keys) do if key~=action.keys[i] then return false end end
    if action.covered then
        local cover=action.covered
        local source=records[cover.id]
        if not source or not H.sameMapping(source[cover.layer],cover.ability) then return false end
        local token=H.effectiveInputs(layout,inputs,records)[cover.id]
        if not token or H.layers[cover.layer].prefix:upper()..token~=action.key then return false end
        local routes=action.context and source.contextShortcuts and source.contextShortcuts[action.context]
        if not action.context then routes=source.shortcuts end
        local fallback=routes and routes[cover.layer]
        if fallback==nil then fallback=H.nativeBindings[token] and H.nativeBindings[token][cover.layer] end
        if fallback~=action.id then return false end
    end
    if not id then return true end
    if action.stance and action.stance~=0 and not H.stanceNames[action.stance] then return false end
    local current=H.shortcutAt(id,layer,action.id,action.stance)
    return current and current.key==action.key and H.nativeMappingInput(id,layer,action.id)
end

local function setShortcut(id,layer,command,context,visibleShortcut,deviceID)
    local record=H.record(id,deviceID)
    -- WoW may have acquired a protected movement key after a spell was
    -- saved here. Move only the visible arrow and retain the dormant spell
    -- for Restore inherited binding, even across a reload.
    if layer==1 and record[1] and (command==false or visibleShortcut) then
        record.underMovement=record[1]
    end
    H.writeShortcut(record,layer,command,context)
    record[layer]=nil
    if layer==1 then record.move,record.replacedMovementInput=nil,nil end
    return true
end

-- A form shortcut uses the same sparse cell as an ability. Only the command
-- and optional binding context belong in saved data, never the drag payload.
local function vacateShortcut(id,layer,stance,context,deviceID)
    if stance and stance~=0 then
        local record=H.record(id,deviceID)
        local replacement
        if H.savedCellValue(record,layer,stance)==nil then replacement=false end
        H.writeStance(record,layer,stance,replacement)
        return true
    end
    return setShortcut(id,layer,false,context,nil,deviceID)
end

function H.clearShortcut(id,layer,shortcut)
    if InCombatLockdown() then return nil,L("Change the WoW shortcut after combat.") end
    layer=H.mappingPage(id,layer)
    H.refreshNativeBindings()
    if not shortcut or not H.shortcutUnchanged(shortcut,id,layer) then
        return nil,L("The WoW shortcut changed. Try the assignment again.")
    end
    return H.commitAssignments({id},function() return vacateShortcut(id,layer,shortcut.stance,shortcut.context) end)
end

function H.restoreInherited(id,layer)
    layer=H.mappingPage(id,layer)
    return H.commitAssignments({id},function()
        local record=H.record(id)
        local hidden=record.underMovement
        H.resetLayer(record,layer)
        if layer==1 then record[1]=hidden end
        return true
    end)
end

function H.unbindLinkedCell(id,layer,stance)
    layer,stance=H.mappingPage(id,layer,stance)
    local _,command=H.linkedCell(id,layer,stance)
    if not command then return nil,L("This key no longer links to a WoW action slot.") end
    return H.clearShortcut(id,layer,H.shortcutAt(id,layer,command,stance))
end

local function displacedShortcut(id,layer,stance,deviceID)
    local shortcut=H.shortcutAt(id,layer,nil,stance,deviceID)
    if not shortcut then return end
    -- An empty slot or a page switch has no visible icon to pick up.
    if H.isActionBarSlotOrPage(shortcut.id) and not H.linkedCell(id,layer,stance,deviceID) then return end
    return shortcut
end

local function coveredShortcut(id,layer,stance,action,deviceID)
    if stance and stance~=0 then
        -- Inherited shortcuts are still on the default layer. Only hand
        -- back a command that would otherwise be lost from this form.
        local saved=H.savedCellValue(H.record(id,deviceID),layer,stance)
        if saved and saved.kind=="binding" then return displacedShortcut(id,layer,stance,deviceID) end
        return
    end
    local shortcut=displacedShortcut(id,layer,stance,deviceID)
    if shortcut then
        -- Escape leaves the original fallback intact. Suppress it only
        -- once the shortcut has actually been relocated to a second key.
        shortcut.covered={id=id,layer=layer,ability=action}
        return shortcut
    end
end

function H.transferAbility(from,fromLayer,to,toLayer,kind,fromStance,toStance,fromDevice,toDevice)
    fromLayer,fromStance=H.mappingPage(from,fromLayer,fromStance,fromDevice)
    toLayer,toStance=H.mappingPage(to,toLayer,toStance,toDevice)
    fromStance,toStance=fromStance or 0,toStance or 0
    local _,_,records=H.current(fromDevice)
    local _,_,dest=H.current(toDevice)
    if records==dest and from==to and fromLayer==toLayer and fromStance==toStance then return true,L("Saved.") end
    local linked
    if not H.cellAction(records[from],fromLayer,fromStance) then
        local slot=H.linkedCell(from,fromLayer,fromStance,fromDevice)
        if slot then
            linked=H.slotAssignment(slot.id)
            if not linked then return nil,L("This WoW action can be used from its slot but cannot be saved as a ChocolateBars mapping.") end
        end
    end
    local previous=H.cellAction(dest[to],toLayer,toStance)
    if not previous and kind=="swap" then
        previous=coveredShortcut(to,toLayer,toStance,linked or H.cellAction(records[from],fromLayer,fromStance),toDevice)
    end
    if previous then
        if InCombatLockdown() then return nil,L("Swap abilities after combat.") end
        if GetCursorInfo() or H.isDraggingAbility() then return nil,L("Place or cancel the ability on your cursor first.") end
    end
    local remove=linked and kind~="copy" and H.shortcutAt(from,fromLayer,nil,fromStance,fromDevice)
    if remove and InCombatLockdown() then return nil,L("Change the WoW shortcut after combat.") end
    local ok,why=H.commitAssignments({from,to},function()
        local moved,reason=H.transfer(from,fromLayer,to,toLayer,kind,fromStance,toStance,linked,fromDevice,toDevice)
        if moved and remove then
            return vacateShortcut(from,fromLayer,fromStance,remove.context,fromDevice)
        end
        return moved,reason
    end,{fromDevice,toDevice})
    if ok then H.markPlacement(to,toLayer,toStance,toDevice) end
    if ok and previous then return carryReplacement(to,toLayer,toStance,previous,toDevice) end
    return ok,why
end

function H.nativeMappingInput(id,layer,command,deviceID)
    local layout,inputs,records=H.current(deviceID)
    if not layout.byID[id] or not H.layers[layer] then return nil,L("Unknown control or layer.") end
    local ok,why=H.canAssign(layout,inputs,records,id,layer,deviceID,command)
    if not ok then return nil,why end
    local token=H.controlInput(layout,inputs,id)
    if token==nil and layout.family=="keyboard" then token=id end
    if not token then return nil,L("Use Bind input on this control to choose a WoW shortcut.") end
    return token
end

local function checkCommand(id,layer,command,deviceID)
    local token,why=H.nativeMappingInput(id,layer,command,deviceID)
    if not token then return nil,why end
    if H.continuousWheel(token,H.moves[command] and command,id) then return nil,L("Held movement needs a key or button with a release event.") end
    return token
end

-- Only the mapping picker can explicitly replace a protected keyboard
-- command. Drops, transfers and ordinary writes still go through canAssign.
function H.replaceKeyboardMovement(id,shortcut,action)
    if InCombatLockdown() then return nil,L("Choose a mapping after combat.") end
    if GetCursorInfo() or H.isDraggingAbility() then return nil,L("Place or cancel the ability on your cursor first.") end
    H.refreshNativeBindings()
    local layout,inputs,records=H.current()
    local _,_,protected=H.canAssign(layout,inputs,records,id,1)
    if not shortcut or shortcut.stance~=0 or not H.keyboardMovement(id,protected)
        or protected~=shortcut.id or not H.shortcutUnchanged(shortcut,id,1) then
        return nil,L("The WoW shortcut changed. Try the assignment again.")
    end
    local command=action.kind=="binding" and action.id
    if command and H.continuousWheel(shortcut.key,H.moves[command] and command,id) then
        return nil,L("Held movement needs a key or button with a release event.")
    end
    -- Do the equivalent of Leave empty + assign in one commit. Keep any
    -- dormant Base ability for Restore inherited binding.
    local ok,why=H.commitAssignments({id},function()
        local context=command and H.shortcutContext(command)
        setShortcut(id,1,command or false,context,true)
        if not command then H.record(id)[1]=action end
        return true
    end)
    if ok then H.markPlacement(id,1,0) end
    return ok,why
end

function H.assignNative(id,layer,command,stance)
    if InCombatLockdown() then return nil,L("Choose a mapping after combat.") end
    layer,stance=H.mappingPage(id,layer,stance)
    H.refreshNativeBindings()
    local token,why=checkCommand(id,layer,command)
    if not token then return nil,why end
    local context=H.shortcutContext(command)
    if stance and stance~=0 then
        return H.assignAbility(id,layer,{kind="binding",id=command,context=context},stance)
    end
    local visible=layer==1 and H.record(id)[1] and H.shortcutAt(id,layer)
    return H.commitAssignments({id},function()
        return setShortcut(id,layer,command,context,visible)
    end)
end

function H.moveShortcut(shortcut,id,layer,stance,from,fromLayer,toDevice)
    if InCombatLockdown() then return nil,L("Change the WoW shortcut after combat.") end
    H.refreshNativeBindings()
    if not H.shortcutUnchanged(shortcut,from,fromLayer) then
        return nil,L("The WoW shortcut changed. Try the assignment again.")
    end
    local layout,_,records=H.current(toDevice)
    if not layout.byID[id] or not H.layers[layer] then return nil,L("Unknown control or layer.") end
    layer,stance=H.mappingPage(id,layer,stance,toDevice)
    local record=records[id]
    stance=stance or 0
    local token,why=checkCommand(id,layer,shortcut.id,toDevice)
    if not token then return nil,why end
    -- When moving a local shortcut to the same input on another device,
    -- remove the original without leaving a blank override on that input.
    local original=from and shortcut.records[from]
    local release=original and shortcut.records~=records and shortcut.stance==0 and stance==0 and not shortcut.context
        and H.layers[layer].prefix:upper()..token==shortcut.key
        and original.shortcuts and original.shortcuts[fromLayer]==shortcut.id
        and not original[fromLayer] and not (H.nativeBindings[token] and H.nativeBindings[token][fromLayer])
    local previous=H.cellAction(record,layer,stance)
    local displaced=displacedShortcut(id,layer,stance,toDevice)
    local same=displaced and displaced.id==shortcut.id
    if same and (not from and not shortcut.covered or displaced.key==shortcut.key) then
        if not from then H.cancelAbilityDrag() end
        return true,L("Saved.")
    end
    if displaced then previous=nil end
    if displaced and displaced.context~=shortcut.context then
        if not shortcut.context then return nil,L("The WoW shortcut changed. Try the assignment again.") end
        displaced=nil
    end
    local covered=shortcut.covered
    local source=from or (covered and covered.id)
    local ok,msg=H.commitAssignments({id,source},function()
        if not same and stance~=0 then
            local placed,why=H.put(id,layer,{kind="binding",id=shortcut.id,context=shortcut.context},stance,toDevice)
            if not placed then return nil,why end
        end
        if release then
            H.writeShortcut(original,fromLayer,nil)
        elseif from then
            vacateShortcut(from,H.mappingPage(from,fromLayer),shortcut.stance,shortcut.context)
        elseif covered then
            H.writeShortcut(shortcut.records[source],covered.layer,false,shortcut.context)
        end
        if same or stance~=0 then return true end
        return setShortcut(id,layer,shortcut.id,shortcut.context,displaced,toDevice)
    end,{toDevice,shortcut.deviceID})
    if not ok then return nil,msg end
    if not from then H.cancelAbilityDrag() end
    if not same and (previous or displaced) then return carryReplacement(id,layer,stance,previous or displaced,toDevice) end
    return ok,msg
end

function H.placeAbility(control,layer,action,stance,fromCursor,deviceID)
    deviceID=deviceID or H.db.layout
    layer,stance=H.mappingPage(control,layer,stance,deviceID)
    if InCombatLockdown() then return nil,L("Place abilities after combat.") end
    if not fromCursor and (GetCursorInfo() or H.isDraggingAbility()) then
        return nil,L("Place or cancel the ability on your cursor first.")
    end
    local layout,_,records=H.current(deviceID)
    local previous=H.cellAction(records[control],layer,stance)
    local shortcut=not previous and coveredShortcut(control,layer,stance,action,deviceID)
    local carryingReplacement,copyOf
    if fromCursor then carryingReplacement,copyOf=H.displacedAbility(H.cursorPayload()) end
    local ok,why=H.assignAbility(control,layer,action,stance,deviceID)
    if not ok then return nil,why end

    if fromCursor then
        H.cancelAbilityDrag()
        if GetCursorInfo() then
            ClearCursor()
            H.resetArrangeTimeout()
        end
        pickup=nil
    end
    H.markPlacement(control,layer,stance,deviceID)
    if shortcut then return carryReplacement(control,layer,stance,shortcut,deviceID) end
    local oldAction,newAction=H.effectiveSpellAction(previous),H.effectiveSpellAction(action)
    if oldAction and ((carryingReplacement and not copyOf) or not H.sameMapping(oldAction,newAction)) then
        return carryReplacement(control,layer,stance,previous,deviceID)
    end
    local view=H.live and H.live.devices[deviceID]
    local input=view and view.inputs[control]
    if input then
        return true,H.F("{1} assigned to {2}{3}{4}.",H.actionLabel(action), H.layers[layer].prefix:upper(), input, (stance~=0 and (H.F(" in {1}",H.stanceNames[stance])) or ""))
    end
    return true,H.actionLabel(action).." / "..layout.byID[control].label.." / "..H.layerName(layer,stance)
end

-- A copy belongs to the receiving device, even if the source is still
-- selected. Clicking the same cell in either keyboard view cancels it.
function H.placeCopy(control,layer,stance,action,source,deviceID)
    local _,_,records=H.current(deviceID)
    if source.records==records and source.id==control and source.layer==layer and source.stance==stance then
        H.cancelAbilityDrag()
        return true,H.actionLabel(action)
    end
    if action.kind=="binding" then return H.moveShortcut(action,control,layer,stance,nil,nil,deviceID) end
    return H.placeAbility(control,layer,action,stance,true,deviceID)
end

-- Unknown actions stay on the user's original Blizzard button. A fixed
-- slot link is only created after confirmation, never by probing the cursor.
local function offerLink(slot,control,layer,stance)
    local reason=L("This action cannot be mapped. It is back on the Blizzard bar.")
    if not StaticPopupDialogs or not StaticPopup_Show or not C_ActionBar.HasAction(slot) then return nil,reason end
    local kind,id=GetActionInfo(slot)
    if not H.public(kind) or not H.public(id) or not kind then return nil,reason end
    local layout,_,records=H.current()
    local previous=H.cellAction(records[control],layer,stance)
    local key=H.nativeMappingInput(control,layer)
    local chord=H.layers[layer].prefix:upper()..(key or layout.byID[control].label)
    local set=GetCurrentBindingSet()
    local _,binding,context=H.nativeShortcut(key,layer)
    local dialog="CHOCOLATEBARS_LINK_SLOT"
    if not StaticPopupDialogs[dialog] then
        StaticPopupDialogs[dialog]={
            text="%s",button1=ACCEPT,button2=CANCEL,timeout=0,whileDead=true,hideOnEscape=true,
            OnAccept=function(_,accept) accept() end,
        }
    end
    local function accept()
        local current,_,saved=H.current()
        local newKind,newID=GetActionInfo(slot)
        local _,newBinding,newContext=H.nativeShortcut(key,layer)
        if InCombatLockdown() or current~=layout or saved~=records or not H.db.enabled
            or not H.public(newKind) or not H.public(newID) or newKind~=kind or newID~=id
            or H.cellAction(saved[control],layer,stance)~=previous
            or H.nativeMappingInput(control,layer)~=key or GetCurrentBindingSet()~=set
            or newBinding~=binding or newContext~=context then
            H.feedback(L("The Blizzard source slot changed. Choose another destination."),false)
            return
        end
        local ok,why=H.placeAbility(control,layer,{kind="slot",id=slot},stance)
        H.feedback(why,ok)
    end
    local prompt=H.F("Link {1} to WoW slot {2}? This replaces the key mapping. The action stays on the Blizzard bar and the key follows that slot.",chord,slot)
    if StaticPopup_Show(dialog,prompt,nil,accept) then return true,H.F("WoW action slot {1}",slot) end
    return nil,reason
end

-- The secure cast button is never used as a click-to-place target while carrying an action.
function H.receiveCursor(control,layer,stance)
    layer,stance=H.mappingPage(control,layer,stance)
    if InCombatLockdown() then return nil,L("Drop actions after combat.") end
    local cursor=H.cursorPayload()
    local source=pickup and H.sameCursorPayload(pickup.cursor,cursor) and pickup
    local carried,copyOf
    if not source then carried,copyOf=H.displacedAbility(cursor) end
    if not carried and not cursor then return nil,L("Pick up a spell, item, or macro first.") end
    local layout,inputs,records=H.current()
    if not layout.byID[control] or not H.layers[layer] then return nil,L("Select a visible control first.") end
    stance=stance or H.currentStance()
    if stance~=0 and not H.stanceNames[stance] then return nil,L("This stance is no longer available.") end
    if carried then
        if copyOf then return H.placeCopy(control,layer,stance,carried,copyOf,H.db.layout) end
        if lastDrop and lastDrop.action==carried and lastDrop.deviceID==H.db.layout
            and lastDrop.control==control and lastDrop.layer==layer and lastDrop.stance==stance then
            return true,lastDrop.notice
        end
        if carried.kind=="binding" then return H.moveShortcut(carried,control,layer,stance) end
    end
    local allowed,why=H.canAssign(layout,inputs,records,control,layer)
    if not allowed then return nil,why end
    if carried then return H.placeAbility(control,layer,carried,stance,true) end
    local action,reason=cursorAction(cursor)
    if source and not source.copy then
        if C_ActionBar.HasAction(source.slot) then
            return nil,L("The Blizzard source slot changed. Choose another destination.")
        end
        if not action then
            -- Some clients report just the emptied slot number. Temporarily
            -- return its payload to that exact slot to read its real identity.
            PlaceAction(source.slot)
            if GetCursorInfo() then return nil,L("Could not confirm the Blizzard source slot.") end
            action=H.slotAssignment(source.slot)
            if not action then
                pickup=nil
                return offerLink(source.slot,control,layer,stance)
            end
            PickupAction(source.slot)
            if C_ActionBar.HasAction(source.slot) or not GetCursorInfo() then
                return nil,L("WoW could not pick the action back up.")
            end
        end
    elseif not action and source then
        action=H.slotAssignment(source.slot)
        if not action and StaticPopup_Show and C_ActionBar.HasAction(source.slot) then
            ClearCursor(); pickup=nil
            return offerLink(source.slot,control,layer,stance)
        end
    end
    if not action then return nil,reason or L("This action cannot be mapped to a ChocolateBars key.") end
    local held=H.cursorPayload()
    local owned,prior
    if source and not source.copy then
        owned=H.heldSlotOwnership()
        prior=owned[source.slot]
        owned[source.slot]=false
    end
    local ok,notice=H.placeAbility(control,layer,action,stance,true)
    if not ok and owned then
        owned[source.slot]=prior
        if not C_ActionBar.HasAction(source.slot) and H.sameCursorPayload(held,H.cursorPayload()) then
            PlaceAction(source.slot)
        end
    end
    return ok,notice
end

function H.forEachLearnedSpell(visit)
    local seen={}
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
                        seen[info.spellID]=true
                        visit(info,name,tab)
                    end
                end
            end
        end
    end
end

function H.learnedSpells()
    local spells,seen={},{}
    H.forEachLearnedSpell(function(info,name,tab)
        spells[#spells+1]={id=info.spellID,name=name,detail=info.subName~="" and info.subName or tab.name,
            icon=info.iconID,group=tab.name}
        seen[info.spellID]=true
    end)
    local assistant=C_AssistedCombat and C_AssistedCombat.GetActionSpell and C_AssistedCombat.GetActionSpell()
    if assistant and not seen[assistant] then
        local name=C_Spell.GetSpellName(assistant)
        if name then spells[#spells+1]={id=assistant,name=name,icon=C_Spell.GetSpellTexture(assistant),detail=L("Single-button assistant")} end
    end
    table.sort(spells,function(a,b)
        if a.name==b.name then return a.id>b.id end
        return a.name<b.name
    end)
    return spells
end
