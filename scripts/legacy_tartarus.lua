-- Geometry for the archived hardware-shaped TGA source art.
local _,H=...
-- These tools only render the archived hardware molds.
H.layouts.tartarusV2Pro,H.layouts.tartarusPro=nil,nil
H.layoutOrder={"ansi","left","right","tartarus"}
local gap = 0.065

local function key(list, id, label, x, y, w, h, options)
    local k = options or {}
    k.id, k.label, k.x, k.y = id, label, x, y
    k.w, k.h = w - gap, h - gap
    list[#list + 1] = k
    return k
end

-- Numbered finger pieces, three wheel bites and the right-hand thumb cluster.
do
    local pad = {}
    local columnDrop = {0.55, 0.26, 0.14, 0.05, 0}
    for n = 1, 19 do
        local r, c = math.floor((n-1)/5), (n-1)%5+1
        local x, y = 0.46+(c-1)*1.04+r*(5-c)*0.026, 0.37+r*1.01+columnDrop[c]
        key(pad,"K"..n,("%02d"):format(n),x,y,1,0.97)
    end
    -- Three clickable zones along the wheel occupying the twentieth grid position.
    for i, data in ipairs({{"WU","Up"},{"WC","Mid"},{"WD","Dn"}}) do
        key(pad,data[1],data[2],4.65,3.45+(i-1)*0.44,1.02,0.44)
    end
    key(pad,"THUMB","Thumb",5.87,2.37,1.28,0.76)
    -- The eight bites sit on one ring around an unbindable chocolate pip.
    local compass = {"N","NE","E","SE","S","SW","W","NW"}
    local hitSize,radius=.54,.79
    for i,dir in ipairs(compass) do
        local angle=(i-1)*math.pi/4
        local x=6.775+radius*math.sin(angle)-hitSize/2
        local y=4.202-radius*math.cos(angle)-hitSize/2
        local pair=#dir==2 and {"PAD"..dir:sub(1,1),"PAD"..dir:sub(2)} or nil
        key(pad,"PAD"..dir,dir,x,y,hitSize+gap,hitSize+gap,pair and {pair=pair} or nil)
    end
    key(pad,"K20","20",5.88,5.36,1.73,0.94)
    H.layouts.tartarus = {name="Tartarus V2",family="tartarus",keys=pad,dockPitch=8.15,width=8.15,wrapWidth=9.25,height=6.64}
end
