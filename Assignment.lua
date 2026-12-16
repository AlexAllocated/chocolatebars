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

local function saveSet(set)
    local ok,result=pcall(SaveBindings,set)
    return ok and result~=false -- Some clients return nothing on success.
end

local function writeCommandKeys(command,context,keys)
    local current=H.commandKeys(command,context)
    -- A failed drop may have left the destination untouched. Rewriting it
    -- during rollback risks losing an alternate if that key is unavailable.
    local same=#current==#keys
    for i,key in ipairs(current) do if key~=keys[i] then same=false; break end end
    if same then return true end
    for _,key in ipairs(current) do SetBinding(key,nil,context) end
    for _,key in ipairs(keys) do
        if not SetBinding(key,command,context) then return false end
    end
    local actual=H.commandKeys(command,context)
    if #actual~=#keys then return false end
    for i,key in ipairs(keys) do
        local physical,layer=H.splitChord(actual[i])
        local expected,n=H.splitChord(key)
        if physical~=expected or layer~=n then return false end
    end
    return true
end

local function restoreShortcuts(shortcuts,removed,set)
    local restored,done=true,{}
    for i=1,removed do
        local s=shortcuts[i]
        if not done[s.command] then
            local ok,result=pcall(writeCommandKeys,s.command,s.context,s.original)
            if not ok or not result then restored=false end
            done[s.command]=true
        end
    end
    return removed==0 or (saveSet(set) and restored)
end

local function releaseShortcuts(shortcuts,set)
    if #shortcuts==0 then return true,0 end
    if GetCurrentBindingSet()~=set then return nil,0,L("The active WoW binding set changed.") end
    for i,s in ipairs(shortcuts) do
        local key,command=H.nativeShortcut(s.token,s.layer)
        if key~=s.key or command~=s.command then return nil,i-1,L("The WoW shortcut changed. Try the assignment again.") end
        local ok=pcall(SetBinding,s.key,nil,s.context)
        local stillBound=false
        for _,saved in ipairs(H.commandKeys(s.command,s.context)) do
            if saved==s.key then stillBound=true; break end
        end
        if not ok or stillBound then return nil,i-1,L("WoW could not clear the shortcut.") end
    end
    return true,#shortcuts
end

-- Only explicit player edits can change saved WoW bindings. Snapshot touched
-- controls so a failed transfer, secure rebuild or binding save can be undone.
function H.commitAssignments(cells,edit)
    local layout,inputs,records=H.current()
    H.refreshNativeBindings()
    local effective=H.effectiveInputs(layout,inputs,records)
    local backups,shortcuts,seen={},{},{}
    for _,cell in ipairs(cells) do
        local id,layer=cell[1],cell[2]
        if not backups[id] then backups[id]={record=records[id] and CopyTable(records[id]),input=inputs[id]} end
        local token=effective[id]
        if cell.new and token==nil and layout.family=="keyboard" then token=id end
        if layer and token and not H.modKeys[token] then
            local key,command,context=H.nativeShortcut(token,layer)
            local movement=H.moves[command]
            local protectedMove=layer==1 and movement and not movement.utility
                and not H.canReplaceMovement(layout.byID[id],records[id])
            if key and not seen[key] and not protectedMove then
                seen[key]=true
                shortcuts[#shortcuts+1]={key=key,command=command,context=context,token=token,layer=layer,original=H.commandKeys(command,context)}
            end
        end
    end
    if #shortcuts>0 and InCombatLockdown() then return nil,L("Change the WoW shortcut after combat.") end
    local set=#shortcuts>0 and GetCurrentBindingSet()
    local ok,why=edit()
    if not ok then return nil,why end
    if InCombatLockdown() then H.pending=true; return true,L("Saved. Applies when combat ends.") end
    local oldTemporary=H.char.temporaryKeys
    local temporary=CopyTable(oldTemporary or {})
    if set then temporary[set]=temporary[set] or {} end
    for _,s in ipairs(shortcuts) do
        local index=tonumber(s.command:match("^ACTIONBUTTON(%d+)$"))
        if index and index>=1 and index<=12 then temporary[set][s.key]=index else temporary[set][s.key]=nil end
    end
    H.char.temporaryKeys=temporary
    local removed
    ok,removed,why=releaseShortcuts(shortcuts,set)
    if ok then
        if removed>0 then H.refreshNativeBindings() end
        ok,why=applyEdit()
        if ok and removed>0 and not saveSet(set) then
            ok,why=nil,L("WoW could not save the keybinding change.")
        end
    end
    if not ok then
        H.debug:Append(why or L("Assignment failed"),"BINDINGS")
        H.char.temporaryKeys=oldTemporary
        for id,backup in pairs(backups) do records[id]=backup.record; inputs[id]=backup.input end
        if not restoreShortcuts(shortcuts,removed,set) then why=L("Check Blizzard Keybindings. WoW could not restore the previous shortcuts.") end
        H.refreshNativeBindings(); H.apply()
        return nil,why
    end
    H.resetArrangeTimeout()
    return true,L("Saved.")
end

function H.assignAbility(id,layer,action,stance)
    layer,stance=H.mappingPage(id,layer,stance)
    local _,_,records=H.current()
    local ownsChord=action or H.cellAction(records[id],layer,stance)
    return H.commitAssignments({{id,ownsChord and layer,new=not not action}},function() return H.put(id,layer,action,stance) end)
end

local lastDrop
local function carryReplacement(control,layer,stance,previous)
    H.carryDisplacedAbility(previous)
    -- A receive-drag and click for the same release must not swap it back.
    local notice=H.F("Place {1} on another key, or press Escape.",H.actionLabel(previous))
    local drop={control=control,layer=layer,stance=stance,action=previous,notice=notice}
    lastDrop=drop
    C_Timer.After(0,function() if lastDrop==drop then lastDrop=nil end end)
    return true,notice
end

-- Resolve the source again at drop time. A page, binding or macro may have
-- changed since pickup. Never put the transient slot number in saved mappings.
function H.linkedCell(id,layer,stance)
    layer,stance=H.mappingPage(id,layer,stance)
    local layout,inputs,saved=H.current()
    inputs=H.effectiveInputs(layout,inputs,saved)
    local record=H.resolveRecords(layout,inputs,saved)[id]
    local action=H.displayCellAction(record,layer,stance)
    if not action or action.kind~="native" then return end
    local command=H.cellBinding(record,layer)
    if select(2,H.nativeShortcut(inputs[id],layer))==command then return action,command end
end
function H.unbindLinkedCell(id,layer,stance)
    layer,stance=H.mappingPage(id,layer,stance)
    if not H.linkedCell(id,layer,stance) then return nil,L("This key no longer links to a WoW action slot.") end
    return H.commitAssignments({{id,layer}},function() return true end)
end

-- A WoW shortcut has no native cursor payload. Remember the exact slot in
-- the active binding set, including its alternate, until the drop succeeds.
function H.shortcutAt(id,layer,expected)
    local layout,inputs,records=H.current()
    if not layout.byID[id] or not H.layers[layer] then return end
    layer=H.mappingPage(id,layer)
    local token=H.controlInput(layout,inputs,id)
    if token==nil and layout.family=="keyboard" then token=id end
    if not token or H.modKeys[token] then return end
    local key,command,context=H.nativeShortcut(token,layer)
    if not key or (expected and command~=expected) then return end
    local keys=H.commandKeys(command,context)
    for i,chord in ipairs(keys) do
        if chord==key then
            return {kind="binding",id=command,key=key,index=i,keys=keys,context=context,
                set=GetCurrentBindingSet(),layout=layout,records=records}
        end
    end
end

-- Ordinary keyboard movement is reserved. A Tartarus finger can move a
-- native movement shortcut just like it can replace one with an ability.
function H.draggableShortcut(tile)
    if tile.displayAction or tile.displayModifier or tile.key.pair then return end
    local command=tile.displayBinding or (tile.canReplaceMove and tile.displayMove and tile.displayMove[1])
    if command and not H.isActionBarSlotOrPage(command) then return command end
end

local function visibleShortcut(id,layer)
    local r=H.live and H.live.records[id]
    if not r then return end
    return H.cellBinding(r,layer) or (layer==1 and r.canReplaceMove and r.move)
end

function H.shortcutUnchanged(action,id,layer)
    local layout,_,records=H.current()
    if action.layout~=layout or action.records~=records or GetCurrentBindingSet()~=action.set
        or C_KeyBindings.GetBindingContextForAction(action.id)~=action.context then return false end
    local keys=H.commandKeys(action.id,action.context)
    if #keys~=#action.keys then return false end
    for i,key in ipairs(keys) do if key~=action.keys[i] then return false end end
    if not id then return true end
    local current=H.shortcutAt(id,layer,action.id)
    return current and current.key==action.key and H.nativeMappingInput(id,layer)
        and visibleShortcut(id,layer)==action.id
end

local function replacedShortcut(id,layer)
    local command=visibleShortcut(id,layer)
    if command and not H.isActionBarSlotOrPage(command) then return H.shortcutAt(id,layer,command) end
end

local function carryShortcut(id,layer,stance,shortcut)
    -- Reinsert at the old primary/alternate position on the next drop.
    table.remove(shortcut.keys,shortcut.index)
    shortcut.key=nil
    return carryReplacement(id,layer,stance,shortcut)
end

function H.transferAbility(from,fromLayer,to,toLayer,kind,fromStance,toStance)
    fromLayer,fromStance=H.mappingPage(from,fromLayer,fromStance)
    toLayer,toStance=H.mappingPage(to,toLayer,toStance)
    fromStance=fromLayer==1 and fromStance or 0
    toStance=toLayer==1 and toStance or 0
    if from==to and fromLayer==toLayer and fromStance==toStance then return true,L("Saved.") end
    local _,_,records=H.current()
    local linked
    if not H.cellAction(records[from],fromLayer,fromStance) then
        local slot=H.linkedCell(from,fromLayer,fromStance)
        if slot then
            linked=H.slotAssignment(slot.id)
            if not linked then return nil,L("This WoW action can be used from its slot but cannot be saved as a ChocolateBars mapping.") end
        end
    end
    local sameCell=from==to and fromLayer==toLayer and fromStance==toStance
    local previous=not sameCell and H.cellAction(records[to],toLayer,toStance)
    if previous then
        if InCombatLockdown() then return nil,L("Swap abilities after combat.") end
        if GetCursorInfo() or H.isDraggingAbility() then return nil,L("Place or cancel the ability on your cursor first.") end
    end
    local shortcut=not previous and kind=="swap" and replacedShortcut(to,toLayer)
    local cells={{to,toLayer,new=true}}
    if kind~="copy" then cells[#cells+1]={from,fromLayer} end
    local ok,why=H.commitAssignments(cells,function() return H.transfer(from,fromLayer,to,toLayer,kind,fromStance,toStance,linked) end)
    if ok then H.markPlacement(to,toLayer,toStance) end
    if ok and previous then return carryReplacement(to,toLayer,toStance,previous) end
    if ok and shortcut then return carryShortcut(to,toLayer,toStance,shortcut) end
    return ok,why
end

-- A picker command is saved in the same binding set and context as Blizzard's
-- Keybindings panel. Keep the selected primary/alternate slot in order.
function H.nativeMappingInput(id,layer)
    local layout,inputs,records=H.current()
    local ok,why=H.canAssign(layout,inputs,records,id,layer)
    if not ok then return nil,why end
    local token=H.controlInput(layout,inputs,id)
    if token==nil and layout.family=="keyboard" then token=id end
    if not token then return nil,L("Use Bind input on this control to choose a WoW shortcut.") end
    return token
end

function H.assignNative(id,layer,command,replace,moving)
    layer=H.mappingPage(id,layer)
    if InCombatLockdown() then return nil,L("Choose a mapping after combat.") end
    H.refreshNativeBindings()
    local token,why=H.nativeMappingInput(id,layer)
    if not token then return nil,why end
    if H.continuousWheel(token,H.moves[command] and command,id) then return nil,L("Held movement needs a key or button with a release event.") end
    local chord=H.layers[layer].prefix:upper()..token
    local context=C_KeyBindings.GetBindingContextForAction(command)
    local before=H.commandKeys(command,context)
    local wanted=CopyTable(before)
    local already=false
    for _,key in ipairs(before) do
        local physical,n=H.splitChord(key)
        if physical==token and n==layer then already=true end
    end
    if not already then
        if moving then
            if moving.key then wanted[moving.index]=chord
            else table.insert(wanted,moving.index,chord) end
        elseif #before<2 then wanted[#wanted+1]=chord
        elseif replace and (before[1]==replace or before[2]==replace) then
            wanted[before[1]==replace and 1 or 2]=chord
        else return nil,L("Choose the shortcut to replace."),before end
    end
    local old=GetBindingAction(chord,false,context)
    local previousKeys
    if old and old~="" and old~=command then
        local keys=H.commandKeys(old,context)
        for _,key in ipairs(keys) do
            local physical,n=H.splitChord(key)
            if physical==token and n==layer then previousKeys=keys; break end
        end
    end
    local set=GetCurrentBindingSet()
    local _,_,records=H.current()
    local record=records[id]
    local backup=record and CopyTable(record)
    local ok=true
    if not already then
        local called,result=pcall(writeCommandKeys,command,context,wanted)
        ok=called and result
    end
    if ok then
        if record then
            record[layer]=nil
            if layer==1 then
                if not H.layouts[H.db.layout].byID[id].fixedThumb then record.stances=nil end
                record.move,record.replacedMovementInput=nil,nil
            end
        end
        H.refreshNativeBindings()
        ok=applyEdit()
        if ok and not already then ok=saveSet(set) end
    end
    if not ok then
        records[id]=backup
        local restored=true
        if not already then
            local called,result=pcall(writeCommandKeys,command,context,before)
            restored=called and result
            if previousKeys then
                called,result=pcall(writeCommandKeys,old,context,previousKeys)
                restored=restored and called and result
            end
            restored=saveSet(set) and restored
        end
        H.refreshNativeBindings(); H.apply()
        return nil,restored and L("WoW could not save this shortcut.") or L("Check Blizzard Keybindings. WoW could not restore the previous shortcuts.")
    end
    H.resetArrangeTimeout()
    return true,H.F("{1} bound to {2} in WoW.",chord, GetBindingName(command))
end

function H.moveShortcut(shortcut,id,layer,stance,from,fromLayer)
    if InCombatLockdown() then return nil,L("Change the WoW shortcut after combat.") end
    H.refreshNativeBindings()
    if not H.shortcutUnchanged(shortcut,from,fromLayer) then
        return nil,L("The WoW shortcut changed. Try the assignment again.")
    end
    local layout,_,records=H.current()
    if not layout.byID[id] or not H.layers[layer] then return nil,L("Unknown control or layer.") end
    layer,stance=H.mappingPage(id,layer,stance)
    local record=records[id]
    -- The picker explicitly warns about replacing every stance. A drag
    -- must never discard several assignments to make room for one shortcut.
    if layer==1 and not layout.byID[id].fixedThumb and record and record.stances and next(record.stances) then
        return nil,L("Use Choose Mapping to replace stance overrides.")
    end
    local previous=H.cellAction(record,layer,stance)
    local displaced=H.shortcutAt(id,layer)
    if displaced and displaced.id==shortcut.id then return true,L("Saved.") end
    if displaced and displaced.context~=shortcut.context then
        -- A contextual command can shadow a global one while that context
        -- is active. Do not replace an invisible global underneath it.
        if not shortcut.context then return nil,L("The WoW shortcut changed. Try the assignment again.") end
        displaced=nil
    end
    if displaced and H.isActionBarSlotOrPage(displaced.id) and not H.linkedCell(id,layer,stance) then
        displaced=nil -- an empty slot or page switch looks like an empty key
    end
    local ok,why=H.assignNative(id,layer,shortcut.id,nil,shortcut)
    if not ok then return nil,why end
    if not from then H.cancelAbilityDrag() end
    if previous then return carryReplacement(id,layer,stance,previous) end
    if displaced then return carryShortcut(id,layer,stance,displaced) end
    return ok,why
end

function H.placeAbility(control,layer,action,stance,fromCursor)
    layer,stance=H.mappingPage(control,layer,stance)
    if InCombatLockdown() then return nil,L("Place abilities after combat.") end
    if not fromCursor and (GetCursorInfo() or H.isDraggingAbility()) then
        return nil,L("Place or cancel the ability on your cursor first.")
    end
    local layout,_,records=H.current()
    local previous=H.cellAction(records[control],layer,stance)
    local carryingReplacement=fromCursor and H.displacedAbility(H.cursorPayload())
    local shortcut=carryingReplacement and not previous and replacedShortcut(control,layer)
    local ok,why=H.assignAbility(control,layer,action,stance)
    if not ok then return nil,why end

    if fromCursor then
        H.cancelAbilityDrag()
        if GetCursorInfo() then
            ClearCursor()
            H.resetArrangeTimeout()
        end
        pickup=nil
    end
    H.markPlacement(control,layer,stance)
    if shortcut then return carryShortcut(control,layer,stance,shortcut) end
    local oldAction,newAction=H.effectiveSpellAction(previous),H.effectiveSpellAction(action)
    if oldAction and (carryingReplacement or not H.sameMapping(oldAction,newAction)) then
        return carryReplacement(control,layer,stance,previous)
    end
    local input=H.live and H.live.inputs[control]
    if input then
        return true,H.F("{1} assigned to {2}{3}{4}.",H.actionLabel(action), H.layers[layer].prefix:upper(), input, (stance~=0 and (H.F(" in {1}",H.stanceNames[stance])) or ""))
    end
    return true,H.actionLabel(action).." / "..layout.byID[control].label.." / "..H.layerName(layer,stance)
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
    local carried=not source and H.displacedAbility(cursor)
    if not carried and not cursor then return nil,L("Pick up a spell, item, or macro first.") end
    local layout,inputs,records=H.current()
    if not layout.byID[control] or not H.layers[layer] then return nil,L("Select a visible control first.") end
    stance=layer==1 and (stance or H.currentStance()) or 0
    if stance~=0 and not H.stanceNames[stance] then return nil,L("This stance is no longer available.") end
    local allowed,why=H.canAssign(layout,inputs,records,control,layer)
    if not allowed then return nil,why end

    if carried then
        if lastDrop and lastDrop.action==carried and lastDrop.control==control and lastDrop.layer==layer and lastDrop.stance==stance then
            return true,lastDrop.notice
        end
        if carried.kind=="binding" then return H.moveShortcut(carried,control,layer,stance) end
        return H.placeAbility(control,layer,carried,stance,true)
    end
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
