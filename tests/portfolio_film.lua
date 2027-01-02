-- Use only the installed files and WoW fixtures. Decoder errors may first
-- appear many shots into a film or only when entering from a seek.
local env=dofile("tests/runtime.lua")
local root,hostName=arg[1] or ".",arg[2] or "chocolatebars"
local H={}
for _,path in ipairs({"Libs/libchev/libchev","Libs/libchev/VideoPlayer","Libs/libchev/TiledFilm","Libs/libchev/PortfolioFilms",
    "ChocolateBarsFilmData","QuestTogetherFilmData"}) do
    assert(loadfile(root.."/"..path..".lua"))(hostName,H)
end
local function create(kind,parent) return CreateFrame(kind,nil,parent) end
local play,stop=H.LibChev.PortfolioCinema(UIParent,{create=create,screen=UIParent,locale="enUS",
    questPath=hostName=="chocolatebars" and "Interface\\AddOns\\chocolatebars\\Media\\QuestTogether\\" or nil})
local seen={}
local function exists(path)
    if type(path)~="string" or seen[path] then return end
    local name=path:gsub("\\","/"):match("^Interface/AddOns/"..hostName.."/(.+)$")
    if name then
        local f=assert(io.open(root.."/"..name,"rb"))
        f:close()
        seen[path]=true
    end
end
local p=play("chocolatebars")
local stage=p.stage
for frame=0,3059 do
    env.now=frame/60
    if stage.scripts.OnUpdate then stage.scripts.OnUpdate(stage,1/60) end
end
assert(stage.ended and not stage.playing and not stage.scripts.OnUpdate)
p:Play()
for tick=101,1,-1 do
    p:Seek(tick/2)
    stage.scripts.OnUpdate(stage,0)
    assert(env.sounds[#env.sounds].path:find(string.format("-%03d.ogg",tick),1,true))
end
local q=play("QuestTogether")
assert(not p.frame:IsShown() and not stage.playing and q.stage.playing)
q:Seek(81.5)
stop()
assert(not q.stage.playing)
for _,r in ipairs(env.all) do exists(r.tex) end
for _,s in ipairs(env.sounds) do exists(s.path) end
local count=0
for _ in pairs(seen) do count=count+1 end
assert(count>=154,count)
print(hostName.." portfolio playback, seek and media verification passed ("..count.." distinct files)")
