local _,H=...
local clips={tear="WrapperTear-Paper01", fracture="BarBreak-Foley01", snap="BarJoin-Foley02"}
local active={}

-- Custom files use WoW's SFX channel. Each slider step has a matching gain
-- baked into the recording so changing our clips never changes the game mix.
function H.roundSoundVolume(value)
    return math.floor(math.max(0,math.min(1,value))*20+.5)/20
end

function H.stopBarSound(cue,handle)
    local playing=active[cue]
    if playing and (not handle or playing==handle) then
        StopSound(playing,60)
        active[cue]=nil
    end
end

function H.playBarSound(cue)
    if not H.db.soundEffects then return end
    local volume=cue=="tear" and H.db.tearVolume or H.db.breakVolume
    if volume==0 then return end
    H.stopBarSound(cue)
    local name=clips[cue]
    if volume<1 then name=name..("-V%02d"):format(math.floor(volume*100+.5)) end
    local played,handle=PlaySoundFile(H.ui.media..name..".ogg","SFX")
    if played then active[cue]=handle; return handle end
end

function H.setBarSounds(enabled)
    H.db.soundEffects=enabled
    if not enabled then
        for cue in pairs(clips) do H.stopBarSound(cue) end
    end
end

function H.setBarVolume(cue,value)
    local volume=H.roundSoundVolume(value)
    if cue=="tear" then H.db.tearVolume=volume else H.db.breakVolume=volume end
    if volume==0 then
        H.stopBarSound(cue)
        if cue=="fracture" then H.stopBarSound("snap") end
    end
end
