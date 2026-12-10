local _, H = ...

-- Offline layout for keypad development. The release TOC loads only the keyboards.
function H.registerTartarus(key)
    local pad = {}
    local columnDrop = {0.55, 0.26, 0.14, 0.05, 0}
    for n = 1, 19 do
        local r, c = math.floor((n-1)/5), (n-1)%5+1
        local x, y = 0.46+(c-1)*1.04+r*(5-c)*0.026, 0.37+r*1.01+columnDrop[c]
        key(pad,"K"..n,("%02d"):format(n),x,y,1,0.97)
    end
    -- Three clickable zones along the wheel occupying the twentieth grid position.
    for i, data in ipairs({{"WU","Wh+"},{"WC","Mid"},{"WD","Wh-"}}) do
        key(pad,data[1],data[2],4.65,3.45+(i-1)*0.44,1.02,0.44)
    end
    key(pad,"THUMB","Thumb",5.87,2.37,1.28,0.76)
    local compass = {{"NW",0,0,"N","W"},{"N",1,0},{"NE",2,0,"N","E"},
        {"W",0,1},{"E",2,1},{"SW",0,2,"S","W"},{"S",1,2},{"SE",2,2,"S","E"}}
    for _, dir in ipairs(compass) do
        key(pad,"PAD"..dir[1],dir[1],5.86+dir[2]*0.63,3.29+dir[3]*0.63,0.63,0.63,
            dir[4] and {pair={"PAD"..dir[4],"PAD"..dir[5]}} or nil)
    end
    key(pad,"K20","20",5.88,5.36,1.73,0.94)
    H.layouts.tartarus = {name="Tartarus V2",family="tartarus",keys=pad,dockPitch=8.15,width=8.15,wrapWidth=9.25,height=6.64,palmHeight=2.28}
    table.insert(H.layoutOrder,1,"tartarus")
end
