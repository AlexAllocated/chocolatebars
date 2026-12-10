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

function H.baseMovement(record,token)
    local native=H.nativeMovement[token]
    return (record and record.move) or (native and native[1])
end

-- A Base movement binding masks saved Base and stance abilities until the
-- binding changes. Modifier assignments always use their saved actions.
function H.resolveRecords(layout,inputs,saved)
    local records={}
    for _,key in ipairs(layout.keys) do
        local id=key.id
        local source=saved[id]
        local move=H.baseMovement(source,inputs[id])
        if source or move then
            local record={move=move}
            records[id]=record
            if source then
                for n=1,#H.layers do
                    if n~=1 or not move then record[n]=source[n] end
                end
                if not move and source.stances then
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
    return records
end
