-- One deterministic timeline for both MP4 review and the shared in-game player.
local min,max,sin,cos,abs=math.min,math.max,math.sin,math.cos,math.abs
local function clamp(x) return max(0,min(1,x)) end
local function ease(a,b)
    local u=clamp((t-a)/(b-a))
    return u*u*(3-2*u)
end
local function within(a,b) return t>=a and t<b end
local function beat(a,d)
    local u=clamp((t-a)/d)
    return 4*u*(1-u)
end
local function at(id,x,y,w,h,a)
    if x+w>0 and x<960 then sprite(id,x+.5*w,y+.5*h,w,h,a) end
end
local function person(id,x,feet,w,h)
    if x+w*.5>0 and x-w*.5<960 then sprite(id,x,feet-h*(id=="friend4" and .397 or .429),w,h) end
end
local function gary(x,y,k,waving,buffed)
    local u=x-163*k
    local v=y-324*k
    local phase=sin(t*18)
    local arm=waving and (phase<-.32 and "arm0" or phase>.32 and "arm2" or "arm1") or "arm0"
    at(arm,u-9*k,v+170*k,160*k,170*k)
    at("gary",u,v,305*k,347*k)
    if within(2.97,3.11) or within(9.44,9.54) or within(15.62,15.74) or within(26.42,26.53) or within(45.87,46) then at("garyBlink",u+146*k,v+105*k,106*k,78*k) end
    if buffed then at("leaf",u+122*k,v+11*k,65*k,82*k) end
end
local function druid(x,y,k,casting)
    local u=x-272*k
    local v=y-681*k
    at(casting and "staff1" or "staff0",u-97*k,v+108*k,365*k,605*k)
    at("druid",u,v,570*k,710*k)
    if within(1.85,1.97) or within(7,7.13) or within(12.32,12.44) or within(16.58,16.72)
        or within(18.7,18.88) or within(24.85,24.97) or within(30.86,30.97)
        or within(35.67,35.8) or within(40.96,41.06) or within(47.14,47.38) then
        at("blink",u+171*k,v+191*k,160*k,68*k)
    elseif t>=47.38 then
        at("look",u+171*k,v+191*k,160*k,68*k)
    end
end
local function spell(time,x,y,h)
    local u=(t-time)/1.12
    if u<0 or u>=1 then return end
    local a=clamp(6*u)*clamp(5*(1-u))
    local f=y-h*(.17+.87*u)
    sprite("swoop",x,f,153,55,a)
    for i=0,2 do
        local angle=7*u+2.094*i
        local r=17+62*sin(3.14159*u)
        local size=22+7*cos(angle)
        sprite("leaf",x+r*sin(angle),f+cos(angle)*22,size,size*1.24,a)
        sprite("spark",x+(89+6*i)*cos(angle),f+26*sin(angle),12,18,a)
    end
end

local once=13.36
local demo=ease(3.86,5.07)-ease(16.5,17.79)+ease(23.69,25.11)-ease(45.95,46.51)+ease(47.15,48.02)
local queue=ease(18.83,20.03)*450+ease(20.04,21.86)*596-ease(23.76,24.93)*1046
local guest=t<29.49 and 0 or t<31.34 and 1 or t<32.4 and 2 or t<37.81 and 3 or t<40.86 and 4 or 0
local drift=sin(3*t)
local gx=141-60*demo+queue
local dx=424-177*demo+queue
local feet=434-15*demo
local entry=guest==1 and 29.49 or guest==2 and 31.34 or guest==3 and 32.4 or 37.81
local wx=guest==0 and gx or 84-165*(1-ease(entry,entry+.19))
local mark=t>=once and t<29.49 or within(30.32,31.34) or within(31.60,32.4) or within(37.12,37.81) or t>=38.75
local pressed=within(2.47,2.72) or within(30.32,30.56) or within(31.6,31.85) or within(37.12,37.34) or within(38.75,38.99)
local cast=within(once,once+.58) or within(30.32,30.9) or within(31.6,32.18) or within(37.12,37.7) or within(38.75,39.34)
local rank=(t<28.58 or t>=42.19) and 4 or (within(36.65,38.04) or within(41.56,42.19)) and 3 or 2
local menu=within(5.39,once) or within(25.48,28.58) or within(44.16,45.95)
local hovering=within(10.25,once) or within(27.28,28.58)
local bMenu=t>=48.17
local wheel=within(36.65,37.77) or within(38.04,40.43) or within(41.56,44.16)
local k=1.12+.35*demo-.32*queue/1046
local bx=615-286*demo+105*queue/1046
local by=482-216*k
local vx=bx+199.31*k
local vy=by+164.43*k
local mx=vx-16.83*k
local my=vy-18.83*k
local right=within(5.39,5.81) or within(25.48,25.90) or within(28.58,29.1) or within(44.16,44.6) or within(45.95,46.15) or within(48.17,48.71)
local left=within(once,once+.5) or within(.62,.88)
local up=within(36.65,37.12) or within(41.56,42.02) or within(42.19,42.75)
local down=within(38.04,38.74)

-- The film is a pencil drawing on a moving stage. Camera pans are independent
-- from the actual HUD, so controls and the selected unit never scroll away.
sprite("paper",480,270,960,540)
if t<49.14 then
    local world=queue*.18
    at("sky",world-197,0,1168,365)
    at("pine",world-53,115,143,185)
    at("pine",world+789,74,159,206)
    at("inn",queue*.84+485-89*demo,58,218,197)
    at("inn",queue*.84-481,54,285,257)
    at("pine",queue*.84-162,108,128,166)
    for j=1,15 do
        local x=(j*157+world+7*sin(t+j))%960
        sprite("flake",x,(j*97+21*t)%232,4,4,.91)
    end
    local function friend(id,x,y,w,h)
        if x+w*.5<=0 or x-w*.5>=960 then return end
        sprite("ground",x,y,w*.97,13)
        person(id,x,y,w,h)
    end
    if queue>0 then
        friend("friend1",queue-102,398,185,188)
        friend("friend2",queue-308,389,148,195)
        friend("friend3",queue-500,391,143,189)
        friend("friend4",queue-659,390,134,168)
        friend("friend5",queue-798,392,110,144)
        friend("friend6",queue-936,392,106,118)
    end
    sprite("ground",dx+3,feet,236-63*demo,17)
    sprite("ground",wx,feet,183-31*demo,14)
    if t>=.62 then sprite("aim",wx,feet-1,162-32*demo,26) end
    druid(dx,feet+drift*.75,.578-.119*demo,cast)
    if guest==0 then
        local bounce=beat(.19,.44)+beat(.66,.4)+beat(13.55,.49)+beat(18.19,.49)+beat(46.42,.44)
        gary(gx,feet-13*bounce+.89*sin(4*t),.668-.15*demo,t<1.11 or within(18,20) or within(46.11,47.64),t>=14.21)
        spell(once,gx,feet,157)
    else
        local guestArt=guest==1 and "friend1" or guest==2 and "friend2" or guest==3 and "friend3" or "friend4"
        local h=guest==1 and 158 or guest==2 and 171 or guest==3 and 166 or 151
        local hit=guest==1 and 30.32 or guest==2 and 31.60 or guest==3 and 37.12 or 38.75
        person(guestArt,wx,feet-12*beat(hit,.47),guest==1 and 155 or 129,h)
        if t>hit+.58 then sprite("leaf",wx-3,feet-.89*h,22,29) end
        spell(hit,wx,feet,h)
    end
    if t<1.41 then
        at("please",28,113,263,99,1-ease(1.1,1.4))
    elseif within(18,20.11) then
        at("friends",26+queue,104,281,101,1-ease(19.21,19.68))
    elseif within(46.1,47.97) then
        at("thorns",26,112,257,104,1-ease(47.42,47.91))
    end
    if t>=.62 then
        at("target",15,9,220,73)
        if guest==0 then
            gary(51,68,.137,false,t>=14.21)
        else
            person(guest==1 and "friend1" or guest==2 and "friend2" or guest==3 and "friend3" or "friend4",52,69,46,50)
        end
        sprite("level",29,65,27,27)
        caption(guest==0 and "gary" or guest==1 and "pip" or guest==2 and "wiz" or guest==3 and "spike" or "bob",152,30,14,124,"ffdf71")
        caption(guest==3 and "fourteen" or "two",29,65,13,20,"fff5bf")
        if mark then sprite("mark",101,88,28,28) end
    end
    if within(2.47,4.17) then
        local a=1-ease(3.84,4.17)
        sprite("error",448,41,300,39,a)
        caption("error",448,41,18,285,"ff8075",a)
    end
    -- Coordinates are the V and B centers and the two anchors captured by
    -- tests/rank_demo.lua. Only the tutorial zoom and pointer are simulated.
    at("bar",bx,by,280*k,216*k)
    if pressed or rank~=4 then
        local id=pressed and (rank==4 and "hit4" or rank==3 and "hit3" or "hit2") or (rank==3 and "v3" or "v2")
        at(id,bx+180*k,by+145*k,38*k,38*k)
    end
    local last=t>=38.75 and 38.75 or t>=37.12 and 37.12 or t>=31.6 and 31.6 or t>=30.32 and 30.32 or t>=once and once or -10
    local step=math.ceil((1-(t-last)/1.27)*8)
    if step>0 then
        local cd=step==8 and "cd8" or step==7 and "cd7" or step==6 and "cd6" or step==5 and "cd5"
              or step==4 and "cd4" or step==3 and "cd3" or step==2 and "cd2" or "cd1"
        sprite(cd,vx,vy,24*k,24*k)
    end
    local switch=ease(47.12,48.01)
    if t>=1.53 and queue<5 then
        sprite("halo",vx+switch*36*k,vy,38*k,38*k,.98)
    end
    if pressed or within(2.47,2.91) or within(30.32,30.8) or within(31.6,32.08) or within(37.12,37.57) or within(38.75,39.17) then
        sprite("vkey",demo>.5 and 830 or 544,430,58,58)
    elseif t>4.04 and (demo>.66 or right or left) then
        local mouse=right and "mouse2" or left and "mouse1" or up and "mouse3" or down and "mouse4" or "mouse0"
        sprite(mouse,829,433,50,68)
    end
    local mw=341
    local mh=mw*163/292
    local rowY=my-mh+mw*98.5/292
    if menu then
        at("menu",mx,my-mh,mw,mh)
        if hovering then
            at("selected",mx+6*mw/292,my-77*mw/292,mw*280/292,mw*25/292)
            at("tip",557,6,392,179)
        end
    elseif bMenu then
        at("bMenu",mx+36*k,my-111,292,111)
    elseif wheel then
        local w=413
        local top=24
        local x=946-w
        at(rank==4 and "top" or "up",x,top,w,w*(rank==4 and 310 or 276)/680)
        if t>=38.04 and rank~=4 then
            at(rank==2 and "down" or "mid",x+w*12/680,top+w*55/680,w*648/680,w*69/680)
        end
    end
    -- Point out the star and the suggested rank without covering the labels.
    local function circle(start,stop,x,y,w)
        if within(start,stop) then
            sprite(t<start+.077 and "circle0" or "circle1",x,y,w,w*.91,1-ease(stop-.16,stop))
        end
    end
    circle(7.51,9.37,mx+21,my-mh+54,41)
    circle(11.19,12.86,mx+266,my-14,34)
    circle(16.48,17.93,vx-8.83*k,vy-8.83*k,34*k)
    circle(28.75,29.7,vx-8.83*k,vy-8.83*k,34*k)
    circle(42.34,43.9,vx-8.83*k,vy-8.83*k,34*k)
    circle(44.26,45.59,mx+21,my-mh+54,41)
    -- Move the pointer to a target before a click. The selected rank is
    -- on the third row, between the estimate and the mana column.
    local px,py=vx+8,vy+10
    if t<4.34 then
        local p=ease(0,.57)
        px=342-144*p+ease(1,1.52)*58
        py=413-73*p+ease(1,1.52)*74
    elseif t<5.23 then
        local u=ease(4.34,5.23)
        px=256+(px-256)*u
        py=414+(py-414)*u
    elseif menu then
        local u=t<once and ease(9.71,10.26) or t>44 and 0 or ease(26.81,27.28)
        px=px+(mx+212-px)*u
        py=py+(rowY-py)*u
    elseif within(once,25.48) or within(28.58,35.78) then
        local start=t<25.48 and once or 28.58
        local p=ease(start,start+.52)
        local go=start==once and ease(24.8,25.36) or ease(35.01,35.78)
        px=(mx+212)*(1-p)+p*(752+(vx+8-752)*go)
        py=rowY*(1-p)+p*(327+(vy+10-327)*go)
    elseif t>45.95 then px=px+36*k*switch end
    if queue<5 then
        if right or left then sprite("pulse",px,py,48,48) end
        at("cursor",px-3,py-3,25,32)
    end
else
    sprite("sky",480,150,960,300,.55)
    at("pine",771,226,152,197)
    at("pine",-13,275,110,142)
    sprite("ground",212,414,210,18)
    gary(213,410,.56,true,true)
    local pop=beat(49.14,.43)
    sprite("brand",480,111,106+11*pop,106+11*pop)
    sprite("word",480,214,520,86)
    sprite("shade",511,334,378,54)
    caption("tag",511,333,22,358,"bcffe1")
end

if subtitlesEnabled~=false then
    local line
    if within(0,1.13) then line="c1"
    elseif within(1.16,3.6) then line="c2"
    elseif within(3.6,4.93) then line="c3"
    elseif within(5,7.25) then line="c4"
    elseif within(7.25,9.78) then line="c5"
    elseif within(9.78,12.91) then line="c6"
    elseif within(12.96,15.05) then line="c7"
    elseif within(15.05,16.41) then line="c8"
    elseif within(16.41,17.97) then line="c9"
    elseif within(18,20.37) then line="c10"
    elseif within(22.13,24.03) then line="c11"
    elseif within(24.04,26.47) then line="c12"
    elseif within(26.47,29.43) then line="c13"
    elseif within(29.5,31.11) then line="c14"
    elseif within(31.12,32.29) then line="c15"
    elseif within(32.31,33.46) then line="c16"
    elseif within(33.46,36.4) then line="c17"
    elseif within(36.4,37.73) then line="c18"
    elseif within(37.73,38.88) then line="c19"
    elseif within(38.88,40.9) then line="c20"
    elseif within(40.9,43.16) then line="c21"
    elseif within(43.16,45.94) then line="c22"
    elseif within(46.12,47.86) then line="c23"
    elseif within(48.51,51.98) then line="c24"
    end
    sprite("shade",480,516,960,48,.97)
    if line then
        local isGary=line=="c1" or line=="c10" or line=="c23"
        caption(line,480,516,20,891,isGary and "ffdc78" or "fffef2")
    end
end
