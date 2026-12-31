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
    local first,sounds=#env.frames+1,#env.sounds
    assert(lib.ReleaseFilmLabel(film.version,locale))
    assert(lib.PlayReleaseFilm(parent,film.version,locale))
    local shell=env.frames[first]
    assert(shell:IsVisible() and shell.parent==parent and shell.scripts.OnUpdate)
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
        local pause,mute=env.frames[first+2],env.frames[first+4]
        shell.scripts.OnUpdate(shell,1.45)
        pause.scripts.OnClick()
        assert(not shell.scripts.OnUpdate)
        pause.scripts.OnClick()
        assert(env.sounds[#env.sounds].path:match("Join1%.ogg$"))
        mute.scripts.OnClick()
        shell.scripts.OnUpdate(shell,.5)
        mute.scripts.OnClick()
        shell.scripts.OnUpdate(shell,.51)
        assert(env.sounds[#env.sounds].path:match("Join2%.ogg$"))
    end
    lib.CloseReleaseFilm()
    assert(not shell:IsVisible() and not shell.scripts.OnUpdate)
    count=count+1
end
assert(count==11)
print("Exercised the full film, cues, replay and dismissal across all eleven locales.")
