-- Exercise the packaged short, or a supplied private review without installing it.
local env=dofile("tests/runtime.lua")
local ns={}
for line in io.lines("chocolatebars.toc") do
    if line:match("%.lua$") then
        assert(loadfile(line=="ReleaseFilmData.lua" and arg[1] or line))("chocolatebars",ns)
    end
end
local lib=ns.LibChev
if not lib.releaseFilm then
    assert(not arg[1] and not lib.ReleaseFilmLabel("1.0.0","enUS"))
    print("No film installed. The player remains dormant.")
    return
end
local film=lib.releaseFilm
local count=0
for locale in pairs(film.captions) do
    local parent=CreateFrame("Frame",nil,UIParent)
    local sounds=#env.sounds
    assert(lib.ReleaseFilmLabel(film.version,locale))
    local ok,player=lib.PlayReleaseFilm(parent,film.version,locale)
    assert(ok and player.frame:IsVisible() and player.frame.parent==parent)
    local shell,controls=player.stage,player.shell
    assert(shell:IsVisible() and shell.scripts.OnUpdate)
    local dt=1/film.fps
    for i=1,film.duration*film.fps do
        shell.scripts.OnUpdate(shell,i==1 and dt*1.001 or dt)
    end
    assert(not shell.scripts.OnUpdate)
    assert(#env.sounds-sounds==#film.cues)
    for i,cue in ipairs(film.cues) do
        local audio=env.sounds[i+sounds]
        assert(audio.path=="Interface\\AddOns\\chocolatebars\\Media\\ReleaseFilm\\"..cue[2]..".ogg")
        assert(audio.channel=="SFX")
    end
    local objects=#env.all
    assert(lib.PlayReleaseFilm(parent,film.version,locale))
    assert(#env.all==objects and shell.scripts.OnUpdate)
    if film.joins then
        local pause,mute=controls.play,controls.mute
        shell.scripts.OnUpdate(shell,1.45)
        pause.scripts.OnClick()
        assert(not shell.scripts.OnUpdate)
        local slider=controls.slider
        slider.scripts.OnMouseDown(slider,"LeftButton")
        slider.scripts.OnValueChanged(slider,1.4,true)
        slider.scripts.OnMouseUp(slider,"LeftButton")
        assert(math.abs(shell.position-1.4)<.01 and not shell.scripts.OnUpdate)
        if film.hasSubtitles then
            local initial=shell.subtitlesEnabled
            controls.subtitles.scripts.OnClick()
            assert(shell.subtitlesEnabled~=initial and not shell.scripts.OnUpdate)
            controls.subtitles.scripts.OnClick()
            assert(shell.subtitlesEnabled==initial)
        end
        pause.scripts.OnClick()
        assert(env.sounds[#env.sounds].path:match("Join1%.ogg$"))
        mute.scripts.OnClick()
        shell.scripts.OnUpdate(shell,.5)
        mute.scripts.OnClick()
        shell.scripts.OnUpdate(shell,.51)
        assert(env.sounds[#env.sounds].path:match("Join2%.ogg$"))
    end
    lib.CloseReleaseFilm()
    assert(not player.frame:IsVisible() and not shell.scripts.OnUpdate)
    count=count+1
end
assert(count==11)
if film.hasSubtitles then
    for _,t in ipairs({.5,3,15,16.7}) do
        local function lines(enabled)
            local text={}
            film.scene(function() end,function(key) text[#text+1]=key end,t,enabled)
            return text
        end
        local on,off=lines(true),lines(false)
        assert(#on==#off+1)
        for i,label in ipairs(off) do assert(on[i]==label) end
    end
end
print("Exercised the full film, cues, replay and dismissal across all eleven locales.")
