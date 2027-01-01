-- WoW cannot seek within a sound file. Normal playback uses one continuous
-- master. Resume and scrub use short entries to the next four-second boundary.
local _,H=...
function H.newShowcaseAudio()
    local driver={}
    local handle,nextJoin
    local function quiet()
        if handle and StopSound then StopSound(handle,40) end
        handle,nextJoin=nil,nil
    end
    local function cue(at)
        if not PlaySoundFile or not StopSound then return end
        local clip=at==0 and "Master" or "Join"..at
        local ok,id=PlaySoundFile(H.ui.media.."QuestTogether\\"..clip..".ogg","SFX")
        handle=ok and id or nil
        nextJoin=at>0 and at+4-at%4 or nil
    end
    function driver.start(stage)
        if stage.muted then return stage.position end
        local at=math.floor(stage.position)
        cue(at)
        return at
    end
    function driver.advance(stage,elapsed)
        local position=stage.position+elapsed
        if nextJoin and position>=nextJoin and position<stage.duration then cue(math.floor(position)) end
        return position
    end
    function driver.volume(stage)
        if stage.muted then quiet()
        elseif stage.playing then nextJoin=math.ceil(stage.position) end
    end
    driver.stop=quiet
    return driver
end
