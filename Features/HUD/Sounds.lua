local _,H=...
local clips={unbox="Unbox-Cardboard02",tear="WrapperTear-Paper01",fracture="BarBreak-Foley01",
    snap="BarJoin-Foley02",crunch="BarCrunch04"}
local fader={unbox="tearVolume",tear="tearVolume",fracture="breakVolume",snap="breakVolume",crunch="crunchVolume"}
local active={}

-- Custom files use WoW's SFX channel. Each slider step has a matching gain
-- baked into the recording so changing our clips never changes the game mix.
function H.roundSoundVolume(value,cue)
    local steps=cue=="tear" and value<=.25 and 40 or 20
    return math.floor(math.max(0,math.min(1,value))*steps+.5)/steps
end

-- Store the actual gain so older saves keep playing the exact same recording.
-- The tear fader reaches quarter gain at its midpoint and half gain at 75%.
function H.tearSliderValue()
    local gain=H.db.tearVolume
    if gain<=.25 then return gain*2 end
    if gain<=.5 then return gain+.25 end
    return (gain+1)/2
end

function H.stopBarSound(cue,handle)
    local playing=active[cue]
    if playing and (not handle or playing==handle) then
        StopSound(playing,60)
        active[cue]=nil
    end
end

function H.playBarSound(cue,artwork)
    if not H.db.soundEffects or (cue=="crunch" and not H.db.bites) then return end
    local volume=H.db[fader[cue]]
    if volume==0 then return end
    H.stopBarSound(cue)
    -- Both edits use the same fader and playback handle.
    local name=cue=="crunch" and artwork=="Smores" and "BarCrunchSmores" or clips[cue]
    if volume<1 then
        local halfPercent=math.floor(volume*200+.5)
        name=name..("-V%02d"):format(math.floor(halfPercent/2))
        if halfPercent%2==1 then name=name.."p5" end
    end
    local played,handle=PlaySoundFile(H.ui.media..name..".ogg","SFX")
    if played then active[cue]=handle; return handle end
end

function H.setBarSounds(enabled)
    H.setPreference("soundEffects",enabled)
    if not enabled then
        for cue in pairs(clips) do H.stopBarSound(cue) end
    end
end

function H.setBarVolume(cue,value)
    if cue=="tear" then
        if value<=.5 then value=value/2
        elseif value<=.75 then value=value-.25
        else value=value*2-1 end
    end
    local volume=H.roundSoundVolume(value,cue)
    local setting=fader[cue]
    H.setPreference(setting,volume)
    if volume==0 then
        for sound,control in pairs(fader) do
            if control==setting then H.stopBarSound(sound) end
        end
    end
end
