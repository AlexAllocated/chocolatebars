-- Use the real film driver, walk the entire timeline and verify every media
-- path offline. No client, other addons or studio files are required.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local function exists(path)
    local f=assert(io.open(path,"rb"))
    f:close()
end
local reel=H.questTogetherReel()
assert(#reel.frames==2730 and #reel.captions==42)
-- Fern's expression is the fifth sprite in this shot. Compare its atlas
-- reference to the resting pose just before Gary answers from off screen.
local function expression(i)
    local first=4*13+1
    return reel.frames[i+1]:sub(first,first+1)
end
local resting=expression(60*30)
local speaking=false
for i=math.ceil(58.19*30),60*30-1 do
    if expression(i)~=resting then speaking=true end
end
assert(speaking,"Fern should speak during her question")
for i=math.ceil(60.05*30),math.ceil(61.02*30)-1 do
    assert(expression(i)==resting,"Fern mouths Gary's off-screen reply at frame "..i)
end
for i=1,90 do exists("Media/QuestTogether/Join"..i..".ogg") end
exists("Media/QuestTogether/Master.ogg")
local page=CreateFrame("Frame",nil,UIParent)
local play=H.LibChev.PortfolioCinema(page,{screen=UIParent,questPath=H.ui.media.."QuestTogether\\",create=function(kind,parent) return CreateFrame(kind,nil,parent) end})
page.player=play("QuestTogether")
local player=page.player
local stage=player.stage
local before=#env.sounds
local sheets={}
player:Subtitles(true)
for i,frame in ipairs(reel.frames) do
    assert(#frame>0 and #frame%13==0 and #frame<=80*13)
    stage.scripts.OnUpdate(stage,1/30)
end
if stage.scripts.OnUpdate then stage.scripts.OnUpdate(stage,.001) end
assert(stage.ended and not stage.scripts.OnUpdate and #env.sounds==before)
for _,rect in ipairs(reel.atlas) do
    assert(rect[2]>=0 and rect[2]<rect[3] and rect[3]<=1)
    assert(rect[4]>=0 and rect[4]<rect[5] and rect[5]<=1)
    if not sheets[rect[1]] then
        exists("Media/QuestTogether/Scene"..rect[1]..".blp")
        sheets[rect[1]]=true
    end
end
assert(#sheets==6)
local objects=#env.all
player:Play()
for i=90,1,-1 do
    player:Seek(i+.25)
    assert(env.sounds[#env.sounds].path==H.ui.media.."QuestTogether\\Join"..i..".ogg")
end
assert(#env.all==objects)
player.frame:Hide()
assert(not stage.scripts.OnUpdate and env.sounds[#env.sounds].stopFade)
PlaySoundFile=nil
page.player=play("QuestTogether")
stage.scripts.OnUpdate(stage,92)
assert(stage.ended and not stage.scripts.OnUpdate)
print("Played 2,730 QuestTogether frames, all seek points and silent fallback without QT installed.")
