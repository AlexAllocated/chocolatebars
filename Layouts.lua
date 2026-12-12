local _, H = ...
H.layouts = {}
H.deviceArtFiles = {ansi="TypingKeysFull", left="TypingKeysLeft", right="TypingKeysRight", tartarus="Sampler"}
H.layoutOrder = {"ansi", "left", "right", "tartarus"}
H.tartarusModels = {V2="Tartarus V2", Pro="Tartarus Pro"}
function H.deviceName(layout)
    return layout.family=="tartarus" and H.tartarusModels[H.db.tartarusModel] or layout.name
end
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
    local keys, rows, minX, maxX = {}, {}, math.huge, 0
    local padding = 0.2
    local sleeveWidth = 0.48
    for row, line in ipairs(typingRows) do
        local bounds={}; rows[row]=bounds
        local labels=side and line.keys or (line.keys..line.punctuation)
        for col = 1, #labels do
            local hand = col <= 5 and "left" or "right"
            if not side or hand == side then
                local label = labels:sub(col, col)
                local x = line.offset + col - 1
                local k = key(keys, label, label, x, padding + row - 1, 1, 1)
                bounds.first,bounds.last=bounds.first or k,k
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
    H.layouts[id] = {name=name, family="keyboard", keys=keys, rows=rows,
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

-- Each refill owns finger keys and the wheel. A single independent thumb pack
-- uses the same physical IDs in the editor, bindings and all mapping scopes.
do
    -- Physical signals from the downloadable, model-specific Synapse profiles.
    local profileRows="12345QWERTASDFGZXCV"
    local thumbDirections={N="UP",E="RIGHT",S="DOWN",W="LEFT"}
    local fingerWidth,thumbWidth,height=6.48,2.68,4.63
    local pad,fingers,thumb={},{},{}
    local function piece(list,id,label,x,y,w,h,options)
        local k=key(list,id,label,x,y,w,h,options)
        local offset=list==thumb and fingerWidth or 0
        k.fixedThumb=list==thumb
        local combined={}
        for field,value in pairs(k) do combined[field]=value end
        combined.x=x+offset
        k.atlasX=combined.x
        pad[#pad+1]=combined
    end
    for n=1,19 do
        piece(fingers,"K"..n,("%02d"):format(n),.18+(n-1)%5,.12+math.floor((n-1)/5),1,1,
            {profileInput=profileRows:sub(n,n),replaceMovement=true})
    end
    for i,zone in ipairs({{"WU","Up","F6"},{"WC","Click","F7"},{"WD","Down","F8"}}) do
        piece(fingers,zone[1],zone[2],5.30,.52+(i-1)*1.27,1,1,{profileInput=zone[3]})
    end
    piece(thumb,"THUMB","Thumb",.55,.20,1.66,.72,{profileInput="B"})
    for i,dir in ipairs({"N","NE","E","SE","S","SW","W","NW"}) do
        local angle=(i-1)*math.pi/4
        local pair=#dir==2 and {"PAD"..dir:sub(1,1),"PAD"..dir:sub(2)} or nil
        piece(thumb,"PAD"..dir,dir,1.34+.84*math.sin(angle)-.27,
            2.21-.84*math.cos(angle)-.27,.605,.605,{pair=pair,profileInput=thumbDirections[dir]})
    end
    piece(thumb,"K20","20",.49,3.55,1.77,.78,{profileInput="L"})
    local function layout(name,keys,width,offset)
        return {name=name,family="tartarus",keys=keys,width=width,height=height,
            wrapWidth=width,dockPitch=width,atlasOffset=offset}
    end
    H.layouts.tartarus=layout("Tartarus V2 / Pro",pad,fingerWidth+thumbWidth,0)
    H.refill=layout("Refill pack",fingers,fingerWidth,0)
    H.layouts.tartarus.refill=H.refill

    -- Splice the outer molded rim back onto the fifth column, skipping the
    -- wheel channel in the atlas. Thumb UVs stay at their original location.
    local wheelStart,wheelEnd=5.16,6.34
    local removed=wheelEnd-wheelStart
    local compactFingers,compactPad={},{}
    for i,k in ipairs(pad) do
        if k.fixedThumb then
            local shifted={}
            for field,value in pairs(k) do shifted[field]=value end
            shifted.x=k.x-removed
            compactPad[#compactPad+1]=shifted
        elseif k.id~="WU" and k.id~="WC" and k.id~="WD" then
            compactFingers[#compactFingers+1]=fingers[i]
            compactPad[#compactPad+1]=k
        end
    end
    H.compactTartarus=layout(H.layouts.tartarus.name,compactPad,fingerWidth-removed+thumbWidth,0)
    local compactRefill=layout(H.refill.name,compactFingers,fingerWidth-removed,0)
    compactRefill.atlasCut,compactRefill.atlasSkip=wheelStart,removed
    H.compactTartarus.refill=compactRefill
    -- Decorative end pieces extend outside the control grid. Snaps meet at its fixed pitch.
    H.samplerCuff=.98
    H.samplerInset={.14,.11}
    -- Depth of the colored sleeve, measured inward from its outer edge.
    -- The final decorative square is under the broad fold. Keep the foil
    -- inside even the thumb pack's .075-unit gutter at its deepest point.
    function H.samplerFoldDepth(right,y)
        local t=right and 1-y or y
        local blend=math.min(1,math.max(0,(t-.12)/.55))
        blend=blend*blend*(3-2*blend)
        local narrow=.40*H.samplerCuff
        local wide=H.samplerCuff+.052
        local grain=(.034*math.sin(57*t)+.018*math.sin(181*t))*(1-.78*blend)
        return narrow+(wide-narrow)*blend+grain
    end
    H.thumbPack=layout("Thumb",thumb,thumbWidth,fingerWidth)
end
H.familyLayouts = {keyboard=H.layouts.ansi, tartarus=H.layouts.tartarus}
local function indexKeys(layout)
    layout.byID = {}
    for _, k in ipairs(layout.keys) do layout.byID[k.id] = k end
end
for _,layout in pairs(H.layouts) do indexKeys(layout) end
indexKeys(H.compactTartarus)
