local _, H = ...
H.layouts = {}
H.layoutOrder = {"tartarus", "ansi", "left", "right"}
local keyboard = {}
local gap = 0.065

local function key(list, id, label, x, y, w, h, options)
    local k = options or {}
    k.id, k.label, k.x, k.y = id, label, x, y
    k.w, k.h = w - gap, h - gap
    list[#list + 1] = k
    return k
end

-- The split follows touch-typing hands. The spacebar is shared.
local function row(y, x, entries, split, height)
    for index, entry in ipairs(entries) do
        local id, label, width, role = unpack(entry)
        width = width or 1
        key(keyboard, id, label or id, x, y, width, height or 1, {
            side = index <= split and "left" or "right", role = role,
        })
        x = x + width
    end
end
local function letters(line)
    local result = {}
    for c in line:gmatch(".") do result[#result + 1] = {c} end
    return result
end
local function append(to, extra)
    for _, v in ipairs(extra) do to[#to + 1] = v end
    return to
end

row(0, 0, {{"ESCAPE","Esc"}}, 1)
for group = 0, 2 do
    local entries = {}
    for i = 1, 4 do entries[i] = {"F" .. (group * 4 + i)} end
    row(0, 2 + group * 4.5, entries, group == 0 and 4 or (group == 1 and 2 or 0))
end
row(0, 15.35, {{"PRINTSCREEN","PrtSc"},{"SCROLLLOCK","ScrLk"},{"PAUSE","Pause"}}, 0)
row(1.35, 0, append({{"GRAVE","`"}},append(letters("1234567890"),{{"MINUS","-"},{"EQUALS","="},{"BACKSPACE","Backspace",2}})), 6)
row(2.35, 0, append({{"TAB","Tab",1.5}},append(letters("QWERTYUIOP"),{{"LBRACKET","["},{"RBRACKET","]"},{"BACKSLASH","\\",1.5}})), 6)
row(3.35, 0, append({{"CAPSLOCK","Caps",1.75}},append(letters("ASDFGHJKL"),{{"SEMICOLON",";"},{"QUOTE","'"},{"ENTER","Enter",2.25}})), 6)
row(4.35, 0, append({{"LSHIFT","Shift",2.25,"SHIFT"}},append(letters("ZXCVBNM"),{{"COMMA",","},{"PERIOD","."},{"SLASH","/"},{"RSHIFT","Shift",2.75,"SHIFT"}})), 6)
row(5.35, 0, {{"LCTRL","Ctrl",1.25,"CTRL"},{"LWIN","Win",1.25},{"LALT","Alt",1.25,"ALT"},{"SPACE","Space",6.25},
    {"RALT","Alt",1.25,"ALT"},{"RWIN","Win",1.25},{"MENU","Menu",1.25},{"RCTRL","Ctrl",1.25,"CTRL"}}, 3)
row(1.35,15.35,{{"INSERT","Ins"},{"HOME","Home"},{"PAGEUP","PgUp"}},0)
row(2.35,15.35,{{"DELETE","Del"},{"END","End"},{"PAGEDOWN","PgDn"}},0)
row(4.35,16.35,{{"UP","Up"}},0)
row(5.35,15.35,{{"LEFT","Left"},{"DOWN","Down"},{"RIGHT","Right"}},0)
row(1.35,18.7,{{"NUMLOCK","Num"},{"NUMPADDIVIDE","/"},{"NUMPADMULTIPLY","*"},{"NUMPADMINUS","-"}},0)
for i, digits in ipairs({"789","456","123"}) do
    local entries = {}
    for d in digits:gmatch(".") do entries[#entries + 1] = {"NUMPAD"..d,d} end
    row(i+1.35,18.7,entries,0)
end
row(2.35,21.7,{{"NUMPADPLUS","+"}},0,2)
row(4.35,21.7,{{"NUMPADENTER","Enter"}},0,2)
row(5.35,18.7,{{"NUMPAD0","0",2},{"NUMPADDECIMAL","."}},0)

local function keyboardLayout(id, name, side)
    local keys, minX, maxX = {}, math.huge, 0
    for _, source in ipairs(keyboard) do
        if not side or side == source.side or source.id == "SPACE" then
            local k = {}
            for field, value in pairs(source) do k[field] = value end
            if side and k.id == "SPACE" then
                if side == "left" then k.w = 3.35 - gap else k.x, k.w = 7.1, 2.9-gap end
            end
            minX, maxX = math.min(minX,k.x), math.max(maxX,k.x+k.w)
            keys[#keys+1] = k
        end
    end
    for _, k in ipairs(keys) do k.x = k.x - minX + 0.2; k.y = k.y + 0.2 end
    H.layouts[id] = {name=name, family="keyboard", keys=keys, width=maxX-minX+0.4, height=6.75}
end
keyboardLayout("ansi","Full ANSI keyboard")
keyboardLayout("left","Left-hand keyboard","left")
keyboardLayout("right","Right-hand keyboard","right")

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
H.layouts.tartarus = {name="Tartarus V2",family="tartarus",keys=pad,width=8.15,height=6.64,palmHeight=2.28}
for _, layout in pairs(H.layouts) do
    layout.byID = {}
    for _, k in ipairs(layout.keys) do layout.byID[k.id] = k end
end
