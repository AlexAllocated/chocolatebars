local _, H = ...
H.layouts = {}
H.layoutOrder = {"ansi", "left", "right"}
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
    -- The full layout uses the right margin for punctuation. Both hands leave
    -- enough chocolate beyond their staggered keys for the opposite foil edge.
    H.layouts[id] = {name=name, family="keyboard", keys=keys,
        seam=seam,bottomStagger=stagger,dockPitch=pitch,wrapWidth=pitch+2*seam+paddingColumns,
        width=maxX-minX+2*padding+sleeveWidth, height=#typingRows-gap+2*padding}
end
keyboardLayout("ansi","Full ANSI keyboard",nil,1)
-- Every left-hand row has five keys. Opposite row insets add to the bottom
-- row's stagger, placing their outermost key edges equally far from the two sleeves.
keyboardLayout("left","Left-hand keyboard","left",typingRows[#typingRows].offset)
-- With the original straight sleeve, 1.10 columns leave one key gutter
-- between the inward tip of the foil and P, the tightest of the four rows.
keyboardLayout("right","Right-hand keyboard","right",1.10)

if H.registerTartarus then H.registerTartarus(key) end
H.familyLayouts = {keyboard=H.layouts.ansi, tartarus=H.layouts.tartarus}
for _, layout in pairs(H.layouts) do
    layout.byID = {}
    for _, k in ipairs(layout.keys) do layout.byID[k.id] = k end
end
