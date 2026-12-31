local _,H=...
local L=H.L
H.movement = {
    {"MOVEFORWARD",L("Forward"),L("Fwd"),direction=0}, {"MOVEBACKWARD",L("Backward"),L("Back"),direction=4},
    {"STRAFELEFT",L("Strafe left"),"SL",direction=6}, {"STRAFERIGHT",L("Strafe right"),"SR",direction=2},
    {"TURNLEFT",L("Turn left"),"TL",direction=6}, {"TURNRIGHT",L("Turn right"),"TR",direction=2},
    {"JUMP",L("Jump / ascend"),L("Jump"),direction=0}, {"TOGGLEAUTORUN",L("Autorun"),L("Run"),utility=true},
    {"SITORSTAND",L("Sit / descend"),L("Down"),direction=4}, {"PITCHUP",L("Pitch up"),L("Up"),direction=0},
    {"PITCHDOWN",L("Pitch down"),L("Down"),direction=4}, {"MOVEANDSTEER",L("Move and steer"),L("Fwd"),direction=0},
    {"TOGGLERUN",L("Run / walk"),L("Run"),utility=true}, {"FOLLOWTARGET",L("Follow target"),L("Follow"),utility=true},
}
H.moves = {}
for _,move in ipairs(H.movement) do H.moves[move[1]]=move end

local bits={SHIFT=1,CTRL=2,ALT=4}
function H.splitChord(chord)
    local token,mask=chord:upper(),0
    while true do
        local modifier,rest=token:match("^([A-Z]+)%-(.+)$")
        if not bits[modifier] then return token,mask+1 end
        mask=mask+bits[modifier]; token=rest
    end
end

local function compactKeys(...)
    local keys={}
    for i=1,select("#",...) do
        local key=select(i,...)
        if key then keys[#keys+1]=key end
    end
    return keys
end
function H.commandKeys(command,context)
    return compactKeys(GetBindingKey(command,nil,context))
end

function H.shortcutContext(command)
    local context=C_KeyBindings.GetBindingContextForAction(command)
    if context and context~=0 then return context end
end

-- GetBindingAction can fall back to a less specific chord. Confirm that the
-- command owns this exact key in the saved set, excluding addon overrides.
function H.nativeShortcut(token,layer,cache)
    if not token then return end
    local command=GetBindingAction(H.layers[layer].prefix:upper()..token,false)
    if not command or command=="" then return end
    local keys=cache and cache[command]
    if not keys then
        local context=H.shortcutContext(command)
        keys=H.commandKeys(command,context); keys.context=context
        if cache then cache[command]=keys end
    end
    for i=1,#keys do
        local key,n=H.splitChord(keys[i])
        if key==token and n==layer then return keys[i],command,keys.context end
    end
end

-- Only the device bank stores edits. A missing layer follows WoW, false
-- deliberately consumes the chord, and a string routes it to that command.
function H.hasShortcuts(record)
    return record and ((record.shortcuts and next(record.shortcuts)~=nil)
        or (record.contextShortcuts and next(record.contextShortcuts)~=nil))
end
function H.writeShortcut(record,layer,command,context)
    local routes=record.shortcuts
    if context then
        record.contextShortcuts=record.contextShortcuts or {}
        routes=record.contextShortcuts[context] or {}
        record.contextShortcuts[context]=routes
    else
        routes=routes or {}
        record.shortcuts=routes
    end
    routes[layer]=command
    if not next(routes) then
        if context then
            record.contextShortcuts[context]=nil
            if not next(record.contextShortcuts) then record.contextShortcuts=nil end
        else record.shortcuts=nil end
    end
end

function H.resetLayer(record,layer)
    record[layer]=nil
    if layer==1 then record.move,record.replacedMovementInput,record.underMovement=nil,nil,nil end
    H.writeShortcut(record,layer,nil)
    for context in pairs(record.contextShortcuts or {}) do H.writeShortcut(record,layer,nil,context) end
end

-- A housing shortcut must not replace the ordinary route outside its context.
-- Track changes even if the player has no native keys in that context.
local contexts={}
local function contextActive(context)
    return C_KeyBindings.IsBindingContextActive and C_KeyBindings.IsBindingContextActive(context) or false
end
local function resolvedShortcuts(source,native)
    if not H.hasShortcuts(source) then return end
    local routes=CopyTable(source.shortcuts or {})
    for layer,command in pairs(native or {}) do
        if H.shortcutContext(command) then routes[layer]=nil end
    end
    for context,commands in pairs(source.contextShortcuts or {}) do
        contexts[context]=contextActive(context)
        if contexts[context] then
            for layer,command in pairs(commands) do
                routes[layer]=command
            end
        end
    end
    return routes
end

H.nativeBindings={}
function H.refreshNativeBindings()
    local tokens,current,cache={},{},{}
    for _,key in ipairs(H.familyLayouts.keyboard.keys) do tokens[key.id]=true end
    for _,layout in pairs(H.familyLayouts) do
        if layout.refill then
            for _,key in ipairs(layout.keys) do
                if key.profileInput then tokens[key.profileInput]=true end
            end
        end
    end
    for _,family in pairs(H.db.inputs) do
        if type(family)=="table" then
            for _,token in pairs(family) do
                if type(token)=="string" and not H.modKeys[token] then tokens[token]=true end
            end
        end
    end
    for token in pairs(tokens) do
        for layer=1,#H.layers do
            local _,command=H.nativeShortcut(token,layer,cache)
            if command then
                current[token]=current[token] or {}
                current[token][layer]=command
            end
        end
    end
    local prior=H.nativeBindings
    H.nativeBindings=current
    local changed=false
    for context,wasActive in pairs(contexts) do
        contexts[context]=contextActive(context)
        if contexts[context]~=wasActive then changed=true end
    end
    if changed then return true end
    for token,layers in pairs(current) do
        if not prior[token] then return true end
        for n=1,#H.layers do if prior[token][n]~=layers[n] then return true end end
    end
    for token in pairs(prior) do if not current[token] then return true end end
    return false
end

function H.baseMovement(record,token)
    local explicit=record and H.moves[record.move]
    if explicit and not explicit.utility then return record.move end
    local native=H.nativeBindings[token]
    local command=native and native[1]
    local move=H.moves[command]
    if move and not move.utility then return command end
end

-- A deliberate keyboard movement drag can target another movement key.
-- Other drops still respect the inherited movement protection.
function H.keyboardMovement(id,command)
    local move=H.moves[command]
    return H.keyboardKeyIDs[id] and move and not move.utility
end

function H.canReplaceMovement(key,source)
    -- After a move, the local command (or explicit empty) takes priority
    -- over the saved WoW binding. In particular a vacated key is reusable.
    if key and H.keyboardKeyIDs[key.id] and source and source.shortcuts and source.shortcuts[1]~=nil then return true end
    -- A confirmed contextual shortcut only replaces movement while that
    -- context is active. Keep following WoW outside it.
    if key and H.keyboardKeyIDs[key.id] and source and source.contextShortcuts then
        for context,routes in pairs(source.contextShortcuts) do
            if routes[1]~=nil and contextActive(context) then return true end
        end
    end
    local explicit=source and H.moves[source.move]
    return key and key.replaceMovement and not (explicit and not explicit.utility)
end

local function resolveStances(record,source,layer)
    local cells=H.stanceActions(source,layer)
    if not cells then return end
    for stance,variant in pairs(cells) do
        if H.stanceNames[stance] then
            local context=variant and variant.kind=="binding" and variant.context
            if context then contexts[context]=contextActive(context) end
            if not context or contexts[context] then
                H.writeStance(record,layer,stance,H.effectiveSpellAction(variant))
            end
        end
    end
end

-- A finger assignment can override movement locally. Keep the native route
-- in every stance that does not have its own mapping.
function H.resolveRecords(layout,inputs,saved,deviceID)
    local records={}
    for _,key in ipairs(layout.keys) do
        local id=key.id
        local source=saved[id]
        local move=H.baseMovement(source,inputs[id])
        local native=H.nativeBindings[inputs[id]]
        if source or native then
            local fixed=H.fixedInput(key,layout,deviceID)
            local record={fixedThumb=fixed,move=move,native=native,temporarySlots=source and source.temporarySlots and CopyTable(source.temporarySlots)}
            record.canReplaceMove=H.canReplaceMovement(key,source)
            record.shortcuts=resolvedShortcuts(source,native)
            local base=record.shortcuts and record.shortcuts[1]
            if base~=nil and (not move or record.canReplaceMove) then
                -- Locally placed movement stays editable, including on a
                -- keyboard key which was originally free.
                move=H.moves[base] and not H.moves[base].utility and base or nil
                record.move,record.canReplaceMove=move,true
            elseif base~=nil then
                record.shortcuts[1],base=nil,nil
            end
            if source and not fixed and (not move or record.canReplaceMove) then
                resolveStances(record,source,1)
            end
            if move and record.canReplaceMove and source then
                if (source.replacedMovementInput and source.replacedMovementInput==inputs[id]) or source[1] then
                    record.emptyMovement=not source[1] and source.replacedMovementInput==inputs[id]
                    move=nil
                elseif record.stances then
                    record.inheritedMove=move
                    move=nil
                end
                record.move=move
            end
            if not move and source and H.moves[source.move] and H.moves[source.move].utility then record.utility=source.move end
            records[id]=record
            if source and not move then record[1]=H.effectiveSpellAction(source[1]) end
            -- Base movement protection must not suppress Shift+W, etc.
            if source and not fixed then
                for n=2,#H.layers do
                    record[n]=H.effectiveSpellAction(source[n])
                    resolveStances(record,source,n)
                end
            end
        end
    end
    return records
end


-- Only the unmodified input can carry protected movement.
function H.cellMovement(record,layer,stance)
    if not record or (layer~=1 and not record.fixedThumb) then return end
    if record.move then return record.move end
    if record.inheritedMove and not (record.stances and record.stances[stance]~=nil) then return record.inheritedMove end
end

function H.cellBinding(record,layer,stance)
    if record and record.fixedThumb then layer=1 end
    if not record then return end
    if stance and stance~=0 then
        local override=H.savedCellValue(record,layer,stance)
        if override~=nil then
            if override and override.kind=="binding" then return override.id end
            return
        end
    end
    if record[layer] or (layer==1 and (record.move or record.inheritedMove)) then return end
    if record.shortcuts and record.shortcuts[layer]~=nil then return record.shortcuts[layer] or nil end
    local command=(layer==1 and record.utility) or (record.native and record.native[layer])
    local move=H.moves[command]
    -- On modifier layers, an exact movement binding is an editable WoW shortcut.
    if layer>1 or not move or move.utility then return command end
end
