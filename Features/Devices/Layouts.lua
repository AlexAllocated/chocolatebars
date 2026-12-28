local _, H = ...
local L=H.L or function(source) return source end -- Offline artwork tools load this file directly.
H.layouts = {}
H.deviceArtFiles = {ansi="TypingKeysFull", left="TypingKeysLeft", tartarus="Sampler"}
H.layoutOrder = {"ansi", "left", "right", "tartarus", "tartarusPro", "tartarusV2Pro"}
H.tartarusModels = {V2="Tartarus V2", Pro="Tartarus Pro"}
function H.deviceName(layout)
    return layout.model or layout.family=="tartarus" and H.tartarusModels[H.db.tartarusModel] or layout.name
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
-- Each hand starts with five columns. The wider right hand shares the
-- full keyboard's outer keys, including the shorter third and fourth rows.
local function keyboardLayout(rowsByKey,name,side,extended)
    local first=side=="right" and 6 or 1
    local moldPitch=side and 5 or 10
    local pitch=moldPitch+(extended and 2 or 0)
    local keys, rows, minX, maxX = {}, {}, math.huge, 0
    local padding = 0.2
    local sleeveWidth = 0.48
    for row, line in ipairs(rowsByKey) do
        local bounds={}; rows[row]=bounds
        local col=0
        for label in line:gmatch("[^\128-\191][\128-\191]*") do
            col=col+1
            if col>=first and col<first+pitch then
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
    -- A twelve-column end keeps the same stagger at the snap joint. The
    -- three unoccupied positions on the lower rows are solid chocolate.
    if extended then maxX=minX+pitch+stagger-gap end
    return {name=name, artID=side and "left" or "ansi", family="keyboard", keys=keys, rows=rows,
        extended=extended,moldPitch=moldPitch,seam=seam,bottomStagger=stagger,dockPitch=pitch,wrapWidth=pitch+2*seam+stagger,
        width=maxX-minX+2*padding+sleeveWidth, height=#offsets-gap+2*padding}
end
local keyboardLayouts={}
for preset,rows in pairs(arrangements) do
    local full=preset=="QWERTY" and L("Full ANSI keyboard") or L("Full keyboard")
    local right=L("Right-hand keyboard")
    keyboardLayouts[preset]={
        ansi=keyboardLayout(rows,full),
        left=keyboardLayout(rows,L("Left-hand keyboard"),"left"),
        right=keyboardLayout(rows,right,"right"),
        wide=keyboardLayout(rows,full,nil,true),
        wideRight=keyboardLayout(rows,right,"right",true),
    }
end

-- Keep the source sheet independent of the two optional runtime widths.
H.keyboardMold=keyboardLayouts.QWERTY.ansi
function H.useKeyboardLayout(preset,views)
    if not keyboardLayouts[preset] then preset="QWERTY" end
    local shapes=keyboardLayouts[preset]
    local groups=views or H.db and H.db.views or {}
    local full=groups.ansi and groups.ansi.extendedKeys==true
    local right=groups.right and groups.right.extendedKeys==true
    H.layouts.ansi=full and shapes.wide or shapes.ansi
    H.layouts.right=right and shapes.wideRight or shapes.right
    H.layouts.left=shapes.left
    -- Bindings and the mapping picker share one keyboard bank. Enabling
    -- only the right hand must also admit its five keys to that bank.
    if H.familyLayouts then H.familyLayouts.keyboard=(full or right) and shapes.wide or shapes.ansi end
    return preset
end
H.useKeyboardLayout("QWERTY")

function H.outerKeyLabel(id)
    if id~="ansi" and id~="right" then return end
    local shapes=keyboardLayouts[H.db.keyboardLayout]
    local extra={}
    for _,key in ipairs(shapes.wide.keys) do
        if not shapes.ansi.byID[key.id] then extra[#extra+1]=key.label end
    end
    return H.F("Extra keys  {1}",table.concat(extra,"  "))
end

-- Each refill owns the finger keys. A single independent thumb bar
-- uses the same physical IDs in the editor, bindings and all mapping scopes.
do
    -- Physical signals from the downloadable, model-specific Synapse profiles.
    local profileRows="12345QWERTASDFGZXCV"

    local function keypad(fingerWidth,thumbWidth,height)
        local thumbDirections={N="UP",E="RIGHT",S="DOWN",W="LEFT"}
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
        local function layout(name,keys,width,offset)
            return {name=name,family="tartarus",keys=keys,width=width,height=height,
                wrapWidth=width,dockPitch=width,atlasOffset=offset,atlasWidth=fingerWidth+thumbWidth}
        end
        local device=layout("Tartarus V2 / Pro",pad,fingerWidth+thumbWidth,0)
        device.refill=layout(L("Refill pack"),fingers,fingerWidth,0)
        device.thumbBar=layout(L("Thumb bar"),thumb,thumbWidth,fingerWidth)
        device.thumbBar.isThumb=true
        -- The finger section needs a finished end when the thumb is absent.
        device.refill.isRefill=true
        device.refill.thumbBar=device.thumbBar
        local function stick(cx,cy,radius,extent,faceRadius,span)
            local compass={N=L("N"),NE=L("NE"),E=L("E"),SE=L("SE"),S=L("S"),SW=L("SW"),W=L("W"),NW=L("NW")}
            for i,dir in ipairs({"N","NE","E","SE","S","SW","W","NW"}) do
                local angle=(i-1)*math.pi/4
                local pair=#dir==2 and {"PAD"..dir:sub(1,1),"PAD"..dir:sub(2)} or nil
                local options={pair=pair,profileInput=thumbDirections[dir]}
                if faceRadius then
                    -- The wedge centers sit closer to the hub than the square hit targets.
                    local shift=faceRadius-radius
                    options.sector={index=i-1,span=span,x=shift*math.sin(angle),y=shift*math.cos(angle)}
                end
                piece(thumb,"PAD"..dir,compass[dir],cx+radius*math.sin(angle)-extent/2,
                    cy-radius*math.cos(angle)-extent/2,extent+gap,extent+gap,options)
            end
        end
        return device,piece,stick
    end

    local fingerWidth,thumbWidth,height=6.48,2.68,4.63
    local classic,piece,stick=keypad(fingerWidth,thumbWidth,height)
    local fingers,thumb,pad=classic.refill.keys,classic.thumbBar.keys,classic.keys
    for n=1,19 do
        piece(fingers,"K"..n,("%02d"):format(n),.18+(n-1)%5,.12+math.floor((n-1)/5),1,1,
            {profileInput=profileRows:sub(n,n),replaceMovement=true})
    end
    -- Physical rows select the same Neapolitan band as the tablet mold.
    for i,zone in ipairs({{"WU",L("Up"),"F6"},{"WC",L("Click"),"F7"},{"WD",L("Down"),"F8"}}) do
        piece(fingers,zone[1],zone[2],5.30,.52+(i-1)*1.27,1,1,{profileInput=zone[3],row=i==3 and 4 or i})
    end
    piece(thumb,"THUMB",L("Thumb"),.55,.20,1.66,.72,{profileInput="B",row=1})
    stick(1.34,2.21,.84,.54,.776,1.25*1.255/1.418)
    piece(thumb,"K20","20",.49,3.55,1.77,.78,{profileInput="L"})
    classic.artID,classic.refill.artID,classic.thumbBar.artID="tartarus","tartarus","tartarus"
    H.layouts.tartarus=classic
    H.refill=classic.refill
    H.thumbBar=classic.thumbBar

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
    local function compact(source,keys)
        local result={}
        for field,value in pairs(source) do result[field]=value end
        result.keys=keys
        result.width=source.width-removed
        result.wrapWidth,result.dockPitch=result.width,result.width
        return result
    end
    H.compactTartarus=compact(classic,compactPad)
    H.compactTartarus.refill=compact(H.refill,compactFingers)
    H.compactTartarus.refill.atlasCut,H.compactTartarus.refill.atlasSkip=wheelStart,removed
    classic.compact=H.compactTartarus
    -- The V2 and Pro share input IDs and artwork. Distinct layout identities
    -- keep bar ownership, Edit Mode placements and device transitions separate.
    local function proLayout(source)
        local result={}
        for field,value in pairs(source) do result[field]=value end
        result.name=H.tartarusModels.Pro
        return result
    end
    H.layouts.tartarusPro=proLayout(classic)
    H.layouts.tartarusPro.compact=proLayout(classic.compact)

    -- V2 Pro has a separate mapping bank. In particular, 20 is now a finger
    -- key. Widths are measured in normal key pitches, including the gutter.
    local pro,place,thumbstick=keypad(7.04,4.15,5.26)
    pro.name,pro.model,pro.bank="Tartarus V2 Pro","Tartarus V2 Pro","tartarusV2Pro"
    H.layouts.tartarusV2Pro=pro
    for _,layout in ipairs({pro,pro.refill,pro.thumbBar}) do
        layout.artID="tartarus"
        layout.hardware="SamplerV2Pro"
    end
    -- Legacy dies for the offline sampler artwork in scripts/tartarus_v2_pro.py.
    H.v2ProMolds={
        Chocolate="plain",DarkChocolate="plain",Caramel="plain",
        ChocolateCherry="inlay",ChocolateOrange="inlay",PeanutButter="inlay",PeanutCups="inlay",
        Pistachio="inlay",Pretzel="inlay",Macadamia="inlay",Espresso="inlay",
        Coconut="inlay",BirthdayCake="inlay",PeppermintBark="inlay",
        Honeycomb="inlay",Ube="inlay",Brownie="inlay",
    }
    local rows={
        {"1","2","3","4","5","6"},
        {"Q","W","E","R","T","Y"},
        {"A","S","D","F","G","H"},
        {"Z","X","C","V","B"},
        {"F6","F7","F8","F9"},
    }
    local number=0
    for row,inputs in ipairs(rows) do
        local x=.18
        for column,input in ipairs(inputs) do
            number=number+1
            local cut=number==23 and "Shoulder" or number==27 and "Slope" or nil
            local width=column==1 and 1.75 or cut and 2 or 1
            place(pro.refill.keys,"K"..number,tostring(number),x,.16+row-1,width,1,
                {row=row,profileInput=input,replaceMovement=true,cut=cut})
            x=x+width
        end
    end
    local side=pro.thumbBar.keys
    place(side,"K28","28",.16,.37,1.51,1.06,{profileInput="F10",row=1})
    place(side,"K29","29",.14,1.96,.94,1,{profileInput="F11",row=3})
    place(side,"K30","30",.24,3.46,.94,1,{profileInput="F12"})
    local cx,cy=2.595,2.64
    place(side,"K31","31",cx-.41,cy-.41,.82+gap,.82+gap,{profileInput="L"})
    thumbstick(cx,cy,1.045,.635,.871,1.25)

    -- Decorative end pieces extend outside the control grid. Snaps meet at its fixed pitch.
    H.samplerCuff=.98
    H.samplerInset={.14,.11}
    H.refillOverhang=.25 -- Includes the projected side wall and its clear margin.
    H.samplerLeftJoin=.215 -- Inside the free bevel, before the first playable cap.
    -- Depth of the colored sleeve, measured inward from its outer edge.
    -- The final decorative square is under the broad fold. Keep the foil
    -- inside even the thumb bar's .075-unit gutter at its deepest point.
    function H.samplerFoldDepth(right,y)
        local t=right and 1-y or y
        local blend=math.min(1,math.max(0,(t-.12)/.55))
        blend=blend*blend*(3-2*blend)
        local narrow=.40*H.samplerCuff
        local wide=H.samplerCuff+.052
        local grain=(.034*math.sin(57*t)+.018*math.sin(181*t))*(1-.78*blend)
        return narrow+(wide-narrow)*blend+grain
    end
end
H.familyLayouts = {keyboard=H.layouts.ansi, tartarus=H.layouts.tartarus, tartarusV2Pro=H.layouts.tartarusV2Pro}
local function indexKeys(layout)
    layout.byID = {}
    for _, k in ipairs(layout.keys) do layout.byID[k.id] = k end
end
H.keyboardKeyIDs={}
for _,preset in pairs(keyboardLayouts) do
    for _,key in ipairs(preset.wide.keys) do H.keyboardKeyIDs[key.id]=true end
    for _,layout in pairs(preset) do indexKeys(layout) end
end
indexKeys(H.layouts.tartarus)
indexKeys(H.compactTartarus)
H.layouts.tartarusPro.byID=H.layouts.tartarus.byID
H.layouts.tartarusPro.compact.byID=H.compactTartarus.byID
indexKeys(H.layouts.tartarusV2Pro)
