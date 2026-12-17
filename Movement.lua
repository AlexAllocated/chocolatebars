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

-- GetBindingAction can fall back to a less specific chord. Confirm that the
-- command owns this exact key in the saved set, excluding addon overrides.
function H.nativeShortcut(token,layer,cache)
    if not token then return end
    local command=GetBindingAction(H.layers[layer].prefix:upper()..token,false)
    if not command or command=="" then return end
    local keys=cache and cache[command]
    if not keys then
        local context=C_KeyBindings.GetBindingContextForAction(command)
        keys=H.commandKeys(command,context); keys.context=context
        if cache then cache[command]=keys end
    end
    for i=1,#keys do
        local key,n=H.splitChord(keys[i])
        if key==token and n==layer then return keys[i],command,keys.context end
    end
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

function H.canReplaceMovement(key,source)
    local explicit=source and H.moves[source.move]
    return key and key.replaceMovement and not (explicit and not explicit.utility)
end

-- Saved fingers from earlier versions can still layer abilities over a native
-- movement binding until the player next edits that key.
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
            if move and record.canReplaceMove and source then
                if source.replacedMovementInput==inputs[id] or source[1] then
                    record.emptyMovement=not source[1] and source.replacedMovementInput==inputs[id]
                    move=nil
                elseif source.stances then
                    for form in pairs(source.stances) do
                        if H.stanceNames[form] then record.inheritedMove=move; move=nil; break end
                    end
                end
                record.move=move
            end
            if not move and source and H.moves[source.move] and H.moves[source.move].utility then record.utility=source.move end
            records[id]=record
            if source then
                for n=1,fixed and 1 or #H.layers do
                    if n~=1 or not move then record[n]=H.effectiveSpellAction(source[n]) end
                end
                if not fixed and not key.fixedThumb and not move and source.stances then
                    for stance,variant in pairs(source.stances) do
                        if H.stanceNames[stance] then
                            record.stances=record.stances or {}
                            record.stances[stance]=H.effectiveSpellAction(variant)
                            if variant or record.inheritedMove then record.hasStanceAction=true end
                        end
                    end
                end
            end
        end
    end
    return records
end


-- A stance-specific route owns the Base chord even where the stance has an
-- intentionally empty action. Do not advertise a native command on that route.
function H.cellMovement(record,layer,stance)
    if not record or (layer~=1 and not record.fixedThumb) then return end
    if record.move then return record.move end
    if record.inheritedMove and not (record.stances and record.stances[stance]~=nil) then return record.inheritedMove end
end

function H.cellBinding(record,layer)
    if record and record.fixedThumb then layer=1 end
    if not record or record[layer] or (layer==1 and (record.move or record.hasStanceAction)) then return end
    local command=(layer==1 and record.utility) or (record.native and record.native[layer])
    local move=H.moves[command]
    -- On modifier layers, an exact movement binding is an editable WoW shortcut.
    if layer>1 or not move or move.utility then return command end
end
