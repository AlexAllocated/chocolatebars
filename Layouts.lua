local _, H = ...
H.layouts = {}
H.layoutOrder = {"tartarus", "ansi", "left", "right"}
local gap = 0.065

local function key(list, id, label, x, y, w, h, options)
    local k = options or {}
    k.id, k.label, k.x, k.y = id, label, x, y
    k.w, k.h = w - gap, h - gap
    list[#list + 1] = k
    return k
end

-- Keep the number row and ANSI letter stagger in all three keyboard views.
local typingRows = {
    {keys="1234567890", punctuation="-=", offset=0},
    {keys="QWERTYUIOP", punctuation="[]", offset=0.5},
    {keys="ASDFGHJKL", punctuation=";'", offset=0.75},
    {keys="ZXCVBNM",    punctuation=",./", offset=1.25},
}

local function keyboardLayout(id, name, side, paddingColumns)
    local keys, minX, maxX = {}, math.huge, 0
    local padding = 0.2
    local sleeveWidth = 0.48
    for row, line in ipairs(typingRows) do
        local labels=side and line.keys or (line.keys..line.punctuation)
        for col = 1, #labels do
            local hand = col <= 5 and "left" or "right"
            if not side or hand == side then
                local label = labels:sub(col, col)
                local x = line.offset + col - 1
                local k = key(keys, label, label, x, padding + row - 1, 1, 1)
                minX, maxX = math.min(minX, x), math.max(maxX, x + k.w)
            end
        end
    end
    for _, k in ipairs(keys) do k.x = k.x - minX + padding + sleeveWidth end
    local seam=keys[1].x-gap/2 -- Halfway through the gutter between neighboring caps.
    local stagger=typingRows[#typingRows].offset
    local pitch=side and 5 or #typingRows[1].keys+#typingRows[1].punctuation
    -- The right-hand cuff follows the shorter rows down to M. The exposed
    -- docking seam still spans five columns so neighboring bars interlock.
    local bottomWrapInset=side=="right" and #typingRows[1].keys-#typingRows[#typingRows].keys or 0
    H.layouts[id] = {name=name, family="keyboard", keys=keys,
        seam=seam,bottomStagger=stagger,bottomWrapInset=bottomWrapInset,
        dockPitch=pitch,wrapWidth=pitch+2*seam+paddingColumns,
        width=maxX-minX+2*padding+sleeveWidth, height=#typingRows-gap+2*padding}
end
keyboardLayout("ansi","Full ANSI keyboard",nil,1)
-- Every left-hand row has five keys. Opposite row insets add to the bottom
-- row's stagger, placing their outermost key edges equally far from the two sleeves.
keyboardLayout("left","Left-hand keyboard","left",typingRows[#typingRows].offset)
keyboardLayout("right","Right-hand keyboard","right",typingRows[#typingRows].offset)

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
H.familyLayouts = {keyboard=H.layouts.ansi, tartarus=H.layouts.tartarus}
for _, layout in pairs(H.layouts) do
    layout.byID = {}
    for _, k in ipairs(layout.keys) do layout.byID[k.id] = k end
end
