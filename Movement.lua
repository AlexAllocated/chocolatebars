local _,H=...
H.movement = {
    {"MOVEFORWARD","Forward","Fwd",direction=0}, {"MOVEBACKWARD","Backward","Back",direction=4},
    {"STRAFELEFT","Strafe left","SL",direction=6}, {"STRAFERIGHT","Strafe right","SR",direction=2},
    {"TURNLEFT","Turn left","TL",direction=6}, {"TURNRIGHT","Turn right","TR",direction=2},
    {"JUMP","Jump / ascend","Jump",direction=0}, {"TOGGLEAUTORUN","Autorun","Run",direction=0},
    {"SITORSTAND","Sit / descend","Down",direction=4}, {"PITCHUP","Pitch up","Up",direction=0},
    {"PITCHDOWN","Pitch down","Down",direction=4}, {"MOVEANDSTEER","Move and steer","Fwd",direction=0},
    {"TOGGLERUN","Run / walk","Run"}, {"FOLLOWTARGET","Follow target","Follow"},
}
H.moves = {}
for _,move in ipairs(H.movement) do H.moves[move[1]]=move end

local bits={SHIFT=1,CTRL=2,ALT=4}
local function splitChord(chord)
    local token,mask=chord:upper(),0
    while true do
        local modifier,rest=token:match("^([A-Z]+)%-(.+)$")
        if not bits[modifier] then return token,mask+1 end
        mask=mask+bits[modifier]; token=rest
    end
end

H.nativeMovement={}
function H.refreshMovementBindings()
    local current={}
    for _,move in ipairs(H.movement) do
        for _,chord in pairs({GetBindingKey(move[1])}) do
            local token,layer=splitChord(chord)
            current[token]=current[token] or {}
            current[token][layer]=move[1]
        end
    end
    local prior=H.nativeMovement
    H.nativeMovement=current
    for token,layers in pairs(current) do
        if not prior[token] then return true end
        for n=1,#H.layers do if prior[token][n]~=layers[n] then return true end end
    end
    for token in pairs(prior) do if not current[token] then return true end end
    return false
end

function H.protectsMovement(layer)
    return layer==1 or H.db.movementLayers[layer]
end

function H.movementAt(record,token,layer)
    local native=H.nativeMovement[token]
    local command=(record and record.move) or (native and (native[layer] or native[1]))
    -- False marks a movement input rendered as an ordinary key on this layer.
    -- Nil leaves unassigned physical D-pad directions with their normal artwork.
    if command then return H.protectsMovement(layer) and command end
end

-- Snapshot what each key displays and executes. A protected cell can retain
-- a saved ability underneath it, including one created before a WoW rebind.
function H.resolveRecords(layout,inputs,saved)
    local records={}
    for _,key in ipairs(layout.keys) do
        local id=key.id
        local source=saved[id]
        if source or H.nativeMovement[inputs[id]] then
            local record={moves={}}
            records[id]=record
            for n=1,#H.layers do
                local action=source and source[n]
                local move=H.movementAt(source,inputs[id],n)
                record.moves[n]=move
                if not move then
                    record[n]=action
                    if n==1 and source and source.stances then
                        for stance,variant in pairs(source.stances) do
                            if H.stanceNames[stance] then
                                record.stances=record.stances or {}
                                record.stances[stance]=variant
                            end
                        end
                    end
                end
            end
        end
    end
    return records
end
