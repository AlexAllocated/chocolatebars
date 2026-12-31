-- Downrank & Associates • 1994 local cable buy. All cuts on the studio master.
local min,max,sin,pi=math.min, math.max, math.sin, math.pi
local ivory,gold,mint,black="FFFCED","FFDE82","ABFFD1","070515"
local function ramp(a,b) return min(1,max(0,(t-a)/(b-a))) end
local function smooth(a,b)
    local q=ramp(a,b)
    return q*q*(3-2*q)
end
local function bump(a,d) return sin(pi*ramp(a,a+d)) end
local function slam(a,d)
    local s=ramp(a,a+d)-1
    return max(.01,1+2.4*s^3+1.4*s^2)
end
local function quad(k,x,y,w,a) sprite(k,x,y,w,w,a) end
local function wide(k,x,y,w,a) sprite(k,x,y,w,w*.18,a) end
local function fill(k,a) sprite(k,480,270,962,542,a) end
local function typeface(key,x,y,size,w,col,a)
    if a and a<.01 then return end
    caption(key,x+2,y+2,size,w,black,a)
    caption(key,x,y,size,w,col or ivory,a)
end
local function plate(key,x,y,w,size,alpha)
    sprite("black",x+4,y+5,w,58,.7*alpha)
    sprite("red",x,y,w,58,alpha)
    sprite("gold",x,y-29,w,3,alpha)
    sprite("gold",x,y+29,w,3,alpha)
    typeface(key,x,y-1,size,w-24,ivory,alpha)
end
local function subtitle(id)
    if subtitlesEnabled == false then return end
    sprite("black",480,489,880,53,.89)
    caption(id,480,489,26,849,ivory)
end
-- Fixed lens and focus coordinates for the rostrum camera. Every axis is uniform.
local function shot(k,zoom,px,py)
    sprite(k,480+(480-px)*(zoom-1),270+(270-py)*(zoom-1),961*zoom,541*zoom)
    sprite("gradient",480,456,962,174,.72)
end
local function glint(x,y,at,width)
    local n=bump(at,.42)
    if n>.001 then quad("flare",x,y,n*width,n) end
end
local function shower(x,y,r,at)
    local s=ramp(at,at+.9)
    if s<=0 or s>=1 then return end
    for j=1,21 do
        local radius=r*(1-(1-s)^3)*(.43+j%6*.12)
        quad("flare",x+radius*math.cos(j*2.4),y-radius*sin(j*2.4)+110*s*s,(22+j%4*9)*sin(pi*s),1-s*s)
    end
end
local function sparkle(x,y,p)
    for j=1,14 do
        local n=(p+j*.071)%1
        quad("flare",x+sin(j*12.23)*215+14*sin(5*n+j),y+142-n*319,36*sin(n*pi),sin(n*pi)*.89)
    end
end
local function glimmer(at,x,y,w)
    local n=ramp(at,at+.62)
    if n>0 and n<1 then
        quad("flare",x+w*(n-.5),y,124*sin(pi*n))
    end
end
local function station()
    sprite("ch21",881,44,67,40,.64)
    sprite("gold",879,64,61,2,.56)
end
local function blinds(at)
    local d=t-at
    if d<-.19 or d>.19 then return end
    for j=0,8 do
        local k=(d-(j-4)*.014)/.126
        if math.abs(k)<1 then
            local w=1070*(1-math.abs(k))
            local x=k<0 and w*.5 or 960-w*.5
            sprite("blue",x,30+j*60,w,61)
            sprite("gold",x+w*.5-7,30+j*60,14,61)
        end
    end
end
local function lower(at,who,sub)
    -- Leave room for Gary's chin and Burt's pointing hand.
    local width=who=="gary" and 322 or 414
    local left=13-(width+40)*(1-smooth(at,at+.26))
    local x=left+width*.5
    local nameX=x+51
    sprite("blue",x,397,width,95,.97)
    sprite("gold",x,350,width,3)
    sprite("red",x,424,width,36)
    sprite("gold",x,443,width,4)
    quad("seal",left+62,397,101*slam(at+.16,.33))
    if who=="gary" then sprite(who,nameX,379,133,60)
    else sprite(who,nameX,379,282,50) end
    typeface(sub,nameX,424,21,width-132)
    glint(left+44,363,at+.3,83)
end
local function key(x,y,size,rank)
    quad("key",x,y,size)
    quad("spell",x,y,size*.72)
    quad("mark"..rank,x-size*.34,y-size*.34,size*.32)
    typeface("F",x+size*.326,y-size*.31,size*.16,size*.23)
end
local function click(x,y,a)
    if t<a or t>a+.36 then return end
    local n=ramp(a,a+.36)
    quad("ring",x,y,18+121*n,1-n)
end
local function mouse(x,y)
    sprite("mouse",x,y,108,149)
end
local function demo()
    fill("sky")
    for i=0,7 do
        sprite("white",(i*173+t*32)%1080-55,248,1,338,.075)
    end
    sprite("gold",480,108,906,3)
    sprite("gold",480,437,906,3)
    wide("word",472,59,460)
    glimmer(16.85,480,50,392)
    -- The original binding remains on the left even after a one-time cast.
    local open=smooth(17.51,17.77)
    local x=392-162*open
    local w=221+27*bump(16.87,.45)-14*bump(17.43,.17)
    key(x,245,w,4)
    if t<17.72 then
        mouse(596,245)
        click(618,213,17.48)
        glint(618,213,17.34,64)
    end
    if open>.015 and t<19.66 then
        local px=627+510*(1-open)
        sprite("black",px+6,253,382,252,.65)
        sprite("gold",px,246,382,252)
        sprite("black",px,246,377,247)
        typeface("spell",px,147,24,345,gold)
        local selected=t<18.48 and 4 or t<18.72 and 3 or t<18.93 and 2 or 1
        for i=1,4 do
            local y=188+(4-i)*51
            sprite(i==selected and "active" or "row",px,y,366,48)
            if i==4 then quad("star",px-155,y,23) end
            typeface("rank"..i,px,y,23,253,i==selected and ivory or "D3DEFF")
        end
    end
    if t<19.66 then
        local cx=438-122*bump(17.54,.58)+278*smooth(17.55,18.17)
        local cy=302-110*open+152*smooth(18.28,19.15)
        click(cx,cy,19.46)
        sprite("arrow",cx+22,cy+26,59,69)
        typeface(t<18.08 and "arrangeOff" or "once",480,403,29,845,gold)
    else
        sprite("gold",627,246,414,235)
        sprite("buffed",627,246,408,229)
        sprite("black",627,334,408,53,.88)
        quad("spell",474,332,54)
        quad("mark1",454,312,26)
        typeface("spell",660,334,25,283,ivory)
        typeface("received",627,400,27,412,mint)
        typeface("kept",230,400,27,345,gold)
        shower(628,214,121,19.67)
        glint(472,324,20.41,74)
        click(155,170,21.28)
        glint(157,159,21.21,97)
        glint(300,184,22.29,90)
    end
end

if t>=38.80 then
    fill("black")
    return
end
if t<4.76 then
    shot("meadow",1.005+.075*smooth(0,4.76),446,184)
    -- Label the target and the caster separately, leaving the meadow visible.
    sprite("gold",191,392,298,100)
    sprite("black",191,392,294,96,.96)
    sprite("gary",191,373,120,54)
    typeface("level",191,415,23,253,ivory)
    sprite("gold",751,392,350,100)
    sprite("black",751,392,346,96,.96)
    key(631,392,83-10*bump(1.66,.25),4)
    typeface("spell",794,374,23,226,ivory)
    typeface("rank4",794,410,23,220,gold)
    if t>=1.76 then
        local n=slam(1.76,.24)
        if n>.1 then plate("low",291,51,494*n,34*n,min(n,1)) end
    end
    subtitle(t<1.59 and "hook" or t<2.98 and "deniedQ" or "lowQ")
elseif t<11.78 then
    local z=1.015+.065*smooth(4.76,6.96)
    if t>=6.96 then z=1.18+.105*smooth(6.96,9.65) end
    if t>=9.65 then z=1.54+.125*smooth(9.65,11.78) end
    shot("client",z,442,194)
    if t<6.96 then lower(4.79,"gary","level") end
    subtitle(t<6.96 and "power" or t<9.65 and "lower" or "hard")
elseif t<14.61 then
    shot("attorney",1.016+.14*smooth(11.78,14.61),635,153)
    lower(11.89,"burt","lawyer")
    subtitle(t<12.98 and "name" or "rightTo")
elseif t<16.78 then
    local z=1.03+.22*smooth(14.61,16.47)
    -- Keep the small spell aligned with the gap in Burt's painted hand.
    local px,py=400,235
    shot("pinch",z,px,py)
    local x,y=px+(317-px)*z,py+(251-py)*z
    if t>15.21 then
        local n=slam(15.21,.21)
        quad("flare",x,y,103*n)
        quad("spell",x,y,23*z*n)
        glint(x,y,15.5,68)
    end
    subtitle("smaller")
elseif t<23.51 then
    demo()
    subtitle(t<18.08 and "right" or t<20.9 and "cast" or "unchanged")
elseif t<24.8 then
    shot("won",1+.075*smooth(23.51,24.8),332,142)
    sparkle(314,202,t-23.5)
    subtitle("thanks")
elseif t<32.98 then
    fill("sky")
    sparkle(471,232,t*.34)
    local s=slam(24.78,.43)
    sprite("box",209,236,302*s,358*s)
    quad("cd",332,350,141*slam(25,.53))
    glint(351,310,25.45,98)
    wide("word",648,141,524)
    glimmer(24.98,646,127,448)
    sprite("gold",652,202,468,3)
    typeface("edition",652,249,39,449,gold)
    if t>=27.62 then
        local n=slam(27.62,.33)
        if n>.1 then plate("tag",654,341,476*n,33*n,min(n,1)) end
        glint(865,313,28.66,95)
    else
        quad("seal",649,348,114)
    end
    subtitle(t<26.20 and "brand" or t<27.62 and "when" or t<29.15 and "go" or t<30.86 and "fine" or "results")
else
    -- No station bug, wipes or flourish. Let the wide shot read before Gary speaks.
    shot("ghost",1,480,270)
    if t>=33.53 then
        subtitle(t<35.84 and "rez" or t<37.24 and "fullRank" or "mana")
    end
end
if t<16.78 or t>=23.51 and t<24.8 then station() end
sprite("vhs",480,270,960,540,.075)
blinds(11.78)
blinds(16.78)
blinds(24.8)
