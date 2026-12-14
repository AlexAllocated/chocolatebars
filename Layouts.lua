local _, H = ...
local L=H.L or function(source) return source end -- Offline artwork tools load this file directly.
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

-- IDs are the WoW input names. Switching arrangements moves the same
-- logical key and its mappings to a different place on the keyboard.
local arrangements = {
    QWERTY={"1234567890-=", "QWERTYUIOP[]", "ASDFGHJKL;'", "ZXCVBNM,./"},
    AZERTY={"1234567890)=", "AZERTYUIOP^$", "QSDFGHJKLMÙ", "WXCVBN,;:!"},
    QWERTZ={"1234567890ß´", "QWERTZUIOPÜ+", "ASDFGHJKLÖÄ", "YXCVBNM,.-"},
    Dvorak={"1234567890[]", "',.PYFGCRL/=", "AOEUIDHTNS-", ";QJKXBMWVZ"},
    Colemak={"1234567890-=", "QWFPGJLUY;[]", "ARSTDHNEIO'", "ZXCVBKM,./"},
}
local offsets={0,.5,.75,1.25}
local qwertyHandEnd={10,10,9,7}
local function keyboardLayout(rowsByKey,name,side,paddingColumns,wideRight)
    local keys, rows, minX, maxX = {}, {}, math.huge, 0
    local padding = 0.2
    local sleeveWidth = 0.48
    for row, line in ipairs(rowsByKey) do
        local bounds={}; rows[row]=bounds
        local col=0
        local lastColumn=wideRight and 10 or qwertyHandEnd[row]
        for label in line:gmatch("[^\128-\191][\128-\191]*") do
            col=col+1
            if not side or (side=="left" and col<=5) or (side=="right" and col>5 and col<=lastColumn) then
                local x = offsets[row] + col - 1
                local k = key(keys, label, label, x, padding + row - 1, 1, 1, {row=row})
                bounds.first,bounds.last=bounds.first or k,k
                minX, maxX = math.min(minX, x), math.max(maxX, x + k.w)
            end
        end
    end
    for _, k in ipairs(keys) do k.x = k.x - minX + padding + sleeveWidth end
    local seam=keys[1].x-gap/2 -- Halfway through the gutter between neighboring caps.
    local stagger=offsets[#offsets]
    local pitch=side and 5 or 12
    -- The full layout uses the right margin for punctuation. Both hands leave
    -- enough chocolate beyond their staggered keys for the opposite foil edge.
    return {name=name, artID=wideRight and "left" or side or "ansi", family="keyboard", keys=keys, rows=rows,
        seam=seam,bottomStagger=stagger,dockPitch=pitch,wrapWidth=pitch+2*seam+paddingColumns,
        width=maxX-minX+2*padding+sleeveWidth, height=#offsets-gap+2*padding}
end
local keyboardLayouts={}
for preset,rows in pairs(arrangements) do
    local wideRight=preset~="QWERTY"
    keyboardLayouts[preset]={
        ansi=keyboardLayout(rows,preset=="QWERTY" and L("Full ANSI keyboard") or L("Full keyboard"),nil,1),
        left=keyboardLayout(rows,L("Left-hand keyboard"),"left",1.25),
        right=keyboardLayout(rows,L("Right-hand keyboard"),"right",wideRight and 1.25 or 1.10,wideRight),
    }
end
function H.useKeyboardLayout(preset)
    if not keyboardLayouts[preset] then preset="QWERTY" end
    for id,layout in pairs(keyboardLayouts[preset]) do H.layouts[id]=layout end
    if H.familyLayouts then H.familyLayouts.keyboard=H.layouts.ansi end
    return preset
end
H.useKeyboardLayout("QWERTY")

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
    for i,zone in ipairs({{"WU",L("Up"),"F6"},{"WC",L("Click"),"F7"},{"WD",L("Down"),"F8"}}) do
        piece(fingers,zone[1],zone[2],5.30,.52+(i-1)*1.27,1,1,{profileInput=zone[3]})
    end
    piece(thumb,"THUMB",L("Thumb"),.55,.20,1.66,.72,{profileInput="B"})
    local compass={N=L("N"),NE=L("NE"),E=L("E"),SE=L("SE"),S=L("S"),SW=L("SW"),W=L("W"),NW=L("NW")}
    for i,dir in ipairs({"N","NE","E","SE","S","SW","W","NW"}) do
        local angle=(i-1)*math.pi/4
        local pair=#dir==2 and {"PAD"..dir:sub(1,1),"PAD"..dir:sub(2)} or nil
        piece(thumb,"PAD"..dir,compass[dir],1.34+.84*math.sin(angle)-.27,
            2.21-.84*math.cos(angle)-.27,.605,.605,{pair=pair,profileInput=thumbDirections[dir]})
    end
    piece(thumb,"K20","20",.49,3.55,1.77,.78,{profileInput="L"})
    local function layout(name,keys,width,offset)
        return {name=name,family="tartarus",keys=keys,width=width,height=height,
            wrapWidth=width,dockPitch=width,atlasOffset=offset}
    end
    H.layouts.tartarus=layout("Tartarus V2 / Pro",pad,fingerWidth+thumbWidth,0)
    H.refill=layout(L("Refill pack"),fingers,fingerWidth,0)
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
    H.thumbPack=layout(L("Thumb"),thumb,thumbWidth,fingerWidth)
end
H.familyLayouts = {keyboard=H.layouts.ansi, tartarus=H.layouts.tartarus}
local function indexKeys(layout)
    layout.byID = {}
    for _, k in ipairs(layout.keys) do layout.byID[k.id] = k end
end
H.keyboardKeyIDs={}
for _,preset in pairs(keyboardLayouts) do
    for _,key in ipairs(preset.ansi.keys) do H.keyboardKeyIDs[key.id]=true end
    for _,layout in pairs(preset) do indexKeys(layout) end
end
indexKeys(H.layouts.tartarus)
indexKeys(H.compactTartarus)
