local _, H = ...
local L=H.L
local ui = H.ui
local unit = 36
local hotkeyFace = NumberFontNormalSmallGray:GetFont()
local views = {}
local hudPeeling=false
local allTiles={}
local countdownFonts={}
local countdownSetting="countdownForCooldowns"
local function updateCooldownNumbers()
    H.refreshFlyouts()
    local hide=CVarCallbackRegistry:GetCVarValueBool(countdownSetting)~=true
    for _,tile in ipairs(allTiles) do tile.cd:SetHideCountdownNumbers(hide); tile.lockout:SetHideCountdownNumbers(hide) end
end
function H.watchCooldownNumbers()
    CVarCallbackRegistry:SetCVarCachable(countdownSetting)
    CVarCallbackRegistry:RegisterCallback(countdownSetting,updateCooldownNumbers,H)
end
local rangeTiles, assignedTiles = {}, {}
local media = ui.media
local artFiles=H.deviceArtFiles
local function texture(parent,layer,role)
    local t = parent:CreateTexture(nil,layer)
    t:SetAllPoints()
    ui.paint(t,"SetColorTexture",role)
    return t
end
local function font(parent,size,anchor,x,y)
    local t = parent:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    t:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE")
    t:SetPoint(anchor,x,y)
    ui.paint(t,"SetTextColor","hudInk")
    return t
end
function H.makeTile(parent,secure,artDeck,sampleStyle)
    local b = CreateFrame("Button",nil,parent,secure and "SecureActionButtonTemplate" or nil)
    if secure then H.initSecureButton(b) end
    -- An unpainted anchor lets every visual follow the moving deck while
    -- the secure button and its drop target stay on the fixed input plane.
    -- Preview buttons already move with their deck.
    b.artSlot=artDeck and artDeck:CreateTexture(nil,"BACKGROUND") or b
    local face = CreateFrame("Frame",nil,b)
    face:SetPoint("CENTER",b.artSlot,"CENTER")
    face:EnableMouse(false)
    b.face = face
    b.cap=face:CreateTexture(nil,"BACKGROUND")
    b.cap:SetAllPoints()
    b.rim=face:CreateTexture(nil,"BORDER")
    b.rim:SetAllPoints(b.artSlot)
    ui.paint(b.rim,"SetVertexColor","hudAccent")
    b.rim:Hide()
    b.arrow=face:CreateTexture(nil,"ARTWORK"); b.arrow:SetTexture(media.."Directions"); b.arrow:Hide()
    b.icon = face:CreateTexture(nil,"ARTWORK")
    b.icon:SetTexCoord(.07,.93,.07,.93)
    if sampleStyle then
        -- The comparison grid only paints faces. No cooldowns, input hooks,
        -- status bars, combat marks or enrollment in the live tile pool.
        b.sampleStyle,b.keyRims,b.depressed=sampleStyle,{},false
        b:EnableMouse(false)
        b.pressedCap=b:CreateTexture(nil,"BACKGROUND")
        b.pressedCap:Hide()
        b.actionMask=face:CreateMaskTexture()
        b.actionMask:SetAllPoints(b.icon)
        b.icon:AddMaskTexture(b.actionMask)
        b.arrow:AddMaskTexture(b.actionMask)
        b.legend=font(face,11,"CENTER",0,1)
        b.symbol=font(face,12,"CENTER",0,2)
        return b
    end
    for _,field in ipairs({"cd","recharge","lockout"}) do
        local cd = CreateFrame("Cooldown",nil,face,"CooldownFrameTemplate")
        cd:SetAllPoints(b.icon)
        cd:EnableMouse(false)
        cd:SetDrawEdge(true)
        if cd.SetEdgeColor then
            ui.paint(cd,"SetEdgeColor",field=="lockout" and "warningInk" or field=="recharge" and "procInk" or "queueInk")
        end
        if field=="recharge" then
            cd:SetDrawSwipe(false)
            cd:SetHideCountdownNumbers(true)
        else
            cd:SetHideCountdownNumbers(CVarCallbackRegistry:GetCVarValueBool(countdownSetting)~=true)
            ui.paint(cd,"SetSwipeColor",field=="lockout" and "lockoutSwipe" or "cooldownSwipe")
        end
        if field=="lockout" then
            cd:SetFrameLevel(b.recharge:GetFrameLevel()+1)
        end
        b[field] = cd
    end
    local legend = CreateFrame("Frame",nil,face)
    legend:SetAllPoints()
    legend:EnableMouse(false)
    legend:SetFrameLevel(b.recharge:GetFrameLevel()+2)
    b.pressedCap=b:CreateTexture(nil,"BACKGROUND")
    b.pressedCap:Hide()
    b.depressed=false
    H.watchKeyClicks(b,b)
    H.addCombatFeedback(b,legend)
    b.actionText=legend:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    b.actionText:SetFont(STANDARD_TEXT_FONT,9,"OUTLINE")
    b.actionText:SetWordWrap(false)
    b.actionText:SetPoint("BOTTOM",b.icon,"BOTTOM",0,1)
    ui.paint(b.actionText,"SetTextColor","hotkeyInk")
    local maskInks={"unusableTint","lowTint","farTint"}
    for i,mask in ipairs({"unusableMask","lowMask","farMask"}) do
        local t=face:CreateTexture(nil,"ARTWORK",nil,i)
        t:SetAllPoints(b.icon); t:SetAlpha(0)
        ui.paint(t,"SetColorTexture",maskInks[i])
        b[mask]=t
    end
    b.actionMask=face:CreateMaskTexture()
    b.actionMask:SetAllPoints(b.icon)
    for _,region in ipairs({b.icon,b.arrow,b.unusableMask,b.lowMask,b.farMask}) do
        region:AddMaskTexture(b.actionMask)
    end
    b.legend = font(legend,11,"CENTER",0,1)
    b.count = font(legend,11,"BOTTOMRIGHT",-2,2)
    b.symbol = font(legend,12,"CENTER",0,2)
    local hover=face:CreateTexture(nil,"BORDER",nil,-1)
    hover:SetAllPoints(b.artSlot); ui.paint(hover,"SetVertexColor","hudInk"); hover:SetAlpha(.8); hover:Hide()
    b.keyRims[6]=hover
    b.discovery=b.currentSpellBorder:GetParent():CreateTexture(nil,"OVERLAY")
    b.discovery:SetAllPoints(b.artSlot); b.discovery:Hide()
    ui.paint(b.discovery,"SetVertexColor","procInk")
    b:HookScript("OnEnter",function(self)
        self.justPlaced=nil
        if not self.bookMatch then self.discovery:Hide() end
    end)
    b:HookScript("OnEnter",function() hover:Show() end)
    b:HookScript("OnLeave",function() hover:Hide() end)
    b:HookScript("OnHide",function() hover:Hide() end)
    allTiles[#allTiles+1]=b
    return b
end

function H.refreshRankBadges()
    for _,tile in ipairs(allTiles) do
        if tile.rankMenu then tile.rankMark:SetShown(H.db.showRankBadges) end
    end
    H.refreshRankPanel()
    H.refreshKeyTooltip()
end

function H.refreshCombatFeedback()
    for _,tile in ipairs(allTiles) do
        if (tile.displaySpellID or tile.effectSpellID or tile.flyoutID) and tile:IsVisible() then H.combatFeedback(tile) end
    end
    H.refreshKeyTooltip(true)
end

function H.refreshCurrentSpells()
    for _,tile in ipairs(allTiles) do
        if tile.displaySpellID and tile:IsVisible() then H.updateCurrentSpell(tile); H.combatFeedback(tile) end
    end
    H.refreshKeyTooltip(true)
end

local function buttonStyleFor(b)
    if b.sampleStyle then return b.sampleStyle end
    if b.widget then return b.widget.deviceLive.buttonStyle end
    if b.previewDefaults then return H.buttonStyle() end
    return H.buttonStyle(H.db.layout)
end

-- Cell four is the original shaded rim. The three solid weights occupy the
-- last cells of the same die, leaving selection and combat feedback intact.
local function tintSlotRim(b)
    local style=b.buttonStyle
    local width=style.borderWidth or (b.bareKeyStyle=="outlined" and 2 or 0)
    b.showSlotRim=not b.baked and width>0
    b.slotCell=(style.borderWidth or style.borderColor) and (4+width) or 4
    ui.paint(b.slotRim,"SetVertexColor","hudMuted",style.borderRGB)
    if b.rimFlavor then
        local u,v=b.slotCell/8,b.depressed and .5 or 0
        b.slotRim:SetTexCoord(u,u+.125,v,v+.5)
    end
end

local function placeSlotRim(b)
    local outlined=b.bareKeyStyle=="outlined"
    if not b.baked and not b.slotRim then
        local rim=b.face:CreateTexture(nil,"OVERLAY",nil,-2)
        rim:SetAllPoints(b.face)
        b.slotRim=rim
        b.keyRims[7]=rim
        b.rimFlavor=nil
    end
    if b.slotRim then
        tintSlotRim(b)
        b.rim:SetDrawLayer(outlined and "OVERLAY" or "BORDER",0)
        if b.keyRims[6] then b.keyRims[6]:SetDrawLayer(outlined and "OVERLAY" or "BORDER",-1) end
    end
end

-- Each flavor has an eight-column sheet with four rows per pose. Keep
-- the physical key, its artwork, and its square spell stamp independent.
local function pieceCell(k)
    if k.sector then return 16+k.sector.index end
    if k.cut then return k.cut=="Shoulder" and 3 or 5 end
    if k.fixedThumb then
        if k.id=="K31" then return 7 end
        if k.id=="THUMB" then return 8 end
        if k.id=="K20" then return 10 end
        if k.id=="K28" then return 12 end
        return 14
    end
    return k.w>1.6*k.h and 1 or 0
end

local function pieceUV(b,palette)
    local cell=b.piece
    if palette.bandedKeys and b.band then
        local offset=b.band=="Strawberry" and 0 or 1
        if cell==0 then cell=24+offset
        elseif cell==1 then cell=26+2*offset
        elseif cell==14 then cell=15 end
    end
    local width=(b.piece==1 or b.key.cut or b.piece==8 or b.piece==10 or b.piece==12) and 2 or 1
    -- Half a texel of inset prevents the neighboring mold bleeding into a cap.
    local left,right=cell%8/8+1/1024,(cell%8+width)/8-1/1024
    if b.key.mirror then left,right=right,left end
    local top=math.floor(cell/8)/8
    b.cap:SetTexCoord(left,right,top+1/1024,top+.125-1/1024)
    if not b.stickPlate then b.pressedCap:SetTexCoord(left,right,top+.5+1/1024,top+.625-1/1024) end
end

local function actionFace(b,flavor)
    if b.key.cut or b.sector or b.key.id=="K31" then return H.castFaces.Chocolate end
    local shape=H.castFaces[flavor]
    return b.key.mirror and shape.reverse or shape
end

local softFilling={Smores=true,IceCream=true}
local function fitActionFace(b)
    if not b.keyExtent then return end
    local palette=ui.paletteFor(b)
    if b.squeeze and b.facePalette~=palette and b.squeeze:IsPlaying() then b.squeeze:Stop() end
    local outlined=b.bareKeyStyle=="outlined"
    local flavor=palette.artwork
    local cut=b.key.cut
    b.keyTravel=b.keyExtent*(cut and softFilling[flavor] and .03 or .068)
    if b.piecePalette~=palette then
        pieceUV(b,palette)
        b.piecePalette=palette
    end
    local mold=H.pieceMasks[flavor][b.key.mirror and 32 or b.piece]
    if b.rimFlavor~=mold or b.rimPressed~=b.depressed then
        local v=b.depressed and .5 or 0
        for index,rim in pairs(b.keyRims) do
            if b.rimFlavor~=mold then rim:SetTexture(media..mold.."Rims.blp") end
            local u=(index==7 and b.slotCell or math.min(index-1,4))/8
            rim:SetTexCoord(u,u+.125,v,v+.5)
        end
        if b.discovery then
            if b.rimFlavor~=mold then
                b.discovery:SetTexture(media..mold.."Rims.blp")
                b.resourceFlash:SetTexture(media..mold.."Rims.blp")
            end
            b.resourceFlash:SetTexCoord(0,.125,v,v+.5)
            b.discovery:SetTexCoord(.125,.25,v,v+.5)
        end
        if b.maxDpsHint then H.fitMaxDpsHint(b.maxDpsHint,mold,v) end
        b.rimFlavor,b.rimPressed=mold,b.depressed
    end
    local shape=actionFace(b,flavor)
    local mask=outlined and mold..(b.depressed and "Down.blp" or ".blp") or shape.texture
    local width=outlined and (b.stickSize or b.slotWidth) or shape.span*b.keyExtent
    local height=outlined and (b.stickSize or b.slotHeight) or width
    if shape==b.iconShape and b.iconExtent==b.keyExtent and mask==b.faceMaskName
        and width==b.iconWidth and height==b.iconHeight and palette==b.facePalette then return end
    if mask~=b.faceMaskName or palette~=b.facePalette then
        local path=media..mask
        b.actionMask:SetTexture(path,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        if b.cd then
            b.cd:SetSwipeTexture(path,unpack(palette.cooldownSwipe))
            b.lockout:SetSwipeTexture(path,unpack(palette.lockoutSwipe))
        end
        b.faceMaskName,b.facePalette=mask,palette
    end
    b.iconShape,b.iconExtent=shape,b.keyExtent
    b.iconWidth,b.iconHeight=width,height
    b.icon:SetSize(width,height)
    b.icon:SetPoint("CENTER",b.face,"CENTER",outlined and 0 or shape.x*b.keyExtent-b.cutOffset,outlined and 0 or shape.y*b.keyExtent)
    -- Crop square ability art to rectangular thumb slots without distorting it.
    local u=.43*math.min(1,width/height)
    local v=.43*math.min(1,height/width)
    b.icon:SetTexCoord(.5-u,.5+u,.5-v,.5+v)
    local side=math.min(width,height,b.keyExtent)
    local glyphSize=b.directionGlyph and side or side*shape.glyphScale
    local glyphY=b.directionGlyph and 0 or side*shape.glyphY
    b.arrow:SetSize(glyphSize,glyphSize)
    b.arrow:SetPoint("CENTER",b.icon,"CENTER",0,glyphY)
end

local function updateKeySurface(tile)
    local grid=not tile.bareKeyStyle or (tile.bareKeyStyle=="actions" and tile.editingGrid)
    tile.cap:SetShown(grid and (not tile.baked or tile.key.extra==true) and not tile.depressed)
    tile.pressedCap:SetShown(grid and tile.depressed)
    local showLabel=grid or tile.bareKeyStyle=="outlined" or tile.hasKeyContent or tile.depressed
    if tile.slotRim then tile.slotRim:SetShown(tile.showSlotRim and showLabel) end
    tile.legend:SetShown(showLabel and tile.showKeyLegend)
    tile.symbol:SetShown(showLabel)
end

-- The marshmallow and ice cream compress on the downstroke. Give the
-- exposed filling a quick outward pulse inside the gap between keys.
-- Only animate the artwork. Keep the hit area and the stamp stationary.
local function squeezeFilling(tile,started)
    local cap=tile.pressedCap
    local group=tile.squeeze
    if not tile.depressed or not cap:IsShown() or not tile.facePalette or not softFilling[tile.facePalette.artwork]
        or tile.stickSize then
        if group and group:IsPlaying() then group:Stop() end
        return
    end
    if not started then return end
    if not group then
        group=cap:CreateAnimationGroup()
        tile.squeeze=group
        local expand=group:CreateAnimation("Scale")
        expand:SetOrigin("CENTER",0,0)
        expand:SetScaleFrom(.96,1)
        expand:SetScaleTo(1.04,1)
        expand:SetDuration(.055)
        expand:SetSmoothing("OUT")
        expand:SetOrder(1)
        local settle=group:CreateAnimation("Scale")
        settle:SetOrigin("CENTER",0,0)
        settle:SetScaleTo(1/1.04,1)
        settle:SetDuration(.085)
        settle:SetSmoothing("IN_OUT")
        settle:SetOrder(2)
    end
    group:Play()
end

function H.setKeyDepressed(tile,down)
    local started=down and not tile.depressed
    tile.depressed=down
    fitActionFace(tile)
    updateKeySurface(tile)
    squeezeFilling(tile,started)
    -- Move only the decorative frame. Its children share one transform, so
    -- cooldown digits, arrows, counts and labels stay registered to the icon.
    local scale=down and .92 or 1
    tile.face:SetScale(scale)
    local x,y=0,down and -tile.keyTravel or 0
    if tile.sector then
        x,y=tile.sector.x*tile.units,y+tile.sector.y*tile.units
    end
    tile.face:SetPoint("CENTER",tile.artSlot,"CENTER",x/scale,y/scale)
    if GameTooltip:IsShown() then
        local owner=GameTooltip:GetOwner()
        if owner==tile or (tile.dropTarget and owner==tile.dropTarget) then H.refreshKeyTooltip(true) end
    end
end

-- A layer switch may change the decorative surfaces in combat. Never
-- resize, reanchor or retarget a protected button from this path.
local function pieceBounds(b,texture,parent)
    texture:ClearAllPoints()
    if b.stickSize then
        local shift=parent==b.artSlot and b.sector
        texture:SetPoint("CENTER",parent,"CENTER",shift and shift.x*b.units or 0,shift and shift.y*b.units or 0)
        texture:SetSize(b.stickSize,b.stickSize)
    else
        texture:SetAllPoints(parent)
    end
end

local function paintTileSurface(b,k,size,mode)
    b.buttonStyle=buttonStyleFor(b)
    b.baked=H.hasChocolateArtwork(mode)
    b.bareKeyStyle=not b.baked and (mode=="outlined" or mode=="actions") and mode or nil
    placeSlotRim(b)
    b.band=ui.keyBand(k.id,k.row)
    b.symbolRole=b.bareKeyStyle and "hotkeyInk" or b.band and "lightKeySecondary" or "keySecondary"
    ui.paint(b.symbol,"SetTextColor",b.symbolRole)
    b.wheel=k.id=="WU" or k.id=="WC" or k.id=="WD"
    if b.wheel then b.legendSize=math.max(8,math.min(12,math.floor(size*.26))) end
    b.piece,b.piecePalette=pieceCell(k),nil
    b.sector=k.sector
    b.stickSize=(k.sector and k.sector.span or k.id=="K31" and 1.25 or nil)
    if b.stickSize then b.stickSize=b.stickSize*size end
    -- The full-size control and its binding stay put. The petal, all rims
    -- and the outlined slot follow the molded center inside the rosette.
    pieceBounds(b,b.cap,b.face)
    pieceBounds(b,b.pressedCap,b.artSlot)
    for _,rim in pairs(b.keyRims) do pieceBounds(b,rim,b.bareKeyStyle=="outlined" and b.face or b.artSlot) end
    if b.discovery then
        pieceBounds(b,b.resourceFlash,b.artSlot)
        pieceBounds(b,b.discovery,b.artSlot)
    end
    ui.setHardwareTexture(b.cap,"Pieces.blp","print")
    b.stickPlate=b.baked and k.sector and k.sector.span==1.25
    if b.stickPlate then
        -- The attached V2 Pro also retains contact shadows from its neighbors.
        local u,v=k.sector.index%4/4,math.floor(k.sector.index/4)/2
        ui.setHardwareTexture(b.pressedCap,"SamplerV2ProStickDown","print")
        b.pressedCap:SetTexCoord(u,u+.25,v,v+.5)
    else
        ui.setHardwareTexture(b.pressedCap,"Pieces.blp","print")
    end
    local showWheelTitle=b.baked and k.id=="WU"
    if showWheelTitle then
        if not b.wheelTitle then
            b.wheelTitle=b:CreateFontString(nil,"OVERLAY","GameFontHighlight")
            b.wheelTitle:SetPoint("BOTTOM",b.artSlot,"TOP")
            ui.paint(b.wheelTitle,"SetTextColor","hotkeyInk")
        end
        b.wheelTitle:SetSize(size,size*.36)
        b.wheelTitle:SetFont(STANDARD_TEXT_FONT,math.max(7,size*.22),"OUTLINE")
        b.wheelTitle:SetText(L("Wheel"))
    end
    if b.wheelTitle then b.wheelTitle:SetShown(showWheelTitle) end
end

local function sizeFeedback(b,size)
    local markSize=math.min(13,math.max(8,b.keyExtent*.34))
    b.quality:SetSize(markSize,markSize)
    local seal=math.floor(markSize*1.6+.5)
    b.rankMark:SetSize(seal,seal)
    for _,mark in ipairs(b.feedbackMarks) do mark:SetSize(markSize,markSize) end
    -- Font size is in local keycap units. The native countdown inherits the
    -- view scale through its cooldown frame, including separate layer views.
    local digitSize=math.max(6,math.floor(math.min(b.keyExtent-7,size-5)*.48+.5))
    if not countdownFonts[digitSize] then
        local name="ChocolateBarsCountdown"..digitSize
        CreateFont(name):SetFont(STANDARD_TEXT_FONT,digitSize,"OUTLINE")
        countdownFonts[digitSize]=name
    end
    b.cd:SetCountdownFont(countdownFonts[digitSize]); b.lockout:SetCountdownFont(countdownFonts[digitSize])
    if b.cd.GetCountdownFontString then
        ui.paint(b.cd:GetCountdownFontString(),"SetTextColor","hudInk")
        ui.paint(b.lockout:GetCountdownFontString(),"SetTextColor","warningInk")
    end
end

local directions={PADN=0,PADNE=1,PADE=2,PADSE=3,PADS=4,PADSW=5,PADW=6,PADNW=7,UP=0,RIGHT=2,DOWN=4,LEFT=6}
function H.placeTile(b,deck,k,size,fixedLayer,artwork)
    if b.key~=k or b.fixedLayer~=fixedLayer then H.resetKeyPress(b) end
    b.key,b.fixedLayer,b.units=k,fixedLayer,size
    b.slotWidth,b.slotHeight=k.w*size,k.h*size
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT",b:GetParent(),"TOPLEFT",k.x*size,-k.y*size)
    b:SetSize(b.slotWidth,b.slotHeight)
    if b.artSlot~=b then
        b.artSlot:SetPoint("TOPLEFT",deck,"TOPLEFT",k.x*size,-k.y*size)
        b.artSlot:SetSize(b.slotWidth,b.slotHeight)
    end
    b.face:SetSize(b.slotWidth,b.slotHeight)
    b.keyExtent=math.min(k.w,k.h)*size
    -- Center square spells on the broad portion of each angled key. The
    -- outline and the loose cap still occupy the complete molded silhouette.
    b.cutOffset=(k.cut=="Slope" and .43 or k.cut and .34 or 0)*size
    if b.iconCut~=k.cut then b.iconCut=k.cut; b.iconExtent=nil end
    if b.cd then sizeFeedback(b,size) end
    b.legendSize=math.max(8,math.min(16,math.floor(b.keyExtent*(k.mouse and .33 or .38)+.5)))
    b.hotkeySize=math.max(7,math.min(9,math.floor(k.h*size*.32+.5)))
    paintTileSurface(b,k,size,artwork or b.widget and b.widget.artworkMode or H.db.barArtwork)
    local short={BACKSPACE="Bksp",PRINTSCREEN="Prt",SCROLLLOCK="Scr",PAGEUP="PgU",PAGEDOWN="PgD",NUMPADENTER="Ent"}
    short.PAUSE="Pau"; short.HOME="Hm"
    b.keyLabel=size<33 and short[k.id] or nil
    b.keyLabel=b.keyLabel or k.label
    b.legend:SetText(b.keyLabel)
    b.dir=directions[k.id]
    H.setKeyDepressed(b,b.depressed)
    if b.count then
        b.count:ClearAllPoints()
        b.count:SetPoint(b.wheel and "BOTTOMLEFT" or "BOTTOMRIGHT",b.wheel and 2 or -2-2*b.cutOffset,2)
    end
    b:Show()
end

local function labelFor(b,style)
    -- Fixed Tartarus direction pairs always use Base, even if the other
    -- thumb buttons follow modifiers. Previewing the default ignores Base.
    if b.previewDefaultColor then return style end
    return H.buttonLabel(style,b.key.pair and 1 or b.displayLayer)
end

local outlines={[0]="",[1]="OUTLINE",[2]="THICKOUTLINE"}
local function printFont(text,size,plain,hotkey,bold,outline)
    local flags=outlines[outline] or ((plain or bold) and "" or "OUTLINE")
    local face=bold and media.."Fonts\\DejaVuSans-Bold.ttf" or hotkey and hotkeyFace or STANDARD_TEXT_FONT
    if text.printSize==size and text.printFace==face and text.printFlags==flags and text.plainPrint==plain then return end
    if text.originalShadowX==nil then text.originalShadowX,text.originalShadowY=text:GetShadowOffset() end
    if bold then text:SetShadowOffset(.7,-1)
    elseif plain or hotkey then text:SetShadowOffset(0,0)
    else text:SetShadowOffset(text.originalShadowX,text.originalShadowY) end
    text:SetFont(face,size,flags)
    text.printSize,text.printFace,text.printFlags,text.plainPrint=size,face,flags,plain
end

local function updateKeyFonts(b)
    if not b.legendSize then return end
    fitActionFace(b)
    local palette=ui.paletteFor(b)
    local style=b.buttonStyle
    local hotkey=b.bareKeyStyle=="outlined" or (not b.wheel and b.cornerLegend)
    local plain=not b.bareKeyStyle and palette.plainPrint
    local bold=not hotkey and not b.wheel and not b.bareKeyStyle and #b.key.label<=2
    local base=hotkey and b.hotkeySize or b.legendSize
    if not hotkey and not b.wheel and not bold and plain then base=base+1 end
    local size=style.labelSize and math.floor(base*style.labelSize/100+.5) or base
    local t=b.legend
    printFont(t,size,not hotkey and not b.wheel and plain,hotkey,bold,style.labelOutline)
    -- Keep enlarged chords inside their key without shortening the binding.
    if size>base and t.GetUnboundedStringWidth then
        local width=t:GetUnboundedStringWidth()
        local room=b.slotWidth-4-b.cutOffset*.55
        if width>room then
            printFont(t,math.max(base,math.floor(size*room/width)),not hotkey and not b.wheel and plain,hotkey,bold,style.labelOutline)
        end
    end
    -- The empty Tartarus wheel shows its F-key inside the cap, separate
    -- from the gesture caption. Movement glyphs use the theme as usual.
    local wheelLabel=b.wheel and not b.cornerLegend and b.bareKeyStyle~="outlined"
    if b.wheel then ui.paint(b.symbol,"SetTextColor",b.symbolRole,wheelLabel and labelFor(b,style).labelRGB) end
    local symbolSize=wheelLabel and style.labelSize and math.floor(12*style.labelSize/100+.5) or 12
    printFont(b.symbol,symbolSize,plain,nil,nil,wheelLabel and style.labelOutline)
end

function H.refreshButtonStyles()
    for _,b in ipairs(allTiles) do
        if b.legendRole and b:IsVisible() then
            local style,prior=buttonStyleFor(b),b.buttonStyle
            if style~=prior then
                b.buttonStyle=style
                if not b.baked and (prior.borderWidth~=style.borderWidth or prior.borderColor~=style.borderColor) then
                    tintSlotRim(b)
                    updateKeySurface(b)
                end
                local label=labelFor(b,style)
                local recolor=labelFor(b,prior).labelColor~=label.labelColor
                if recolor then ui.paint(b.legend,"SetTextColor",b.legendRole,label.labelRGB) end
                if prior.labelSize~=style.labelSize or prior.labelOutline~=style.labelOutline or
                    (b.wheel and recolor) then updateKeyFonts(b) end
            end
        end
    end
end

function H.refreshKeyFonts()
    for _,b in ipairs(allTiles) do updateKeyFonts(b) end
end

local function tintCaps(b)
    if b.matteAmount then
        local palette=ui.paletteFor(b.cap)
        local color=palette.hardware
        local light=1-(1-palette.matteHardware[1])*b.matteAmount
        b.cap:SetVertexColor(color[1]*light,color[2]*light,color[3]*light)
        b.pressedCap:SetVertexColor(color[1]*light,color[2]*light,color[3]*light)
        return
    end
    local matte=b.widget and b.widget.matte
    local material=matte and "matteHardware" or "hardware"
    ui.tintHardware(b.cap,material)
    ui.tintHardware(b.pressedCap,material)
end

local function slotBindingLabel(b)
    local key=b.input or b.pressInput or b.key.profileInput or b.keyLabel
    local prefix=not b.key.fixedThumb and not b.displayModifier and H.layers[b.displayLayer or 1].prefix or ""
    local chord=prefix:upper()..key
    local text=GetBindingText(chord,1)
    return text~="" and text or chord
end

function H.styleTile(b,action,command,selected,lit,binding,replaceMove)
    local move=H.moves[command]
    b.displayMove,b.canReplaceMove=move,replaceMove
    local input=b.input or b.pressInput
    local modifier=H.modKeys[input]
    b.displayModifier=modifier
    local outlined=b.bareKeyStyle=="outlined"
    -- The eight stick wedges already show the direction, including the
    -- paired diagonals. Only print a shortcut for a different physical key.
    local stickArrow=b.sector and (b.key.pair~=nil or directions[input or b.key.profileInput]~=nil)
    if stickArrow then b.legend:SetText("")
    elseif outlined or b.sector then b.legend:SetText(slotBindingLabel(b))
    else b.legend:SetText(modifier and L(modifier:sub(1,1)..modifier:sub(2):lower()) or b.keyLabel) end
    b.displayBinding=binding -- Keep the real shortcut available to the tooltip.
    if binding and H.isActionBarSlotOrPage(binding) then binding=nil end
    b.rim:SetShown(selected or lit)
    -- The HUD uses its applied device, while previews use the edited device.
    -- Classify the visible cell again after a layer switch or a pickup.
    local labels=b.sampleStyle or b.widget and b.widget.deviceLive or H.db.views[b.cellDevice]
    b.cornerLegend=action~=nil or move~=nil or binding~=nil
    local showLabel=labels[b.cornerLegend and "mappedKeyLabels" or "emptyKeyLabels"]
    local direction
    if move then direction=move.direction
    elseif not b.cornerLegend and showLabel then
        if stickArrow then direction=b.dir
        elseif not b.sector and b.displayLayer==1 then direction=b.dir end
    end
    local printedMove=H.moves[binding or command]
    local directionGlyph=(printedMove and printedMove.direction~=nil) or (not binding and direction~=nil)
    if b.directionGlyph~=directionGlyph then
        b.directionGlyph=directionGlyph
        b.iconExtent=nil
    end
    local keyAccent=b.bareKeyStyle and "hotkeyInk" or b.band and "lightKeyAccent" or "keyAccent"
    if binding then H.showBindingIcon(b.arrow,binding,keyAccent)
    elseif direction then
        b.arrow:SetTexture(media.."Directions"); H.ui.setDirection(b.arrow,direction,b.bareKeyStyle and "hotkeyInk" or b.band and "lightKeySecondary" or "keySecondary")
    end
    b.arrow:SetShown(direction~=nil or binding~=nil)
    b.showKeyLegend=showLabel and not stickArrow and (outlined or b.wheel or move~=nil or direction==nil)
    tintCaps(b)
    b.hasKeyContent=b.cornerLegend or direction~=nil or modifier~=nil
    updateKeySurface(b)
    b.legend:ClearAllPoints()
    local legendRole
    if outlined then
        b.legend:SetPoint("TOPRIGHT",-2-b.cutOffset*.55,-2)
        legendRole="hotkeyInk"
    elseif b.wheel then
        -- The fixed gesture caption is outside the face, clear of action art and cooldowns.
        b.legend:SetPoint("TOP",b.artSlot,"BOTTOM",0,0)
        legendRole="hudInk"
    elseif b.cornerLegend then
        b.legend:SetPoint("TOPRIGHT",-3-b.cutOffset*.55,-3)
        legendRole="hotkeyInk"
    else
        b.legend:SetPoint("CENTER",-b.cutOffset,1)
        legendRole=selected and keyAccent or (b.band and "lightKeyInk" or "keyInk")
    end
    b.legendRole=b.bareKeyStyle and "hotkeyInk" or legendRole
    ui.paint(b.legend,"SetTextColor",b.legendRole,labelFor(b,b.buttonStyle).labelRGB)
    updateKeyFonts(b)
    b.symbol:SetText(move and not direction and move[3] or showLabel and not outlined and b.wheel and not b.cornerLegend and b.key.profileInput or "")
end

local dropActive
local function receive(b)
    H.focusDevice(b.widget.layoutID)
    local layer=b.widget.routes[H.layerNow()]
    local ok,msg=H.receiveCursor(b.key.id,layer)
    H.feedback(msg,ok)
    H.refreshDropTargets(true)
end
function H.refreshDropTargets(force)
    H.editMode.refreshCursor() -- Key mappings can also carry a shortcut with Arrange locked.
    -- The editing surface takes the entire gesture, including mouse-down,
    -- so a drag cannot cast before WoW recognizes it as a drag.
    local active=H.live and not InCombatLockdown() and (H.arranging or H.isDraggingAbility() or GetCursorInfo()~=nil) or false
    if active==dropActive and not force then return end
    dropActive=active
    for _,v in ipairs(views) do
        for _,b in ipairs(v.tiles) do
            local editing=active and v.root:IsShown() and b:IsShown()
            b.dropTarget:SetShown(editing)
            b.editingGrid=editing
            if b.bareKeyStyle then updateKeySurface(b) end
        end
    end
end

local function paintLock(v)
    local icon=v.arrange.icon
    local u=H.arranging and .5 or 0
    icon:SetTexCoord(u,u+.5,0,1)
    ui.paint(icon,"SetVertexColor",(v.captionStock or v.paperHeader) and "wrapperInk" or (H.arranging and "hudAccent" or "hudInk"))
end
function H.updateArrangeButtons()
    local movable=H.canArrangeBars() and H.live~=nil
    if not movable then H.cancelArrangeResize() end
    for _,v in ipairs(views) do
        paintLock(v); H.enableTitleDrag(v,movable)
    end
    ui.refreshHelp()
end

local hoveredKey,hoveredStatus
local function addKeyStatus(b)
    hoveredStatus=H.keyIndicatorText(b)
    if hoveredStatus then ui.tooltipLine(hoveredStatus,"hudSecondary",true) end
end
local function tooltip(b,owner)
    if not b.key then return end
    hoveredKey=owner or b
    if b.widget then
        b.face:EnableMouseWheel(not owner and not H.arranging and not InCombatLockdown() and b.rankMenu~=nil)
    end
    GameTooltip:SetOwner(hoveredKey,"ANCHOR_RIGHT")
    local a=b.displayAction
    local dropping=owner and (H.isDraggingAbility() or GetCursorInfo()~=nil)
    local protected=b.displayModifier or b.key.pair
        or (b.displayMove and not b.canReplaceMove and (b.displayStance~=0 or not H.keyboardMovement(b.key.id,H.draggedCommand())))
    local problem=dropping and H.copyDropProblem(b)
    if dropping then b.rim:SetShown(not protected and not problem)
    elseif owner and not b.displayModifier then b.rim:Hide() end
    local subtext=H.keySpellSubtext(b)
    if b.nativeSlot and C_ActionBar.HasAction(b.nativeSlot) then GameTooltip:SetAction(b.nativeSlot)
    elseif b.displaySpellID then GameTooltip:SetSpellByID(subtext and b.assignedSpellID or b.displaySpellID)
    elseif b.displayItemID then GameTooltip:SetItemByID(b.displayItemID)
    elseif a and a.kind=="outfit" and a.id~=0 and GameTooltip.SetOutfit and H.collectionInfo(a.kind,a.id) then
        GameTooltip:SetOutfit(a.id)
    else
        local mapping=(a and H.actionLabel(a)) or (b.displayMove and b.displayMove[2])
            or (b.displayBinding and GetBindingName(b.displayBinding))
        GameTooltip:SetText(mapping or (dropping and (b.displayModifier or L("Empty"))) or b.key.label)
    end
    if a and a.kind=="slot" then ui.tooltipLine(H.F("Linked to {1}",H.F("WoW action slot {1}",a.id)),"hudMuted",true) end
    if a and a.kind=="native" and b.displayBinding then ui.tooltipLine(H.F("Linked to {1}",GetBindingName(b.displayBinding)),"hudMuted",true) end
    if a and a.kind=="macro" and (b.displaySpellID or b.displayItemID) then ui.tooltipLine(a.id,"hudMuted") end
    if subtext and not H.rankTooltip(b.rankMenu,a and a.id,b) then
        -- Some clients already put the rank to the right of the spell name.
        local header=GameTooltipTextRight1
        local nativeText=header and header:IsShown() and header:GetText()
        if not H.public(nativeText) or nativeText~=subtext then ui.tooltipLine(subtext,"hudSecondary") end
    end
    addKeyStatus(b)
    if a and a.kind=="spell" and H.heldUnavailable(a.id) then
        ui.tooltipLine(L("Held casting needs a free slot on a Blizzard secondary action bar."),"hudMuted",true)
    end
    if b.key.pair then ui.tooltipLine(H.diagonalHelp,"hudMuted",true)
    elseif problem then ui.tooltipLine(problem,"error",true)
    elseif dropping then
        local layer=b.displayLayer or b.widget.routes[H.layerNow()]
        local layerName=b.key.fixedThumb and L("Thumb bar") or H.layerName(layer,b.displayStance)
        if protected then
            local reason=b.displayModifier and L("Reserved for switching layers.") or H.F("Movement protected on {1}.",layerName)
            ui.tooltipLine(reason,"hudAccent",true)
        else
            local control=ui.controlName(b.key,b.widget.layout.family)
            ui.tooltipLine(H.F("Drop onto {1} ({2}).",control, layerName),"hudAccent",true)
        end
        if (b.canReplaceMove and b.displayMove) or b.displayBinding then
            ui.tooltipLine(L("An ability temporarily overrides this shortcut. WoW keeps your binding."),"hudMuted",true)
        end
        if not protected and b.widget.routes[1]==1 and layer~=1 then ui.tooltipLine(L("Release modifiers to drop on Base."),"hudMuted") end
    else
        local hint=b.displayModifier and H.F("Hold to select the {1} layer.",b.legend:GetText())
            or H.arranging and b.displayMove and not b.canReplaceMove and b.displayStance==0 and H.keyboardKeyIDs[b.key.id] and L("Drag to remap movement")
            or b.displayMove and not b.canReplaceMove and (H.arranging and L("Movement protected. Right-click to edit.") or L("Movement protected"))
            or (b.displayMove or b.displayBinding) and L("An ability temporarily overrides this shortcut. WoW keeps your binding.")
            or not a and (H.arranging and L("Drop an action here. Right-click to edit.") or L("Empty"))
        if hint then ui.tooltipLine(hint,"hudAccent") end
    end
    if not dropping and not H.arranging then
        local hint=H.shortcutHint(b)
        if hint then ui.tooltipLine(hint,"hudMuted",true) end
    elseif H.arranging and not dropping then
        if H.draggableShortcut(b) then
            ui.tooltipLine(L("Drag to move this shortcut. Right-click off the bar to leave the key empty."),"hudMuted",true)
            ui.tooltipLine(L("Middle-click to pick up a copy."),"hudMuted",true)
        elseif a and not b.displayMove then
            ui.tooltipLine(L("Drag to move. Lock the bars to cast by clicking."),"hudMuted",true)
            ui.tooltipLine(L("Middle-click to pick up a copy."),"hudMuted",true)
        end
    end
    GameTooltip:Show()
end
local function dropTooltip(target)
    tooltip(target:GetParent(),target)
end
function H.refreshKeyTooltip(statusOnly)
    if not GameTooltip:IsShown() then return end
    if not hoveredKey or GameTooltip:GetOwner()~=hoveredKey then
        if statusOnly then ui.refreshHelp(true) end
        return
    end
    local b=hoveredKey.dropTarget and hoveredKey or hoveredKey:GetParent()
    if statusOnly and H.keyIndicatorText(b)==hoveredStatus then return end
    if b==hoveredKey then tooltip(b) else dropTooltip(hoveredKey) end
end
local function makeTitleGroup(parent)
    local group=CreateFrame("Frame",nil,parent)
    group:SetAllPoints(parent); group:SetFrameLevel(parent:GetFrameLevel())
    group:EnableMouse(false)
    return group
end
function H.makeDeviceArt(deck,hasTitle,paperPlane)
    local art={deck=deck,titleGroup=hasTitle and makeTitleGroup(deck) or nil,paperPlane=paperPlane}
    local paper=paperPlane or deck
    for _,name in ipairs({"shell","rightShell","cutLeft","endRight","topHem","bottomHem"}) do
        art[name]=deck:CreateTexture(nil,"BACKGROUND",nil,name:find("Hem") and -3 or -1)
        ui.smoothTexture(art[name])
    end
    if paperPlane then
        for _,name in ipairs({"leftPaper","rightPaper"}) do
            local face=paper:CreateTexture(nil,"BACKGROUND",nil,-1)
            local mask=paper:CreateMaskTexture()
            ui.smoothTexture(face); ui.smoothTexture(mask)
            mask:SetAllPoints(face)
            face:AddMaskTexture(mask)
            face.cuffMask=mask
            face:Hide()
            art[name]=face
        end
    end
    for _,name in ipairs({"headerPaper","leftFlap","rightFlap"}) do
        art[name]=paper:CreateTexture(nil,"BACKGROUND",nil,1)
    end
    for _,name in ipairs({"rollLeft","rollBody","rollRight"}) do
        art[name]=deck:CreateTexture(nil,"BACKGROUND",nil,1)
        art[name]:SetTexture(media.."FoilRollEnds")
        ui.paint(art[name],"SetVertexColor","foilColor")
    end
    art.rollBody:SetTexCoord(.125,.875,0,.5)
    art.leftStamp=paper:CreateTexture(nil,"BACKGROUND",nil,1)
    art.rightStamp=paper:CreateTexture(nil,"BACKGROUND",nil,1)
    return art
end
H.wrapperHeaderHeight=.90 -- Key units above the playable device.
-- Projection distances are measured from the unscaled deck to the bottom
-- of the cast wall. Keep button coordinates and horizontal pitch unchanged.
function H.moldHeight(l)
    if l.mouse then return l.height+.34 end
    if l.family=="tartarus" then return l.height+(l.hardware=="SamplerV2Pro" and .41 or .22) end
    return l.height+.38
end
local rollHeight=.42
-- The keypad roll has transparent padding above the gold and the cast
-- front edge ends slightly above the bottom of the tablet texture.
function H.rollOverlap(layout)
    return layout.family=="tartarus" and .10 or .04
end
function H.deviceHeight(layout,reserveFoil,mode)
    if not H.hasChocolateArtwork(mode) and not reserveFoil then return layout.height end
    return H.moldHeight(layout)+(layout.mouse and 0 or rollHeight-H.rollOverlap(layout))
end
local function region(tex,deck,x,y,w,h,units)
    tex:ClearAllPoints(); tex:SetPoint("TOPLEFT",deck,"TOPLEFT",x*units,-y*units)
    tex:SetSize(w*units,h*units)
end
local function printedRegion(parent,left,right,top,bottom)
    local texture=parent:CreateTexture(nil,"BACKGROUND",nil,3)
    ui.setHardwareTexture(texture,"WrapperLabel","print")
    texture:SetTexCoord(left,right,top,bottom)
    return texture
end
local titleFaces={
    bounce=media.."Fonts\\DejaVuSans-Bold.ttf",
    crest=media.."Fonts\\DejaVuSerif-Bold.ttf",
    punch=media.."Fonts\\LiberationSans-BoldItalic.ttf",
    swing=media.."Fonts\\LiberationSerif-BoldItalic.ttf",
}
local locale=GetLocale and GetLocale()
local useGameFace=locale=="ruRU" or locale=="koKR" or locale=="zhCN" or locale=="zhTW"

function H.fitWrapperTitle(title,name,room,wrapped,shortName)
    local palette=ui.paletteFor(title)
    local face=wrapped and not useGameFace and titleFaces[palette.lettering] or STANDARD_TEXT_FONT
    if title.wrapperFace~=face or title.onPaper~=wrapped then
        title:SetFont(face,wrapped and 13 or 12,wrapped and "" or "OUTLINE")
        title:SetShadowOffset(1,-1)
        title.wrapperFace,title.onPaper=face,wrapped
    end
    if wrapped then
        local shadow=palette.wrapperShadow
        title:SetShadowColor(shadow[1],shadow[2],shadow[3],1)
    else
        title:SetShadowColor(0,0,0,1)
    end
    title:SetWidth(0); title:SetText(name)
    local available=math.max(1,room)
    if shortName and title:GetStringWidth()>available then title:SetText(shortName) end
    if wrapped or title:GetStringWidth()>available then
        title:SetWidth(math.min(math.ceil(title:GetStringWidth()),available))
    end
end
local function placeFoilTab(v,x,y)
    v.foilTab:SetPoint("TOPLEFT",v.foilStop,"TOPLEFT",x,y)
end

-- Hover is geometric so moving across gaps or child buttons never dismisses
-- the title. These cosmetic frames have no secure keys or input handlers.
local titleWatcher=CreateFrame("Frame")
local hoveredGroups={}
local flavorMenu,flavorOwner
local function anchorFoilStop(v)
    if not v.foilHeaderX then return end
    v.foilStop:ClearAllPoints()
    if v.paperHeader or v.titleGroup:IsShown() then
        v.foilStop:SetPoint("TOPLEFT",v.header,"TOPLEFT",v.foilHeaderX,6)
    else
        local first=v.layout.keys[1]
        -- Let the tip overlap the first cap just enough to point out the row.
        v.foilStop:SetPoint("BOTTOM",v.deck,"TOPLEFT",(first.x+first.w/2)*v.units,-first.y*v.units-4)
    end
end
function H.setBarTitleVisible(art,shown)
    art.titleRequested=shown
    shown=shown or art.titleOwner~=nil
    if art.titleGroup:IsShown()~=shown then
        art.titleGroup:SetShown(shown)
        if art.foilStop then anchorFoilStop(art) end
    end
end

-- Hold the title through the last breakaway frame. Hover and Arrange can
-- still change the requested state while the paper is moving. An old peel
-- cannot dismiss the title of a replacement peel or a newly detached thumb.
function H.holdOpeningTitle(art,owner,hold)
    if not art or not art.titleGroup or not hold and art.titleOwner~=owner then return end
    art.titleOwner=hold and owner or nil
    H.setBarTitleVisible(art,art.titleRequested~=false)
end
local function refreshTitleVisibility()
    local mode=H.arranging and "always" or H.live and H.live.titleBars or "hidden"
    wipe(hoveredGroups)
    if mode=="hover" then
        if flavorMenu and Menu.GetManager():GetOpenMenu()~=flavorMenu then
            flavorMenu,flavorOwner=nil,nil
        end
        for _,v in ipairs(views) do
            if v.root:IsVisible() and (v.hoverArea:IsMouseOver() or v.drag or (flavorMenu and v.flavorButton==flavorOwner)) then
                hoveredGroups[v.dockRoot or v]=true
            end
        end
    end
    for _,v in ipairs(views) do
        local shown=mode=="always" or hoveredGroups[v.dockRoot or v]==true
        H.setBarTitleVisible(v,shown)
    end
end
local titleElapsed=0
titleWatcher:SetScript("OnUpdate",function(_,elapsed)
    titleElapsed=titleElapsed+elapsed
    if titleElapsed>=.05 then
        titleElapsed=0
        refreshTitleVisibility()
    end
end)
titleWatcher:Hide()
function H.refreshTitleBars()
    titleWatcher:SetShown(not H.arranging and H.live and H.live.enabled and H.live.titleBars=="hover")
    refreshTitleVisibility()
end

-- Use the same foil and stamped rim as the title controls. The portrait
-- stays on the cosmetic header so it follows title visibility and peels.
local function makeStanceBadge(v,header)
    local icon=header:CreateTexture(nil,"ARTWORK")
    local mask=header:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    icon:SetTexCoord(.07,.93,.07,.93)
    icon:SetPoint("RIGHT",v.title,"LEFT",-4,0)
    local rim=header:CreateTexture(nil,"OVERLAY")
    rim:SetPoint("CENTER",icon,"CENTER")
    rim:SetTexture(media.."WrapperSeal")
    ui.paint(rim,"SetVertexColor","foilColor")
    icon:Hide(); rim:Hide()
    v.stanceIcon,v.stanceRim=icon,rim
end

local function styleCaption(v)
    local appearance=v.captionStock or v
    local on=appearance.paperHeader
    local header,lock,gear,candy,title=v.header,v.arrange,v.settingsButton,v.flavorButton,v.title
    local l=v.layout
    local u=v.units
    local keyboard=l.family=="keyboard"
    local seam=l.seam or .30
    local left=keyboard and (v.joinLeft and seam or appearance.wrappedLeft and on and .021 or seam-.12) or .18
    local right=keyboard and (v.joinRight and seam+l.dockPitch or
        on and appearance.wrappedRight and l.wrapWidth-.021 or seam+l.dockPitch+.12) or l.width-.06
    if keyboard and not on and v.artworkMode=="unwrapped" then
        if ui.paletteFor(v.deck).paperboard then
            local start,finish=H.paperboardEdges(l)
            if not v.joinLeft then left=start end
            if not v.joinRight then right=finish end
        elseif not l.extended and v.paintedBiteSide=="right" then
            -- Keep the controls over the last real key, clear of the bite.
            right=seam+l.dockPitch
        elseif not l.extended and v.paintedBiteSide=="left" then
            left=.26
        end
    elseif not keyboard and on then
        left=appearance.wrappedLeft and -H.samplerCuff or 0
        right=l.width+(appearance.wrappedRight and H.samplerCuff or 0)
    elseif not keyboard then
        -- Outer margins belong to the group. Each title still owns its
        -- drag target, meeting the next one exactly at the dock seam.
        if v.joinLeft then left=0 end
        if v.joinRight then right=l.width end
    end
    local lockX=right-.43
    if on and appearance.tornRight then lockX=right-1.20 end
    local textX=math.max(left+(on and appearance.tornLeft and 1.05 or .12),seam+.14)*u
    local showFocus=v.multipleBars==true and not hudPeeling
    local foil=showFocus and H.live.foil
    local mark=showFocus and H.live.printMark
    v.captionFoil,v.captionMark=H.live.foil,H.live.printMark
    local cueWidth=(foil and 18 or 0)+(mark and 11 or 0)
    if cueWidth>0 then
        local paperStart=left*u+(on and appearance.tornLeft and .85*u or 2)
        textX=math.max(textX,paperStart+cueWidth)
    end
    local hideTools=v.rightBar or v.thumbNeighbor
    if v.isThumb then textX=(left+(on and appearance.tornLeft and .85 or .12))*u end
    local compact=v.isThumb and (not v.thumbAttached or l.width<3 or (on and appearance.tornRight))
    local buttonWidth=compact and 15 or 24
    local gap=compact and 1 or 2
    local inset=(on or compact) and 0 or 8
    if compact then
        lockX=right-(on and appearance.tornRight and .65 or .17)
        if not on then textX=left*u+1 end
    end
    if v.thumbAttached then
        -- Keep a single cluster at the outside of the entire snapped group.
        -- Reserve room for the tear on a partially opened right end.
        lockX=right-(on and appearance.tornRight and .64 or 0)-(buttonWidth/2+4)/u
    elseif on and l.mouse then
        -- The rigid box has a separate end panel. Keep the entire tool
        -- cluster on the center rail, even when the right panel is fitted.
        lockX=l.width-(appearance.tornRight and .79 or .06)-(4+buttonWidth/2)/u
    elseif on and l.family=="tartarus" and appearance.wrappedRight and not v.isThumb and not hideTools then
        -- The keypad cuff is too narrow for three seals. Keep them
        -- together on the title band, clear of the lit edge.
        lockX=l.width-(6+buttonWidth/2)/u
    elseif on and keyboard and appearance.wrappedRight and not hideTools then
        -- A keyboard cuff fits the full cluster beyond the first row.
        local cuffWidth=(right-seam-l.dockPitch-.046)*u
        local padding,clearance=2,6
        gap=1
        buttonWidth=math.min(buttonWidth,math.floor((cuffWidth-padding-clearance-2*gap)/3))
        lockX=right-(padding+buttonWidth/2)/u
    end
    local toolsLeft=lockX*u-2.5*buttonWidth-2*gap
    local room=(hideTools and right*u-5 or toolsLeft-2)-textX-inset
    local label=v.isThumb and room<84 and L("Thumb") or v.layerLabel or L("Base")
    -- Keep the full form and modifier together in the tooltip and editor.
    -- The HUD identifies the form once per connected group.
    if not v.isThumb and v.displayLayer and v.displayLayer>1 then label=H.layers[v.displayLayer].name end
    local diameter=on and 18 or 16
    local badge=v.stanceLead==true and v.stanceTexture~=nil
    if badge and v.isThumb then
        -- A detached thumb can have less than a full key of title space.
        H.fitWrapperTitle(title,label,math.huge,on)
        badge=room>=diameter+4+title:GetStringWidth()
    end
    local badgeWidth=badge and diameter+4 or 0
    v.stanceIcon:SetShown(badge); v.stanceRim:SetShown(badge)
    if badge then
        v.stanceIcon:SetTexture(v.stanceTexture)
        v.stanceIcon:SetSize(diameter,diameter)
        v.stanceRim:SetSize(diameter+4,diameter+4)
        room=room-badgeWidth
    end
    if v.thumbAttached then
        -- Borrow a little of the connected bar's unused title band on
        -- compact keypads. Avoid truncating the thumb title to an ellipsis.
        H.fitWrapperTitle(title,label,math.huge,on)
        local space=math.min(96,math.ceil(title:GetStringWidth())+6)
        if room<space then textX=textX-(space-room); room=space end
    end
    if v.captionMode~=on or v.compactTools~=compact or v.toolWidth~=buttonWidth or v.toolGap~=gap then
        v.captionMode,v.compactTools,v.toolWidth,v.toolGap=on,compact,buttonWidth,gap
        header:ClearAllPoints(); lock:ClearAllPoints()
        v.rail:SetShown(not on)
        gear:SetPoint("RIGHT",lock,"LEFT",-gap,0)
        candy:SetPoint("RIGHT",gear,"LEFT",-gap,0)
        for _,button in ipairs({lock,gear,candy}) do
            button:SetWidth(buttonWidth)
            local sealSize=compact and 15 or math.min(21,buttonWidth-1)
            button.sealStock:SetSize(sealSize,sealSize)
            button.seal:SetSize(sealSize,sealSize); button.sealHighlight:SetSize(sealSize+3,sealSize+3)
            button.rail:SetShown(not on); button.highlight:SetShown(not on)
            button.sealStock:SetShown(on); button.seal:SetShown(on); button.sealHighlight:SetShown(on)
            local iconSize=(on or compact) and 12 or 16
            button.icon:SetSize(iconSize,iconSize)
        end
        ui.paint(gear.icon,"SetVertexColor",on and "wrapperInk" or "hudInk")
        ui.paint(candy.icon,"SetVertexColor",on and "wrapperInk" or "hudInk")
        paintLock(v)
    end
    local height=on and H.wrapperHeaderHeight*u or 20
    local center=height/2
    header:SetPoint("LEFT",v.deck,"TOPLEFT",left*u,center)
    header:SetSize((right-left)*u,height)
    v.hoverArea:SetPoint("TOPLEFT",v.root,"TOPLEFT",math.min(0,left*u),0)
    v.hoverArea:SetPoint("BOTTOMRIGHT",v.root,"BOTTOMRIGHT",math.max(0,(right-l.width)*u),0)
    local inkY=on and (H.wrapperHeaderHeight-.36)*u-center or 0
    title:SetPoint("LEFT",header,"LEFT",textX-left*u+inset+badgeWidth,inkY)
    local shortName=badge and not v.isThumb and v.displayLayer==1 and H.layers[1].name
    H.fitWrapperTitle(title,label,room,on,shortName)
    local active=v.activeCaption==true
    v.foilTab:SetShown(foil and active)
    v.printMark:SetPoint("RIGHT",title,"LEFT",-2-badgeWidth,0)
    v.printMark:SetShown(mark)
    v.underline:SetShown(mark and active)
    if foil then
        v.foilHeaderX=textX-left*u+inset-cueWidth
        anchorFoilStop(v)
    end
    if mark then
        v.printMark:SetTexCoord(active and .5 or .75,active and .75 or 1,0,.5)
        local role=on and "wrapperInk" or "hudInk"
        ui.paint(v.printMark,"SetVertexColor",role)
        ui.paint(v.underline,"SetColorTexture",role)
        local width=title:GetWidth()
        v.underline:SetWidth(width>0 and width or math.ceil(title:GetStringWidth()))
    end
    lock:SetPoint("CENTER",v.deck,"TOPLEFT",lockX*u,center+inkY)
    lock:SetShown(not hideTools); gear:SetShown(not hideTools); candy:SetShown(not hideTools)
    local titleInk="hudInk"
    if on then titleInk="wrapperInk"
    elseif showFocus then titleInk=active and "hudAccent" or "hudMuted" end
    ui.paint(title,"SetTextColor",titleInk)
end

-- Snap previews can move Base or split off a whole set of modifiers
-- without changing any of the displayed layers.
function H.refreshGroupCaption(v,base)
    local lead=v==base or (not v.leftBar and not v.refillNeighbor and (not base or base.dockRoot~=v.dockRoot))
    local changed=v.stanceLead~=lead
    v.stanceLead=lead
    if v.displayLayer and (changed or v.layout.family=="tartarus") then styleCaption(v) end
end

local function headerTears(art)
    local left,right=art.leftBar or art.refillNeighbor,art.rightBar or art.thumbNeighbor
    local leftContinues=art.joinLeft and left and left.wrapped
    local rightContinues=art.joinRight and right and right.wrapped
    return not (art.wrappedLeft or leftContinues),not (art.wrappedRight or rightContinues)
end

-- Both sampler atlases pack the normal and open tips into two rows.
-- Keep the matching print coordinates for the temporary sealed area.
local function headerUV(art,tex,left,right,top,bottom,flat)
    -- Both atlases start the open-tip row halfway down. Each sampler row
    -- occupies half the sheet, versus a quarter in the keyboard atlas.
    local samplerBottom=top+2*(bottom-top)
    tex:SetTexCoord(left,right,top,flat and samplerBottom or bottom)
    tex.sealUV=tex.sealUV or {}
    tex.sealUV[1],tex.sealUV[2],tex.sealUV[3],tex.sealUV[4]=left,right,top,samplerBottom
end

local function placeWrapperHeader(art,palette,continuous)
    local l,u=art.layout,art.units
    local on=art.showArtwork and art.wrapped
    art.paperHeader=on
    if l.mouse then
        -- A single printed rail spans a snapped box. On a free end the
        -- paper tears away diagonally to reveal the folded tray beneath.
        local tornLeft,tornRight=headerTears(art)
        art.tornLeft,art.tornRight=tornLeft,tornRight
        art.leftFlap:SetShown(on and tornLeft)
        art.rightFlap:SetShown(on and tornRight)
        art.headerPaper:SetShown(on)
        if on then
            local left=art.wrappedLeft and -.32 or tornLeft and 1 or 0
            local right=l.width+(art.wrappedRight and .32 or tornRight and -1 or 0)
            art.headerPath=media..palette.artwork.."BoxRail.blp"
            art.headerPaper:SetTexture(art.headerPath)
            art.headerPaper:SetTexCoord(0,1,0,1)
            region(art.headerPaper,art.deck,left,-H.wrapperHeaderHeight,right-left,H.wrapperHeaderHeight+.01,u)
            for i,t in ipairs({art.leftFlap,art.rightFlap}) do
                if t:IsShown() then
                    local x=i==1 and 0 or l.width-1
                    t:SetTexture(media..palette.artwork.."Jacket.blp")
                    t:SetTexCoord((512+(i-1)*256+.5)/1024,(512+i*256-.5)/1024,256.5/512,383.5/512)
                    region(t,art.deck,x,-H.wrapperHeaderHeight,1,H.wrapperHeaderHeight+.01,u)
                end
            end
        end
        if art.header then styleCaption(art) end
        return
    end
    -- All Tartarus sections share the flat casting, including the wheel.
    local flat=l.family=="tartarus"
    local path=flat and ui.media..palette.artwork.."SamplerThumbHeader.blp"
        or ui.compactMedia..palette.artwork.."WrapperHeaderEnds.blp"
    if art.headerPath~=path then
        art.headerPath=path
        for _,part in ipairs({art.headerPaper,art.leftFlap,art.rightFlap}) do part:SetTexture(path) end
    end
    if art.thumbPaper then
        art.thumbPaper:SetShown(on and art.smoothRight)
        art.thumbPaper:SetTexture(path)
    end
    art.headerPaper:SetShown(on)
    local keyboard=l.family=="keyboard"
    local tornLeft,tornRight=headerTears(art)
    if continuous then tornLeft,tornRight=false,false end
    art.tornLeft,art.tornRight=tornLeft,tornRight
    art.leftFlap:SetShown(on and (art.wrappedLeft or tornLeft))
    art.rightFlap:SetShown(on and (art.wrappedRight or tornRight))
    local top=-H.wrapperHeaderHeight
    if on then
        local x=l.seam or 0
        local columns=l.dockPitch
        local outerLeft=keyboard and .021 or -H.samplerCuff
        local outerRight=keyboard and l.wrapWidth-.021 or l.width+H.samplerCuff
        local full=H.keyboardMold
        local origin=96/1024
        local cell=(800/1024)/(full.wrapWidth-2*full.seam)
        local first=tornLeft and 1 or 0
        local last=tornRight and columns-1 or columns
        local paperEnd=art.smoothRight and columns-l.thumbBar.width or last
        -- Each temporary segment draws above its left neighbor. The cast
        -- shoulder overlaps that neighbor by half a pixel. Extend the paper
        -- and its matching seal past that bleed, even at fractional scales.
        local bleed=continuous and 1/(u*math.max(.1,art.deck:GetEffectiveScale())) or 0
        local lead=art.joinLeft and bleed or 0
        local tail=art.joinRight and bleed or 0
        region(art.headerPaper,art.deck,x+first-lead,top,paperEnd-first+lead+tail,1,u)
        -- End each partial sampler strip on the same tear height as the
        -- start of the next strip. A thumb or wheel cut has a fractional pitch.
        local paperColumns=(flat and 5 or l.moldPitch)-(tornRight and 1 or 0)
        headerUV(art,art.headerPaper,origin+cell*first,origin+cell*paperColumns,0,.25,flat)
        if art.smoothRight then
            region(art.thumbPaper,art.deck,paperEnd,top,l.thumbBar.width,1,u)
            headerUV(art,art.thumbPaper,origin,origin+cell*5,0,.25,true)
        end
        if tornLeft then
            region(art.leftFlap,art.deck,x,top,1,1,u)
            headerUV(art,art.leftFlap,origin,origin+cell,.5,.75,flat)
        elseif art.wrappedLeft then
            region(art.leftFlap,art.deck,outerLeft,top,x-outerLeft,1,u)
            headerUV(art,art.leftFlap,0,origin,0,.25,flat)
        end
        if tornRight then
            region(art.rightFlap,art.deck,x+last,top,1,1,u)
            -- The torn keyboard atlas has a complete upward tear at column five.
            -- Refills and thumbs can have fractional widths, so sample that tip explicitly.
            local tip=l.moldPitch or 5
            headerUV(art,art.rightFlap,origin+cell*(tip-1),origin+cell*tip,.5,.75,flat)
        elseif art.wrappedRight then
            region(art.rightFlap,art.deck,x+columns,top,outerRight-x-columns,1,u)
            if keyboard and palette.id=="peppermintbark" and art.layoutID~="ansi" then
                headerUV(art,art.rightFlap,0,origin,.5,.75,flat)
            else
                headerUV(art,art.rightFlap,896/1024,1,0,.25,flat)
            end
        end
    end
    if art.header then styleCaption(art) end
end

-- The base of the printed title band crosses the top of the deck. Cover its
-- baked foil and molding until the moving fold actually reaches that height.
function H.setSamplerHeaderSeal(art,depth,flavor)
    local parts=art.sealParts
    if depth<=0 or not art.paperHeader then
        if art.headerSealed then
            for _,seal in pairs(parts) do seal:Hide() end
            art.headerSealed=nil
        end
        return
    end
    if not parts then parts={}; art.sealParts=parts end
    art.headerSealed=true
    for _,original in ipairs({art.headerPaper,art.leftFlap,art.rightFlap,art.thumbPaper}) do
        local seal=parts[original]
        if original:IsShown() then
            if not seal then
                seal=original:GetParent():CreateTexture(nil,"BACKGROUND",nil,2)
                ui.smoothTexture(seal)
                parts[original]=seal
            end
            if seal.flavor~=flavor then
                seal:SetTexture(media..flavor.."SamplerHeaderSeal.blp"); seal.flavor=flavor
            end
            local uv=original.sealUV
            local height=original:GetHeight()
            seal:SetPoint("TOPLEFT",original,"TOPLEFT",0,-(1-depth)*height)
            seal:SetSize(original:GetWidth(),depth*height)
            local span=uv[4]-uv[3]
            seal:SetTexCoord(uv[1],uv[2],uv[4]-span*depth,uv[4])
            seal:Show()
        elseif seal then seal:Hide() end
    end
end

-- Rows in the keyboard header atlas, packed by scripts/runtime_art.py.
-- Each half keyboard needs just the two printed strips, with filter padding.
-- Keep the full keyboard's original sampling area, including its faint edge.
local hemRow={left=192}
local function hemTexture(layout,flavor)
    if layout.family=="tartarus" then return media..flavor.."SamplerEnds.blp" end
    return ui.compactMedia..flavor..(hemRow[layout.artID] and "WrapperHeaderEnds.blp" or "TypingKeysFullEnds.blp")
end
local function placeHems(art)
    if art.layout.mouse then return end
    local l=art.layout
    local width=l.wrapWidth
    local height=H.moldHeight(l)
    for row,tex in ipairs({art.topHem,art.bottomHem}) do
        local bottom=row==2
        local anchor=bottom and art.bottomAnchor or art.deck
        local start,finish=0,width
        local u1,u2=.5,1
        if l.family=="keyboard" and (art.joinLeft or art.joinRight) then
            local offset=bottom and l.bottomStagger or 0
            start=art.joinLeft and (l.seam+offset) or .021
            finish=art.joinRight and (l.seam+offset+l.dockPitch)
                or l.wrapWidth-.021
            -- Sample a straight crimp inside the original cuff so the hem
            -- runs continuously across the joined, staggered chocolate.
            u1,u2=.6,.605
        end
        if l.family=="tartarus" then
            start=art.wrappedLeft and -H.samplerCuff or 0
            finish=l.width+(art.wrappedRight and H.samplerCuff or 0)
            region(tex,anchor,start,bottom and height-.065 or 0,finish-start,.065,art.units)
            tex:SetTexCoord(0,1,bottom and .98 or 0,bottom and 1 or .02)
        else
            local atlas=hemRow[l.artID]
            if atlas then
                local y=atlas+(bottom and 28 or 4)
                local span=height*(16/256)
                region(tex,anchor,start,bottom and height-span or 0,finish-start,span,art.units)
                tex:SetTexCoord(u1,u2,y/512,(y+16)/512)
            else
                region(tex,anchor,start,bottom and height/2 or 0,finish-start,height/2,art.units)
                tex:SetTexCoord(u1,u2,bottom and .75 or .5,bottom and 1 or .75)
            end
        end
    end
end
function H.samplerLip(kind,right,y)
    if kind=="J" then return 0 end
    local t=right and 1-y or y
    if kind=="O" then return (.055+.32*t+.05*math.sin(53*t)+.027*math.sin(103*t)) end
    return H.samplerFoldDepth(right,y)-H.samplerCuff
end

function H.foilSpan(art,continuousOnly)
    local layout=art.layout
    local palette=ui.paletteFor(art.deck)
    local bitten=not continuousOnly and H.hasBite(art,palette)
    -- Leave three quarters of a pitch free for the bite at the foot.
    -- The shallow cracker projects .115 pitches less to the right.
    local inset=palette.artwork=="Smores" and .115 or 0
    if layout.family=="tartarus" then
        local left=art.wrappedLeft and "W" or art.tornLeft and "O" or "J"
        local right=art.wrappedRight and "W" or art.tornRight and "O" or "J"
        return H.samplerLip(left,false,1),bitten and 5.30-inset or layout.width-H.samplerLip(right,true,1)
    end
    local seam=layout.seam+layout.bottomStagger
    local joinedLeft=art.joinLeft and (not continuousOnly or not art.tornLeft)
    local joinedRight=art.joinRight and (not continuousOnly or not art.tornRight)
    local start=joinedLeft and seam or seam-(art.wrappedLeft and .23 or .12)
    local finish=seam+layout.dockPitch+(joinedRight and 0 or art.wrappedRight and .23 or .1375)
    -- The peel atlas lands at the staggered bottom row. Ease the loose
    -- roll to the full width of a paperboard tray on exposed ends only.
    if bitten and not layout.extended then
        if H.biteSide(art,palette)=="left" then start=seam+.28
        else finish=seam+layout.dockPitch-.30 end
    elseif bitten then
        finish=layout.dockPitch-.07-inset
    elseif not continuousOnly and palette.paperboard then
        local a,b=H.paperboardEdges(layout)
        if not art.joinLeft and not art.wrappedLeft then start=a end
        if not art.joinRight and not art.wrappedRight then finish=b end
    end
    return start,finish
end

local function placeFoilRoll(art)
    if art.layout.mouse then return end
    local l=art.layout
    local visible=art.showArtwork and art.wrapped
    art.rollBody:SetShown(visible)
    local leftCap=art.wrappedLeft or art.tornLeft
    local rightCap=art.wrappedRight or art.tornRight
    art.rollLeft:SetShown(visible and leftCap); art.rollRight:SetShown(visible and rightCap)
    if not visible then return end
    local geometry=H.peelGeometry(art)
    if l.family=="tartarus" then
        if art.foilGeometry~="Sampler" then
            art.foilGeometry="Sampler"
            for _,texture in ipairs({art.rollLeft,art.rollBody,art.rollRight}) do texture:SetTexture(media.."FoilRollEnds") end
        end
    elseif geometry and art.foilGeometry~=geometry then
        art.foilGeometry=geometry
        local path=media.."PeelRest"..geometry
        art.rollLeft:SetTexture(path); art.rollBody:SetTexture(path); art.rollRight:SetTexture(path)
    end
    -- The short right-hand coil has a folded sliver inside the body
    -- cell. Stretch the solid foil only, so it meets its left neighbor.
    art.rollBody:SetTexCoord(geometry=="RightJO" and 88/512 or .125,.875,0,.5)
    local start,finish=H.foilSpan(art,false)
    local y,cap=H.moldHeight(l)-H.rollOverlap(l),.50
    region(art.rollLeft,art.deck,start,y,cap,rollHeight,art.units)
    H.setFoilTip(art.rollLeft,false)
    H.setFoilTip(art.rollRight,true)
    local bodyStart=start+(leftCap and cap or 0)
    local bodyEnd=finish-(rightCap and cap or 0)
    local overlap=.55/(art.units*math.max(.1,art.deck:GetEffectiveScale()))
    local startBleed=art.joinLeft and not leftCap and overlap or 0
    local endBleed=art.joinRight and not rightCap and overlap or 0
    region(art.rollBody,art.deck,bodyStart-startBleed,y,bodyEnd-bodyStart+startBleed+endBleed,rollHeight,art.units)
    region(art.rollRight,art.deck,finish-cap,y,cap,rollHeight,art.units)
end

-- Each outer cuff owns its print, even when both ends have the same
-- flavor. Internal snaps have neither a cuff nor a logo.
local function showWrapperStamps(art,palette)
    local stamp=media..H.brandStamp(palette.artwork)
    art.stampPath=stamp
    art.leftStamp:SetTexture(stamp)
    art.rightStamp:SetTexture(stamp)
    art.leftStamp:SetShown(art.wrappedLeft)
    art.rightStamp:SetShown(art.wrappedRight)
end

-- The four top cells of each jacket are keyed to the physical end of
-- the corresponding keyboard, with the same projected row pitch as the keys.
local function keyboardCuffs(art,left,right,palette)
    local d,u=art.layout,art.units
    local path=media..palette.artwork.."Jacket.blp"
    local cell=d.artID=="ansi" and 1 or 2
    local height=H.moldHeight(d)
    -- The print sits below the last step of the tear, above the foil rule
    -- at 90.2% of the face. The opposite fold narrows sooner on ANSI.
    local size=.86
    local east=d.artID=="left" and .90 or .82
    region(art.leftStamp,art.leftAnchor or art.deck,.39,height*.90-.09-size,size,size,u)
    region(art.rightStamp,art.rightAnchor or art.deck,d.wrapWidth-.34-east,.065,east,east,u)
    for i,t in ipairs({left,right}) do
        local side=i==2
        local column=side and cell or 0
        local span=2.75
        t:SetTexture(path)
        t:SetTexCoord((column*256+.5)/1024,((column+1)*256-.5)/1024,0,255.5/512)
        region(t,side and art.rightAnchor or art.leftAnchor or art.deck,
            side and d.wrapWidth-span or 0,0,span,height,u)
        t:SetShown((side and art.wrappedRight) or (not side and art.wrappedLeft))
    end
end

local function samplerCuffs(art,left,right,palette)
    local w,h,u=art.layout.width,H.moldHeight(art.layout),art.units
    local pro=art.layout.hardware=="SamplerV2Pro"
    local insetLeft,insetRight=H.samplerLeftJoin,H.samplerInset[2]
    region(left,art.leftAnchor or art.deck,-H.samplerCuff,-.35,H.samplerCuff+insetLeft,h+.35,u)
    region(right,art.rightAnchor or art.deck,w-insetRight,-.35,H.samplerCuff+insetRight,h+.35,u)
    -- Both keypad sections use a solid extension of the same casting.
    local y=pro and .5 or 0
    local stock=media..palette.artwork.."SamplerThumbEnd.blp"
    left:SetTexture(stock)
    left:SetTexCoord(.002,.498,y+.001,y+.499)
    if art.wrappedRight and art.layout.isRefill then
        -- A finger-only sleeve continues the finger mold, including
        -- the shadows of the last key and the edge of the front wall.
        local x=H.refillEndColumn(art.layout)+24
        right:SetTexture(media..palette.artwork.."BreakBacking.blp")
        right:SetTexCoord((x+.5)/1024,(x+39.5)/1024,256.5/512,511.5/512)
    else
        right:SetTexture(stock)
        right:SetTexCoord(.502,.998,y+.001,y+.499)
    end
    left:SetShown(art.showArtwork and art.wrappedLeft)
    right:SetShown(art.showArtwork and art.wrappedRight)
    -- Center the mark between the double crimp and the cut, keeping the
    -- lower sparkle and front fold clear on both four- and five-row stock.
    local size,padding=.72,.23
    region(art.leftStamp,art.leftAnchor or art.deck,-H.samplerCuff+padding,h*.82-size,size,size,u)
    region(art.rightStamp,art.rightAnchor or art.deck,w+H.samplerCuff-size-padding,.26,size,size,u)
    return art.wrappedLeft and insetLeft or 0,art.wrappedRight and insetRight or 0
end

-- The visible foot sits just inside the mold texture. The camera projects
-- each unit of depth in bars.py onto .385 units of screen height.
local function moldFoot(layout) return H.moldHeight(layout)-.025 end
local crackerWall=.27*.385
local function tabletPalette(v)
    if not v.layout.mouse and H.hasChocolateArtwork(v.artworkMode) then return ui.paletteFor(v.deck) end
end

-- Share the playable row contour between the outline, glow and slide.
local function perimeterBands(v)
    if v.perimeter and not v.perimeterDirty then return v.perimeter end
    local bands=v.perimeter or {}
    local layout=v.layout
    v.finishBands=nil
    local count=0
    local function band(left,right,top,base)
        bands[count+1],bands[count+2],bands[count+3],bands[count+4]=left,right,top,base
        count=count+4
    end
    if layout.rows then
        for _,keys in ipairs(layout.rows) do
            local first,last=keys.first,keys.last
            local gutter=(1-first.w)/2
            band(first.x-gutter,last.x+last.w+gutter,first.y-gutter,last.y+last.h+gutter)
        end
        -- Follow the face of the casting past the bottom row's bevels.
        -- The flat styles have no projected edge below their hit boxes.
        if H.hasChocolateArtwork(v.artworkMode) then
            -- Matte and opacity transitions still follow the exact key grid.
            local flat=v.gridBands or {}
            v.gridBands=flat
            for i=1,count do flat[i]=bands[i] end
            v.finishBands=flat
            -- The groove is offset from the key grid by the camera tilt.
            for i=1,count,4 do
                if layout.extended then bands[i+1]=bands[i]+layout.dockPitch end
                bands[i],bands[i+1]=bands[i]+.046,bands[i+1]+.046
                if i>1 then bands[i+2]=bands[i+2]+.074 end
                bands[i+3]=i+3==count and H.keyboardWallTop or bands[i+3]+.074
            end
        end
    else
        band(0,layout.width,0,layout.height)
    end
    -- The paperboard is flat through the printed lip. On the cracker
    -- both indicators turn down at the start of its shallow front wall.
    local palette=tabletPalette(v)
    if palette then
        if palette.paperboard then
            bands[count]=H.paperboardBottom(layout)
        elseif palette.artwork=="Smores" then
            bands[count]=moldFoot(layout)-crackerWall
        end
        if v.artworkMode=="unwrapped" then bands[3]=H.moldTop(layout,palette) end
    end
    for i=#bands,count+1,-1 do bands[i]=nil end
    v.perimeter=bands
    v.perimeterDirty=false
    return bands
end

-- Reuse the same regions while sliding and on mid-flight reversals.
local function focusTexture(frame,pool,index,asset,layer,role)
    local t=pool[index]
    if not t then
        t=frame:CreateTexture(nil,layer)
        ui.smoothTexture(t)
        t:SetTexture(media..asset)
        ui.paint(t,"SetVertexColor",role)
        pool[index]=t
    end
    t:Show()
    return t
end

-- Keep the cast shadows stationary while the foil slides past them. Each
-- five-column section uses the same projection as its tablet. At a join
-- the adjacent mold masks multiply, including across different flavors.
local sharedMolds={Caramel="DarkChocolate",Honeycomb="WhiteChocolate",Ube="WhiteChocolate",
    BirthdayCake="CookiesCream",Neapolitan="CookiesCream"}
local function grooveMask(frame,owner,index,file,x,top,width,height,units,layout,wide)
    local mask=owner[index]
    if not mask then
        mask=frame:CreateMaskTexture()
        ui.smoothTexture(mask)
        owner[index]=mask
    end
    local changed=mask.path~=file
    if changed then
        mask:SetTexture(file,"CLAMPTOWHITE","CLAMPTOWHITE")
        mask.path=file
    end
    if changed or mask.dx~=x or mask.unit~=units or mask.layout~=layout or mask.wide~=wide then
        region(mask,frame,x,top,width,height,units)
        if wide then
            mask:SetTexCoord(.25,.5,.5,1)
        else
            mask:SetTexCoord(layout.mirror and 1 or 0,layout.mirror and 0 or 1,0,1)
        end
        mask.dx,mask.unit,mask.layout,mask.wide=x,units,layout,wide
    end
    return mask
end

local function grooveMasks(v,frame)
    frame.cut=nil
    local d=v.layout
    if not H.hasChocolateArtwork(v.artworkMode) then return 0 end
    frame.keyboard=d.rows
    local top,width,height=-.25,7.5,5.75
    if d.mouse then top,width,height=0,d.width,6.4 end
    frame.maskWidth=width
    local masks=frame.grooves or {}
    frame.grooves=masks
    local pitch=d.dockPitch
    local member,offset=v,0
    while member.leftBar do member,offset=member.leftBar,offset-pitch end
    local shape=d.mouse and "Mouse" or d.rows and "Keys" or d.hardware=="SamplerV2Pro" and "Pro" or d.atlasCut and "Compact" or "Pad"
    local count=0
    repeat
        if member.showArtwork then
            local palette=ui.paletteFor(member.deck)
            local die=palette.artwork
            -- Anchor the silhouette to its casting, even mid-slide.
            local side=H.biteSide(member,palette)
            if side=="left" and not member.leftBar or side=="right" and not member.rightBar then
                local thin=die=="Smores" and "Thin" or ""
                local cut,x,y,w,h
                if d.extended then cut,x,y,w,h="Keys",d.dockPitch,2.25,2.5,3
                elseif not d.rows then cut,x,y,w,h="Pro",5.25,4.1,2.5,2
                elseif side=="left" then cut,x,y,w,h="Left",0,2.28,1.95,2.46
                elseif member.wrapped then cut,x,y,w,h="RightCorner",d.wrapWidth-1.86,-H.wrapperHeaderHeight,1.86,3.1
                else cut,x,y,w,h="Right",d.wrapWidth-1.86,0,1.86,2.3 end
                frame.cut=grooveMask(frame,frame,"bite",media.."Bite"..cut..thin..".blp",offset+x,y,w,h,v.units,d)
                frame.cut.top,frame.cut.limit,frame.cut.bottom=y,offset+x+w,y+h
            end
            local file=media.."Groove"..shape..(d.mouse or sharedMolds[die] or die)..".blp"
            local sections=d.moldPitch and d.moldPitch/5 or 1
            for j=1,sections do
                count=count+1
                local x=offset+(j-1)*5
                local wide=d.extended and j==sections
                local path=wide and media..die.."BreakBacking.blp" or file
                local span=wide and 9.5 or width
                local mask=grooveMask(frame,masks,count,path,x,top,span,height,v.units,d,wide)
                -- The decorative caps are the first row repeated one pitch
                -- higher. Only sample this copy above the playable row.
                mask.hasCrown=d.rows and member.wrapped
                if mask.hasCrown then
                    grooveMask(frame,mask,"crown",path,x,top-1,span,height,v.units,d,wide)
                end
            end
        end
        member,offset=member.rightBar,offset+pitch
    until not member
    return count
end

local function crossesBite(mask,x,y,w,h)
    return mask and x+w>mask.dx and x<mask.limit and y+h>mask.top and y<mask.bottom
end
local function clipBite(t,frame,x,y,w,h)
    local mask=frame.cut
    if not crossesBite(mask,x,y,w,h) then mask=nil end
    if mask==t.biteMask then return end
    if t.biteMask then t:RemoveMaskTexture(t.biteMask) end
    if mask then t:AddMaskTexture(mask) end
    t.biteMask=mask
end

local function shadowMasks(frame,count,x,y,w,h,crown)
    -- A long ANSI strip can cross three five-column sections during a
    -- slide. Limit the overlap test to the rows the strip actually spans,
    -- including both sides of a bend and the shadow below each key.
    local a,b,c
    local l,r=0,frame.maskWidth or 7.5
    if crown then y=y+1 end
    if w>7.5 and frame.keyboard then
        for _,row in ipairs(frame.keyboard) do
            local key=row.first
            if key.y-.08<y+h and key.y+key.h+.16>y then
                if l==0 then l=key.x-.08 end
                r=key.x+5.10
            end
        end
    end
    for i=1,count do
        local mask=frame.grooves[i]
        if crown then mask=mask.hasCrown and mask.crown end
        if mask and mask.dx+l<x+w and mask.dx+r+(mask.wide and 2 or 0)>x then
            if not a then a=mask elseif not b then b=mask else c=mask end
        end
    end
    return a,b,c
end

local function seatLight(t,frame,count,x,y,w,h,crown)
    local a,b,c=shadowMasks(frame,count,x,y,w,h,crown)
    if a==t.maskA and b==t.maskB and c==t.maskC then
        clipBite(t,frame,x,y,w,h)
        return
    end
    if t.maskA then t:RemoveMaskTexture(t.maskA) end
    if t.maskB then t:RemoveMaskTexture(t.maskB) end
    if t.maskC then t:RemoveMaskTexture(t.maskC) end
    clipBite(t,frame,x,y,w,h)
    if a then t:AddMaskTexture(a) end
    if b then t:AddMaskTexture(b) end
    if c then t:AddMaskTexture(c) end
    t.maskA,t.maskB,t.maskC=a,b,c
end

-- Each row joins the next with a pair of tangent arcs. Stretch only the
-- straight part of a corner so both half- and quarter-key jogs stay round.
-- All coordinates share one contour, including in-flight modifier slides.
local function placeContour(v,frame,lit,squareBottom)
    local bands=v.travelBands or perimeterBands(v)
    local pool=frame.lights or frame.ink
    local row=lit and 256 or frame.lights and 128 or 0
    local count,fills,shoulders=0,0,0
    local masks=grooveMasks(v,frame)
    -- Fill only the gaps between the contour tiles. No overlap means
    -- the floor has constant brightness right through the row changes.
    -- A full-width slide may already span three shadow masks, WoW's
    -- per-texture limit. Split long runs before adding a corner mask.
    local function splitRun(x,y,w,h,crown)
        if masks<=2 or w<=7.5 or not crossesBite(frame.cut,x,y,w,h) then return false end
        local _,_,third=shadowMasks(frame,masks,x,y,w,h,crown)
        return third~=nil
    end
    local function floor(x,y,w,h)
        if splitRun(x,y,w,h) then
            floor(x,y,w/2,h)
            floor(x+w/2,y,w/2,h)
            return
        end
        fills=fills+1
        local t=focusTexture(frame,frame.fill,fills,"BarGlow","ARTWORK","foilColor")
        region(t,frame,x,y,w,h,v.units)
        t:SetTexCoord(125/512,126/512,381/512,382/512)
        seatLight(t,frame,masks,x,y,w,h)
    end
    -- Columns are round, square, short step, long step. Use texel centers
    -- within the padded cells. Rotate a left-hand turn to get the right.
    local clipLeft,clipRight
    local function tile(col,x,y,w,h,flipX,flipY,straight,shoulder,crown)
        if (straight=="across" or straight=="inside") and splitRun(x,y,w,h,crown) then
            tile(col,x,y,w/2,h,flipX,flipY,straight,shoulder,crown)
            tile(col,x+w/2,y,w/2,h,flipX,flipY,straight,shoulder,crown)
            return
        end
        local u1=col*128+((straight=="across" or straight=="inside") and 125.5 or 1.5)
        local u2=col*128+126.5
        local v1=(straight=="down" or straight=="inside") and 125.5 or 1.5
        local v2=126.5
        if flipX then u1,u2=u2,u1 end
        if flipY then v1,v2=v2,v1 end
        if clipLeft and (x<clipLeft or x+w>clipRight) then
            local lo,hi=math.max(clipLeft,x),math.min(clipRight,x+w)
            if hi<=lo then return end
            local slope=(u2-u1)/w
            u1,u2=u1+(lo-x)*slope,u1+(hi-x)*slope
            x,w=lo,hi-lo
        end
        local t
        if shoulder then
            shoulders=shoulders+1
            frame.shoulder=frame.shoulder or {}
            t=focusTexture(frame,frame.shoulder,shoulders,"BarGlow","ARTWORK","foilColor")
        else
            count=count+1
            t=focusTexture(frame,pool,count,"BarGlow","ARTWORK","foilColor")
        end
        region(t,frame,x,y,w,h,v.units)
        t:SetTexCoord(u1/512,u2/512,(row+v1)/512,(row+v2)/512)
        seatLight(t,frame,masks,x,y,w,h,crown)
    end
    local turn,spread=.40,.32
    local size=turn+spread
    local function endRow(col,left,right,y,bottom)
        local top=y-(bottom and turn or spread)
        tile(col,left+turn,top,right-left-2*turn,size,false,bottom,"across")
        tile(col,left-spread,top,size,size,false,bottom)
        tile(col,right-turn,top,size,size,true,bottom)
    end
    local function bend(x,nextX,y,right)
        local step=nextX-x
        if step<0 then
            tile(3,nextX-spread,y-turn,-step+2*spread,2*turn,right,not right)
            return
        end
        tile(step<.375 and 2 or 3,x-spread,y-turn,step+2*spread,2*turn,right,right)
    end
    local n=#bands
    -- Continue the two sides and the recessed light behind the torn
    -- paper. There is no horizontal stroke across the exposed chocolate.
    local left,right,top=bands[1],bands[2],bands[3]
    local function extend(y,finish,crown)
        tile(0,left-spread,y,size,finish-y,false,false,"down",true,crown)
        tile(0,right-turn,y,size,finish-y,true,false,"down",true,crown)
        if lit then tile(0,left+turn,y,right-left-2*turn,finish-y,false,false,"inside",true,crown) end
    end
    local function upper(wrapped)
        if not wrapped then
            endRow(0,left,right,top,false)
        elseif v.layout.rows then
            local split=v.layout.rows[1].first.y-(1-v.layout.rows[1].first.w)/2
            extend(-H.wrapperHeaderHeight,split,true)
            extend(split,top+turn)
        else
            -- The Tartarus has solid chocolate above its keys.
            extend(-H.wrapperHeaderHeight,top+turn)
        end
    end
    if v.layout.mouse then
        upper(false)
    elseif v.leftBar or v.rightBar then
        -- The halo can span wrapped and bare bars. Split only at
        -- changes of paper so the extension never paints into open air.
        local member,x=v,v.layout.seam or 0
        local pitch=v.layout.dockPitch
        while member.leftBar do member,x=member.leftBar,x-pitch end
        clipLeft=left-spread
        repeat
            local nextBar=member.rightBar
            x=x+pitch
            if not nextBar or member.wrapped~=nextBar.wrapped then
                clipRight=nextBar and x or right+spread
                if clipRight>clipLeft then upper(member.wrapped) end
                clipLeft=math.max(clipLeft,clipRight)
            end
            member=nextBar
        until not member or clipLeft>=right+spread
        clipLeft,clipRight=nil,nil
    else
        upper(v.wrapped)
    end
    for i=1,n,4 do
        local left,right,top,base=bands[i],bands[i+1],bands[i+2],bands[i+3]
        tile(0,left-spread,top+turn,size,base-top-2*turn,false,false,"down")
        tile(0,right-turn,top+turn,size,base-top-2*turn,true,false,"down")
        if lit then floor(left+turn,top+turn,right-left-2*turn,base-top-2*turn) end
        if i+4<=n then
            bend(left,bands[i+4],base,false)
            bend(right,bands[i+5],base,true)
            if lit then floor(bands[i+4]+spread,base-turn,math.min(right,bands[i+5])-bands[i+4]-2*spread,2*turn) end
        end
    end
    endRow(squareBottom and 1 or 0,bands[n-3],bands[n-2],bands[n],true)
    for i=count+1,#pool do pool[i]:Hide() end
    if frame.shoulder then
        for i=shoulders+1,#frame.shoulder do frame.shoulder[i]:Hide() end
    end
    if frame.fill then
        for i=fills+1,#frame.fill do frame.fill[i]:Hide() end
    end
    frame.dirty=false
end

local function placeBarOutline(v,force)
    local frame=v.barOutline
    -- Match the glow where it continues down the wall. A steady glow
    -- still lights the wall, while zero intensity leaves the stroke alone.
    local palette=tabletPalette(v)
    local square=H.live.barGlow and H.live.glowIntensity>0 and not (palette and palette.paperboard)
    if force or frame.dirty or frame.squareBottom~=square then
        placeContour(v,frame,false,square)
        frame.squareBottom=square
    end
    frame:SetAlpha(H.live.outlineStrength)
end

-- The bent reflection is measured up from the actual foot of the mold.
-- The Tartarus controls reach farther down the casting than keyboard keys.
local function placeGlowReflections(v,palette)
    local frame=v.barGlow
    local count=0
    local function reflect(x,y,w,h,u1,u2,v1,v2,alpha)
        count=count+1
        local t=focusTexture(frame,frame.reflections,count,"BarGlowRelief","ARTWORK","foilColor")
        region(t,frame,x,y,w,h,v.units)
        t:SetTexCoord(u1/128,u2/128,v1/128,v2/128)
        clipBite(t,frame,x,y,w,h)
        t:SetAlpha(alpha)
    end
    if palette then
        local row=palette.artwork=="Smores" and 1 or 0
        local bands=v.travelBands or perimeterBands(v)
        local n=#bands
        local left,right,bottom=bands[n-3],bands[n-2],bands[n]
        local dest=perimeterBands(v)
        local depth=moldFoot(v.layout)-bottom
        local top,base=row*32+.5+(.60-depth)*40,row*32+31.5
        local light=.94
        reflect(left-.5,bottom,1,depth+.175,.5,64,top,base,light)
        reflect(left+.5,bottom,right-left-1,depth+.175,63.5,64.5,top,base,light)
        reflect(right-.5,bottom,1,depth+.175,64,127.5,top,base,light)

        -- Right-hand bevels only exist on the open end of a keyboard.
        -- Keep the glints on that physical edge as the focus comes and goes.
        if v.layout.rows then
            local outer=v
            while outer.rightBar do outer=outer.rightBar end
            local dx=v.wallAfter or 0
            local strength=1-math.abs(bands[2]-dest[2]-dx)/.5
            if strength>0 and not outer.wrappedRight then
                for i=1,n,4 do
                    reflect(dest[i+1]+dx,dest[i+2],31/64,dest[i+3]-dest[i+2],
                        row*32+.5,row*32+31.5,96.5,127.5,strength)
                end
            end
        end
    end
    for i=count+1,#frame.reflections do frame.reflections[i]:Hide() end
end

local function placeBarGlow(v)
    local palette=tabletPalette(v)
    local flat=palette and palette.paperboard
    placeContour(v,v.barGlow,H.hasChocolateArtwork(v.artworkMode),not flat)
    -- Always clear any wall reflections left by the previous flavor.
    placeGlowReflections(v,not flat and palette)
end

-- Slider drags only change the light. Leave the slide, keys and bindings alone.
function H.refreshBarLighting()
    if not H.live then return end
    H.snapshotBarLighting(H.live)
    for _,v in ipairs(views) do
        if v.barOutline:IsVisible() then placeBarOutline(v) end
        if v.barGlow then v.barGlow:SetAlpha(H.live.glowIntensity) end
    end
end

local function makeBarGlow(deck)
    local glow=CreateFrame("Frame",nil,deck)
    glow:SetAllPoints(deck); glow:EnableMouse(false)
    glow:SetFrameLevel(deck:GetFrameLevel()+7)
    glow.lights,glow.reflections,glow.fill={},{},{}
    glow.dirty=true; glow:Hide()
    return glow
end

-- Snapped decks share an effective scale. Animate the foil in header space
-- and the perimeter in deck space so each corner meets its own wrapper or seam.
local focusSlides={}
local focusSlideDuration=.20
local slideFinish
local function movingFinish()
    return H.live.inactive<1 or H.live.matte and H.live.matteIntensity>0
end

local function anchorOffset(from,to)
    local ax,ay,bx,by=from:GetLeft(),from:GetTop(),to:GetLeft(),to:GetTop()
    if ax and ay and bx and by then return ax-bx,ay-by end
end

local function repaintPerimeter(v)
    if v.barOutline:IsShown() then placeBarOutline(v,true) else v.barOutline.dirty=true end
    if v.barGlow then
        if v.barGlow:IsShown() then placeBarGlow(v) else v.barGlow.dirty=true end
    end
end

local function finishFocusSlide(s)
    if s.from then
        if s.movingFinish then slideFinish(s,false) end
        local v=s.owner
        v.foilStop:SetScript("OnUpdate",nil)
        placeFoilTab(v,0,0)
        if v.travelBands then
            v.travelBands=nil
            repaintPerimeter(v)
        end
    end
    s.from=nil; s.x,s.y=0,0
end

local function placeFocusSlide(s,remaining)
    local v=s.owner
    s.x,s.y=s.startX*remaining,s.startY*remaining
    placeFoilTab(v,s.x,s.y)
    if s.perimeter then
        local dest=perimeterBands(v)
        for i=1,#dest do s.bands[i]=dest[i]+(s.startBands[i]-dest[i])*remaining end
        for i=#s.bands,#dest+1,-1 do s.bands[i]=nil end
        v.travelBands=s.bands
        repaintPerimeter(v)
        if movingFinish() then slideFinish(s,true) end
    end
end

local function advanceFocusSlide(frame,elapsed)
    local s=frame.transition
    s.elapsed=s.elapsed+elapsed
    if s.elapsed>=focusSlideDuration or s.from.dockRoot~=s.owner.dockRoot then
        finishFocusSlide(s); return
    end
    placeFocusSlide(s,(1-s.elapsed/focusSlideDuration)^2)
end

local function focusBarIndicators(target)
    if not target then
        for _,s in pairs(focusSlides) do finishFocusSlide(s); s.owner=nil end
        return
    end
    local id=target.layoutID
    if not focusSlides[id] then focusSlides[id]={x=0,y=0,startBands={},bands={}} end
    local s=focusSlides[id]
    local finish=movingFinish()
    local perimeter=H.live.barOutline or H.live.barGlow or finish
    if hudPeeling or not (target and target.multipleBars and (H.live.foil or perimeter)) then target=nil end
    local old=s.owner
    if s.from and s.from.dockRoot~=old.dockRoot then finishFocusSlide(s) end
    if target==old then
        if s.from and s.perimeter and (finish or s.movingFinish) then slideFinish(s,finish) end
        return
    end
    local x,y,slidePerimeter
    if old and target and old.root:IsVisible() and target.root:IsVisible() and old.dockRoot and old.dockRoot==target.dockRoot then
        x,y=anchorOffset(old.foilStop,target.foilStop)
        if x then x,y=x+s.x,y+s.y end
        if perimeter then
            local dx,dy=anchorOffset(old.deck,target.deck)
            if dx then
                -- Capture the contour currently on screen, including a partial
                -- slide. A reversal can start between two different silhouettes.
                local source=old.travelBands or perimeterBands(old)
                dx,dy=dx/target.units,-dy/target.units
                for i=1,#source,4 do
                    s.startBands[i],s.startBands[i+1]=source[i]+dx,source[i+1]+dx
                    s.startBands[i+2],s.startBands[i+3]=source[i+2]+dy,source[i+3]+dy
                end
                slidePerimeter=true
            end
        end
    end
    finishFocusSlide(s)
    s.owner=target
    if slidePerimeter or (x and (math.abs(x)>.01 or math.abs(y)>.01)) then
        s.from,s.elapsed=old,0
        s.startX,s.startY=x or 0,y or 0
        s.perimeter=slidePerimeter
        placeFocusSlide(s,1)
        target.foilStop.transition=s
        target.foilStop:SetScript("OnUpdate",advanceFocusSlide)
    end
end

-- Each side print includes the chocolate exposed by the tear. Leave that
-- casting below the light and repeat only the paper and foil above it.
local function paperEdge(face,source,maskPath)
    if not face or not source:IsShown() then return end
    local mask=face.cuffMask
    face:ClearAllPoints()
    face:SetPoint(source:GetPoint(1))
    face:SetSize(source:GetWidth(),source:GetHeight())
    face:SetTexture(source:GetTexture())
    face:SetTexCoord(source:GetTexCoord())
    mask:SetTexture(maskPath,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    -- A cropped mask atlas can stamp a neighboring tear halfway down
    -- the sleeve. Only the printed face needs the source atlas coordinates.
    face:Show()
end

function H.paintBarEnds(art,palette)
    art.paintedBiteSide=H.biteSide(art,palette)
    placeWrapperHeader(art,palette)
    if art.paperPlane then art.leftPaper:Hide(); art.rightPaper:Hide() end
    -- A neighboring die can change under a stationary indicator.
    if art.barOutline then
        if art.leftBar and art.leftBar.barOutline then repaintPerimeter(art.leftBar) end
        if art.rightBar and art.rightBar.barOutline then repaintPerimeter(art.rightBar) end
        art.perimeterDirty=true
        art.barOutline.dirty=true
        if art.barOutline:IsShown() then placeBarOutline(art) end
    end
    if art.barGlow then
        art.barGlow.dirty=true
        if art.barGlow:IsShown() then placeBarGlow(art) end
    end
    H.paintConfection(art,palette)
    if art.layout.mouse then
        for _,k in ipairs({"shell","rightShell","endRight","cutLeft","topHem","bottomHem","leftStamp","rightStamp","rollLeft","rollRight","rollBody"}) do art[k]:Hide() end
        art.endPath=nil
        return
    end
    placeFoilRoll(art)
    -- The complete tablet already has its own silhouette. Drawing the old
    -- flat shell underneath creates a square halo on the stepped edges.
    if not art.wrapped then
        for _,k in ipairs({"shell","rightShell","endRight","cutLeft","topHem","bottomHem","leftStamp","rightStamp"}) do art[k]:Hide() end
        art.endPath=nil
        return
    end
    local sampler=art.layout.family=="tartarus"
    local name=hemTexture(art.layout,palette.artwork)
    if art.endPath~=name then
        art.endPath=name
        art.cutLeft:SetTexture(name); art.endRight:SetTexture(name)
        art.topHem:SetTexture(name); art.bottomHem:SetTexture(name)
    end
    showWrapperStamps(art,palette)

    if sampler then
        local complete=H.layouts[art.layoutID]
        local x,w=art.layout.atlasOffset,art.layout.width
        local left,right=samplerCuffs(art,art.cutLeft,art.endRight,palette)
        -- On a right wrap the old flat underlay otherwise sticks out
        -- beyond the bevel on the exposed left edge.
        if art.layout.isRefill and not art.joinLeft then left=H.samplerLeftJoin end
        if H.hasBite(art,palette) then right=w-H.biteStart end
        local paper=art.layout.hardware=="SamplerV2Pro" and "SamplerV2ProPaper" or "SamplerPaper"
        paperEdge(art.leftPaper,art.cutLeft,media..paper.."Left.blp")
        paperEdge(art.rightPaper,art.endRight,media..paper.."Right.blp")
        local split=art.layout.atlasCut or w/2
        local skip=art.layout.atlasSkip or 0
        region(art.shell,art.deck,left,0,split-left,art.layout.height,art.units)
        region(art.rightShell,art.deck,split,0,w-split-right,art.layout.height,art.units)
        art.shell:SetTexCoord((x+left)/complete.width,(x+split)/complete.width,0,1)
        art.rightShell:SetTexCoord((x+split+skip)/complete.width,(x+w-right+skip)/complete.width,0,1)
        art.shell:SetShown(art.showArtwork); art.rightShell:SetShown(art.showArtwork)
        for _,hem in ipairs({art.topHem,art.bottomHem}) do
            hem:SetTexture(media..palette.artwork.."SamplerStock.blp")
            hem:SetShown(art.showArtwork and art.wrappedLeft and art.wrappedRight)
        end
        placeHems(art)
        return
    end
    -- The projected mold already contains each inner seam and exposed
    -- outer edge. Only the free wrapped ends need pieces of the jacket.
    art.cutLeft:Hide();art.rightShell:Hide()
    keyboardCuffs(art,art.shell,art.endRight,palette)
    paperEdge(art.leftPaper,art.shell,media.."JacketPaperLeft.blp")
    paperEdge(art.rightPaper,art.endRight,media.."JacketPaperRight.blp")
    local both=art.showArtwork and art.wrappedLeft and art.wrappedRight
    art.topHem:SetShown(both); art.bottomHem:SetShown(both)
end
-- One-sided wrappers start under the same intact sheet as a fully wrapped
-- bar. Only add the missing end. Its anchor is independent of the working
-- keys, title controls, permanent cuff and the roll that stays on screen.
function H.preparePeelEnd(v,peel,side)
    local art=side=="right" and v.thumbNeighbor or v
    local key=side.."End"
    local cap=v.peelRegions[key]
    if not cap then
        local deck=CreateFrame("Frame",nil,v.deck)
        deck:EnableMouse(false)
        cap={deck=deck,textures={},showArtwork=true,wrapped=true}
        v.peelRegions[key]=cap
        for _,name in ipairs({"shell","endRight","headerPaper","leftFlap","rightFlap","leftStamp","rightStamp"}) do
            local stamp=name=="leftStamp" or name=="rightStamp"
            local t=deck:CreateTexture(nil,stamp and "OVERLAY" or "BACKGROUND",nil,1)
            ui.smoothTexture(t)
            cap[name]=t
            cap.textures[#cap.textures+1]=t
        end
    end
    for _,t in ipairs(cap.textures) do t:Hide() end
    local d,u,palette=art.layout,art.units,ui.paletteFor(art.deck)
    local right=side=="right"
    cap.art,cap.breakEnd,cap.layout,cap.units=art,side,d,u
    cap.layoutID,cap.moldID=art.layoutID,art.moldID
    cap.wrappedLeft,cap.wrappedRight=not right,right
    cap.joinLeft,cap.joinRight=right,not right
    cap.deck:SetFrameLevel((art.paperPlane or art.deck):GetFrameLevel()+1)
    cap.deck:SetPoint("TOPLEFT",art.deck,"TOPLEFT",0,0)
    cap.deck:SetSize(d.wrapWidth*u,H.moldHeight(d)*u)
    cap.deck:SetAlpha(1)
    local flat=d.family=="tartarus"
    if flat then samplerCuffs(cap,cap.shell,cap.endRight,palette)
    else keyboardCuffs(cap,cap.shell,cap.endRight,palette) end
    -- A regular keyboard keeps the solid end under the departing paper.
    -- Reused pieces must drop this cutout again for a full breakaway.
    local mask=cap[side.."Mask"]
    if peel.bite and d.rows and not d.extended then
        if not mask then
            local paper=right and cap.endRight or cap.shell
            mask=cap.deck:CreateMaskTexture()
            mask:SetAllPoints(paper)
            paper:AddMaskTexture(mask)
            cap[side.."Mask"]=mask
        end
        mask:SetTexture(media..(right and "JacketPaperRight.blp" or "JacketPaperLeft.blp"))
    elseif mask then
        mask:SetTexture("Interface\\Buttons\\WHITE8X8")
    end
    showWrapperStamps(cap,palette)
    placeWrapperHeader(cap,palette,true)
    -- Fill the one column where the resting header curls away. Reveal
    -- that tear again as soon as the end breaks free.
    local x=right and d.dockPitch-1 or 0
    local i=right and (d.moldPitch or 5)-1 or 0
    local cell=(800/1024)/(H.keyboardMold.wrapWidth-2*H.keyboardMold.seam)
    region(cap.headerPaper,cap.deck,(d.seam or 0)+x,-H.wrapperHeaderHeight,1,1,u)
    headerUV(cap,cap.headerPaper,96/1024+cell*i,96/1024+cell*(i+1),0,.25,flat)
    H.printEdges(cap,palette,cap.deck)
    cap.deck:Show()
    peel.ends[#peel.ends+1]=cap
end

-- Only decorative regions move. The real bare mold, keys and their secure
-- buttons stay at their final positions for the entire reveal.
function H.prepareUnwrapStock(v,peel)
    local frame=peel.frame
    local regions=peel.regions or v.peelRegions
    local stock=regions.stock
    if not stock then
        stock={textures={},deck=CreateFrame("Frame",nil,frame)}
        regions.stock=stock
        stock.deck:EnableMouse(false)
        if v.titleGroup then
            stock.titleGroup=makeTitleGroup(frame)
        end
        stock.bottomAnchor=CreateFrame("Frame",nil,frame)
        stock.bottomAnchor:EnableMouse(false); stock.bottomAnchor:SetSize(1,1)
        for _,name in ipairs({"shell","endRight","topHem","bottomHem","headerPaper","leftFlap","rightFlap","leftStamp","rightStamp"}) do
            local stamp=name=="leftStamp" or name=="rightStamp"
            local isTitle=name=="headerPaper" or name=="leftFlap" or name=="rightFlap"
            local parent=isTitle and stock.titleGroup or frame
            local tex=parent:CreateTexture(nil,stamp and "OVERLAY" or "BACKGROUND",nil,
                (stamp or isTitle) and 1 or name:find("Hem") and -3 or (name=="shell" or name=="endRight") and -2 or 0)
            ui.smoothTexture(tex)
            stock[name]=tex
            stock.textures[#stock.textures+1]=tex
        end
        for _,name in ipairs({"left","right"}) do
            local piece=name=="left" and stock.shell or stock.endRight
            local anchor=CreateFrame("Frame",nil,frame)
            anchor:EnableMouse(false); anchor:SetSize(1,1)
            stock[name.."Anchor"]=anchor
            local mask=frame:CreateMaskTexture()
            mask:SetAllPoints(piece)
            piece:AddMaskTexture(mask)
            stock[name.."Mask"]=mask
        end
    end
    local l,u,palette=v.layout,v.units,ui.paletteFor(v.deck)
    stock.units,stock.layout,stock.layoutID,stock.moldID=u,l,v.layoutID,v.moldID
    stock.showArtwork,stock.wrapped=true,true
    stock.joinLeft,stock.joinRight=v.joinLeft,v.joinRight
    stock.wrappedLeft,stock.wrappedRight=not v.joinLeft,not v.joinRight
    stock.smoothRight=peel.lid and v.thumbNeighbor and not v.thumbNeighbor.paperHeader
    if stock.smoothRight then
        local w=l.width+v.thumbNeighbor.layout.width
        stock.layout={family=l.family,artID=l.artID,atlasCut=l.atlasCut,atlasSkip=l.atlasSkip,width=w,wrapWidth=w,dockPitch=w,height=l.height,
            thumbBar=l.thumbBar,hardware=l.hardware}
        stock.joinRight,stock.wrappedRight=false,true
    end
    if stock.smoothRight and not stock.thumbPaper then
        stock.thumbPaper=(stock.titleGroup or frame):CreateTexture(nil,"BACKGROUND",nil,1)
        ui.smoothTexture(stock.thumbPaper)
        stock.textures[#stock.textures+1]=stock.thumbPaper
    end
    stock.deck:SetSize(stock.layout.wrapWidth*u,H.moldHeight(l)*u)
    -- The title band and both chocolate cuffs depart from the fixed keys.
    -- Only the lower hem rides down with the spent coil on the peel frame.
    for _,anchor in ipairs({stock.deck,stock.leftAnchor,stock.rightAnchor}) do
        anchor:SetPoint("TOPLEFT",v.deck,"TOPLEFT",0,0)
    end
    stock.bottomAnchor:SetPoint("TOPLEFT",frame,"TOPLEFT",0,peel.lid and 0 or -H.wrapperHeaderHeight*u)
    if peel.lid then
        local white="Interface\\Buttons\\WHITE8X8"
        stock.leftMask:SetTexture(white); stock.rightMask:SetTexture(white)
        samplerCuffs(stock,stock.shell,stock.endRight,palette)
        for _,hem in ipairs({stock.topHem,stock.bottomHem}) do
            hem:SetTexture(media..palette.artwork.."SamplerStock.blp"); hem:Show()
        end
    else
        -- A bare bar can have a left bite if its far neighbor is right wrapped.
        local keep=not l.extended and peel.biteSide
        local white="Interface\\Buttons\\WHITE8X8"
        stock.leftMask:SetTexture(keep=="left" and media.."JacketPaperLeft.blp" or white)
        stock.rightMask:SetTexture(keep=="right" and media.."JacketPaperRight.blp" or white)
        keyboardCuffs(stock,stock.shell,stock.endRight,palette)
        local path=hemTexture(l,palette.artwork)
        for _,hem in ipairs({stock.topHem,stock.bottomHem}) do hem:SetTexture(path); hem:Show() end
    end
    placeHems(stock)
    placeWrapperHeader(stock,palette,true)
    H.printEdges(stock,palette,frame,v.showArtwork and H.moldTop(l,palette))
    showWrapperStamps(stock,palette)
    peel.stock=stock
    if stock.titleGroup then
        stock.titleGroup:SetFrameLevel(frame:GetFrameLevel()); stock.titleGroup:SetShown(v.titleGroup:IsShown())
    end
    if v.header then
        v.captionStock=stock
        stock.headerLevel=v.header:GetFrameLevel()
        stock.lockLevel=v.arrange:GetFrameLevel()
        stock.gearLevel=v.settingsButton:GetFrameLevel()
        stock.flavorLevel=v.flavorButton:GetFrameLevel()
        -- The title and its clickable controls print above the closed label,
        -- including the highest member of an eight-bar panorama.
        local level=frame:GetFrameLevel()+#H.layers
        v.header:SetFrameLevel(level)
        v.arrange:SetFrameLevel(level+1)
        v.settingsButton:SetFrameLevel(level+1)
        v.flavorButton:SetFrameLevel(level+1)
        styleCaption(v)
    elseif v.isSettingsPreview then
        if not stock.caption then
            stock.caption=font(stock.titleGroup or frame,15,"LEFT",0,0)
            stock.caption:SetJustifyH("LEFT"); stock.caption:SetWordWrap(false)
        end
        stock.caption:SetPoint("LEFT",stock.deck,"TOPLEFT",((l.seam or 0)+.14)*u,.54*u)
        local layer=v.previewLayer or (v.settings and H.widgetHome(H.viewSettings(v.layoutID),v.settings)) or 1
        local name=l.isThumb and L("Thumb bar") or H.layerName(layer,H.currentStance())
        H.fitWrapperTitle(stock.caption,name,l.dockPitch*u,true)
        ui.paint(stock.caption,"SetTextColor","wrapperInk")
        stock.caption:Show()
    end
end

function H.releaseUnwrapCaption(v)
    local stock=v.captionStock
    if stock then
        v.captionStock=nil
        v.header:SetFrameLevel(stock.headerLevel)
        v.arrange:SetFrameLevel(stock.lockLevel)
        v.settingsButton:SetFrameLevel(stock.gearLevel)
        v.flavorButton:SetFrameLevel(stock.flavorLevel)
        styleCaption(v)
    end
end

function H.setBarJoins(art,left,right)
    left,right=not not left,not not right
    -- A new snap on the far end changes the lighting span even when this
    -- member still has the same neighbors.
    local shifted=false
    if art.layout.rows or art.layout.family=="tartarus" then
        -- Measure in key pitches. The thumb bar and a compact refill have
        -- different widths, even though they share the same casting.
        local before,after=0,0
        local at=art.leftBar or art.refillNeighbor
        while at do before=before+at.layout.dockPitch; at=at.leftBar end
        at=art
        while at.rightBar do
            at=at.rightBar
            after=after+at.layout.dockPitch
        end
        local thumb=at.thumbNeighbor~=nil or art.layout.isThumb==true
        if at.thumbNeighbor then after=after+at.layout.thumbBar.width end
        shifted=before~=art.wallBefore or after~=art.wallAfter or thumb~=art.wallThumb
        art.wallBefore,art.wallAfter,art.wallThumb=before,after,thumb
    end
    if shifted then H.stopBiteRecoil(art) end
    if art.joinLeft~=left or art.joinRight~=right then
        ui.setBarEnds(art.deck,art,art.styleBar,left,right)
        placeHems(art)
    elseif shifted and art.showArtwork then
        H.paintConfection(art,ui.paletteFor(art.deck))
    end
end
function H.deviceArt(deck,art,layout,units,settings)
    art.deck,art.layout,art.layoutID,art.units=deck,layout,art.previewLayoutID or art.deviceLive and art.deviceLive.id or H.db.layout,units
    art.moldID=layout.artID or art.layoutID
    local half=layout.width/2
    for _,t in ipairs({art.shell,art.cutLeft}) do region(t,deck,0,0,half,layout.height,units) end
    region(art.rightShell,deck,half,0,half,layout.height,units)
    region(art.endRight,deck,half,0,layout.wrapWidth-half,layout.height,units)
    art.shell:SetTexCoord(0,.5,0,1); art.rightShell:SetTexCoord(.5,1,0,1)
    art.cutLeft:SetTexCoord(0,.5,0,.5)
    for _,t in ipairs({art.shell,art.rightShell}) do
        ui.tintHardware(t,"hardware")
        if layout.family=="tartarus" then ui.setHardwareTexture(t,layout.hardware or artFiles[layout.artID or art.layoutID],layout.hardware and "print") end
    end
    ui.setBarEnds(deck,art,settings,false,false)
    H.paintBarEnds(art,ui.paletteFor(deck)); placeHems(art)
end
function H.updateJoinedWrapper(v)
    if not (v.joinLeft or v.joinRight) then return end
    local mouse=v.layout.mouse
    if not v.endPath and not (mouse and v.paperHeader) then return end
    local left,right=v,v
    local before,after=0,0
    local neighbor=left.leftBar or left.refillNeighbor
    while neighbor and neighbor.wrapped do
        before=before+1
        left=neighbor; neighbor=left.leftBar or left.refillNeighbor
    end
    neighbor=right.rightBar or right.thumbNeighbor
    while neighbor and neighbor.wrapped do
        after=after+1
        right=neighbor; neighbor=right.rightBar or right.thumbNeighbor
    end
    if mouse then
        -- The adjacent plate can finish changing style after this one.
        -- Resolve tears now and sample a single rail over all joined boxes.
        local tornLeft,tornRight=headerTears(v)
        if v.tornLeft~=tornLeft or v.tornRight~=tornRight then
            placeWrapperHeader(v,ui.paletteFor(v.deck))
        end
        local span=before+1+after
        v.headerPaper:SetTexCoord(before/span,(before+1)/span,0,1)
        return
    end
    local hem=v.showArtwork and v.wrapped and left.wrappedLeft and right.wrappedRight
    v.topHem:SetShown(hem); v.bottomHem:SetShown(hem)
    if v.paperHeader then
        local tornLeft,tornRight=headerTears(v)
        if v.tornLeft~=tornLeft or v.tornRight~=tornRight then
            local palette=ui.paletteFor(v.deck)
            placeWrapperHeader(v,palette)
            H.paintConfection(v,palette)
            placeFoilRoll(v)
        end
    end
end

function H.updateWrapHems()
    for _,v in ipairs(views) do
        if v.root:IsShown() and v.refillNeighbor and not v.deviceLive.thumbFollow then ui.showDeviceLayer(v.root,0) end
    end
    for _,v in ipairs(views) do
        if v.root:IsShown() then
            -- All neighbors now have their final wrapper. The far right
            -- end can change the bite on an otherwise unchanged left bar.
            if v.layout.rows and not v.layout.extended and not v.joinLeft and v.joinRight then
                local p=ui.paletteFor(v.deck)
                if v.paintedBiteSide~=H.biteSide(v,p) then H.paintBarEnds(v,p) end
            end
            H.updateJoinedWrapper(v)
        end
    end
end

local function titleButton(root,level,icon)
    local button=CreateFrame("Button",nil,root)
    button:SetFrameLevel(level)
    button:SetSize(24,20)
    button.rail=texture(button,"BACKGROUND","rail")
    button.highlight=texture(button,"HIGHLIGHT","highlight")
    button.sealStock=printedRegion(button,0,.5,0,1)
    button.sealStock:SetPoint("CENTER"); button.sealStock:SetSize(21,21)
    button.seal=button:CreateTexture(nil,"BORDER")
    button.sealHighlight=button:CreateTexture(nil,"HIGHLIGHT")
    for _,stamp in ipairs({button.seal,button.sealHighlight}) do
        stamp:SetTexture(media.."WrapperSeal"); stamp:SetPoint("CENTER")
        ui.paint(stamp,"SetVertexColor","wrapperInk")
    end
    button.seal:SetSize(21,21); button.sealHighlight:SetSize(24,24)
    button.icon=button:CreateTexture(nil,"ARTWORK")
    button.icon:SetTexture(media..icon); button.icon:SetSize(16,16); button.icon:SetPoint("CENTER")
    return button
end

local function sharedFlavorSelected(choice)
    return H.sharedFlavor()==choice.id
end
local function chooseSharedFlavor(choice)
    H.selectTheme(choice.id)
    H.refreshEditor("style")
end
local function flavorTooltip(tooltip,description)
    local choice=description:GetData()
    GameTooltip_SetTitle(tooltip,choice.name)
    GameTooltip_AddNormalLine(tooltip,choice.description)
end
local openFlavorMenu
local function attachFlavorAction(row,description,menu)
    local choice=description:GetData()
    local action=MenuTemplates.AttachBasicButton(row,24,22)
    action:SetPoint("RIGHT")
    local update=ui.flavorAction(action,action:AttachFontString())
    local tip=update(choice)
    MenuTemplates.SetUtilityButtonTooltipText(action,tip)
    MenuTemplates.SetUtilityButtonClickHandler(action,function()
        local count=#ui.flavorChoices
        if ui.themes[choice.id] then H.toggleFlavorFavorite(choice.id)
        else H.rerollFlavor(choice.id) end
        if count==#ui.flavorChoices then
            menu:ReinitializeAll()
        else
            -- The first or last heart adds or removes a radio row.
            openFlavorMenu(flavorOwner)
        end
    end)
    -- Only the active random choice has a palette to show. Opening this
    -- menu must never roll a new flavor.
    local palette=sharedFlavorSelected(choice) and ui.palette or ui.themes[choice.id]
    local swatchWidth=ui.flavorSwatches(row,palette,action:GetWidth())
    return row.leftTexture1:GetWidth()+row.fontString:GetUnboundedStringWidth()+34+swatchWidth,22
end
local function buildFlavorMenu(_,menu)
    menu:SetGridMode(MenuConstants.VerticalGridDirection,2)
    menu:CreateTitle(L("Shared flavor"))
    for _,choice in ipairs(ui.flavorChoices) do
        local icon=choice.artwork and H.brandStamp(choice.artwork) or "FlavorCandy"
        local label="|T"..media..icon..":18:18|t "..choice.name
        local entry=menu:CreateRadio(label,sharedFlavorSelected,chooseSharedFlavor,choice)
        entry:SetTooltip(flavorTooltip)
        entry:AddInitializer(attachFlavorAction)
    end
end
openFlavorMenu=function(button)
    -- Anchor to the candy so rebuilding the list keeps it in place.
    flavorOwner=button
    local description=MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
    Menu.PopulateDescription(buildFlavorMenu,button,description)
    local anchor=AnchorUtil.CreateAnchor("TOPRIGHT",button,"BOTTOMRIGHT",0,-2)
    flavorMenu=Menu.GetManager():OpenMenu(button,description,anchor)
end

-- Fade the finished HUD once. Individual texture alpha would expose the
-- chocolate under the paper. Snapped bars share an image because their
-- wrapper edges overlap and the active highlight crosses between decks.
local hudCanvas=CreateFrame("Frame",nil,UIParent)
hudCanvas:SetAllPoints(UIParent)
hudCanvas:SetFrameStrata("MEDIUM")
hudCanvas:EnableMouse(false)
local compositing=false
local function syncHUDOpacity()
    local visible=views[1] and views[1].root:IsShown()
    -- The saved global fade also covers the first closed wrapper and the entire reveal.
    local alpha=visible and H.db.hudOpacity or 1
    local fade=alpha>0 and alpha<1
    if fade~=compositing and hudCanvas.SetIsFrameBuffer and hudCanvas.SetFlattensRenderLayers then
        -- WoW requires flattened layers for the lifetime of a framebuffer.
        if fade then hudCanvas:SetFlattensRenderLayers(true) end
        hudCanvas:SetIsFrameBuffer(fade)
        if not fade then hudCanvas:SetFlattensRenderLayers(false) end
        compositing=fade
    end
    hudCanvas:SetAlpha(alpha)
end

local function makeView()
    local root = CreateFrame("Frame",nil,hudCanvas)
    root:SetClampedToScreen(true)
    ui.registerDevice(root)
    H.registerDragSurface(root)
    local v = {root=root, tiles={}}
    local deck = CreateFrame("Frame",nil,root)
    v.deck = deck
    v.inputPlane=CreateFrame("Frame",nil,root)
    v.inputPlane:EnableMouse(false)
    v.hoverArea=CreateFrame("Frame",nil,root)
    v.hoverArea:EnableMouse(false)
    -- Header and side tears sit above the recessed light, independent of
    -- the optional title text. The tear itself clips every passing light.
    local paper=CreateFrame("Frame",nil,deck)
    paper:SetAllPoints(deck); paper:EnableMouse(false)
    paper:SetFrameLevel(deck:GetFrameLevel()+9)
    for name,part in pairs(H.makeDeviceArt(deck,true,paper)) do v[name]=part end
    local group=v.titleGroup
    local header = CreateFrame("Frame",nil,group)
    v.header = header
    header:SetFrameLevel(paper:GetFrameLevel()+1)
    header:SetSize(136,18)
    v.rail = texture(header,"BACKGROUND","rail")
    v.title = font(header,12,"LEFT",8,0)
    v.title:SetJustifyH("LEFT"); v.title:SetWordWrap(false)
    makeStanceBadge(v,header)
    v.barOutline=CreateFrame("Frame",nil,deck)
    v.barOutline:SetAllPoints(deck); v.barOutline:EnableMouse(false)
    v.barOutline:SetFrameLevel(deck:GetFrameLevel()+8)
    v.barOutline.ink={}; v.barOutline:Hide()
    v.foilStop=CreateFrame("Frame",nil,deck)
    v.foilStop:EnableMouse(false)
    v.foilStop:SetFrameLevel(header:GetFrameLevel()); v.foilStop:SetSize(17,22)
    v.foilTab=v.foilStop:CreateTexture(nil,"OVERLAY")
    placeFoilTab(v,0,0)
    ui.paint(v.foilTab,"SetVertexColor","foilColor")
    v.foilTab:SetTexture(media.."LayerCues"); v.foilTab:SetTexCoord(0,.5,0,1); v.foilTab:SetSize(17,22)
    v.printMark=header:CreateTexture(nil,"OVERLAY")
    v.printMark:SetTexture(media.."LayerCues"); v.printMark:SetSize(9,9)
    v.underline=header:CreateTexture(nil,"ARTWORK")
    v.underline:SetHeight(1.5); v.underline:SetPoint("TOPLEFT",v.title,"BOTTOMLEFT",0,-1)
    -- Keep glyphs legible if a sliding contour passes beneath the controls.
    local toolLevel=v.foilStop:GetFrameLevel()+1
    local arrange=titleButton(group,toolLevel,"Arrange")
    local gear=titleButton(group,toolLevel,"SettingsGear")
    local candy=titleButton(group,toolLevel,"FlavorCandy")
    v.arrange,v.settingsButton,v.flavorButton=arrange,gear,candy
    ui.help(candy,L("Choose shared flavor"),function()
        return H.F("The shared flavor is {1}. Choose a flavor for all bars that inherit it. Click a heart to save a favorite.",ui.flavorName(H.sharedFlavor()))
    end)
    candy:SetScript("OnClick",openFlavorMenu)
    local function onlySettingsButton()
        for _,other in ipairs(views) do
            if other~=v and other.root:IsShown() and other.settingsButton:IsShown() then return false end
        end
        return true
    end
    ui.help(gear,L("ChocolateBars settings"),function()
        if (v.isThumb and not v.refillNeighbor) or onlySettingsButton() then return L("Open ChocolateBars settings outside combat.") end
        return L("Open settings for this bar or its snapped group outside combat. The gear selects the active layer if it belongs to this group.")
    end)
    gear:SetScript("OnClick",function()
        if not InCombatLockdown() then H.focusDevice(v.layoutID) end
        if (v.isThumb and not v.refillNeighbor) or onlySettingsButton() then H.openGlobalSettings(); return end
        local layer=H.layerNow()
        local owner=v.refillNeighbor or v
        local member=owner
        while member and member.displayLayer~=layer do member=member.leftBar end
        local bar=member or owner
        H.openEditor(nil,bar.displayLayer,bar.settings)
    end)
    ui.help(arrange,function() return H.arranging and L("Finish arranging") or L("Arrange abilities") end,function()
        if H.arranging then return L("Middle-click to pick up a copy.").." "..L("Drag an ability to move it. A replaced ability goes on your cursor. Click the open padlock to resume mouse casting now, or let the bars lock 30 seconds after your last edit. Drag off a layer and right-click to remove the ability. Press Escape to cancel a drag. Changes are saved immediately.") end
        return L("Click the closed padlock outside combat and Edit Mode. Mouse casting pauses until you lock the bars or 30 seconds pass without an edit.").." "..H.arrangeHint()
    end)
    arrange:SetScript("OnClick",function() H.setArranging(not H.arranging) end)
    ui.help(header,function()
        return v.layerLabel or L("ChocolateBars settings")
    end,function()
        if H.canArrangeBars() then
            return L("Drag empty space to move the group. Pull an attached bar away by its title to separate it. Hold Ctrl to follow the grid or Alt to move freely.")
                .." "..L("Gold guides help you line up bar edges and centers.")
        end
        return H.arrangeHint()
    end)
    return v
end
local searchKind,searchID
local function showDiscovery(b)
    local match=false
    if searchID and b.displayAction then
        if searchKind=="flyout" then match=b.flyoutID==searchID
        elseif searchKind=="petaction" then match=b.petActionID==searchID
        elseif searchKind=="spell" then
            local spell=b.displaySpellID
            match=spell==searchID or b.assignedSpellID==searchID or b.effectSpellID==searchID
            if not match and spell then
                local base=C_Spell.GetBaseSpell(spell)
                match=H.public(base) and base==searchID
            end
        end
    end
    b.bookMatch=match
    if b.justPlaced and (b.justPlaced.action~=b.displayAction or b.justPlaced.layer~=b.displayLayer) then b.justPlaced=nil end
    b.discovery:SetShown(match or b.justPlaced~=nil)
end
function H.findOnBars(kind,id)
    if not H.public(id) then return end
    searchKind,searchID=kind,id
    for _,b in ipairs(allTiles) do if b.widget then showDiscovery(b) end end
end
function H.markPlacement(id,layer,stance,deviceID)
    local b=H.hudAnchor(id,layer,deviceID)
    if not b or not b.displayAction or b.displayLayer~=layer or (stance or 0)~=(b.displayStance or 0) then return end
    local mark={action=b.displayAction,layer=layer}
    b.justPlaced=mark
    showDiscovery(b)
    H.defer("HUD",b,2,function()
        if b.justPlaced==mark then b.justPlaced=nil; showDiscovery(b) end
    end)
end
-- Leave assignments and live bindings untouched until the drop commits.
-- HUD buttons and settings previews can show the same cell, and can be
-- recycled for another layer or device while the mouse is still down.
local carriedCell
local function matchesCell(b,cell)
    return cell and b.cellDevice==cell.layout and b.key.id==cell.id
        and b.displayLayer==cell.layer and (b.displayStance or 0)==cell.stance
end

-- Only the bar owning a layer can reveal that mapping. Read the applied
-- record, including stance clears, never the editor's pending configuration.
function H.hiddenLayerSpell(b,layer)
    local r=b.cellRecord
    if not r or r.fixedThumb or b.key.pair or b.widget.routes[layer]~=layer or b.displayLayer==layer then return end
    if carriedCell and carriedCell.layer==layer and carriedCell.layout==b.cellDevice
        and carriedCell.id==b.key.id and carriedCell.stance==(b.displayStance or 0) then return end
    if b.temporaryIndices[layer] and H.isTemporaryPage() then return end
    return H.mappedSpellID(H.displayCellAction(r,layer,b.displayStance))
end

local function drawCell(b,force)
    local action,record=b.cellAction,b.cellRecord
    local move=H.cellMovement(record,b.displayLayer,b.displayStance)
    local binding=H.cellBinding(record,b.displayLayer,b.displayStance)
    if matchesCell(b,carriedCell) then
        -- An external edit can replace the source during a drag. Show the
        -- replacement while the usual drop checks reject the stale move.
        local held=carriedCell.action
        if (not action and held.kind=="binding" and (binding or move)==held.id)
            or (action and action.kind=="native" and action.id==carriedCell.slot)
            or H.sameMapping(action,held) then
            action,move,binding=nil,nil,nil
        end
    end
    if action~=b.displayAction or (force and action) or not b.widget then H.paintAction(b,action) end
    b.displayAction=action
    if b.widget then showDiscovery(b) end
    H.styleTile(b,action,move,b.cellSelected,b.cellLit,binding,record and record.canReplaceMove)
end

function H.setCarriedCell(cell)
    local changed=cell or carriedCell
    carriedCell=cell
    for _,b in ipairs(allTiles) do
        if matchesCell(b,changed) then drawCell(b,true) end
    end
    if H.updateRangeSchedule then H.updateRangeSchedule() end
    H.syncMaxDps(views)
end

function H.paintCell(b,record,action,selected,lit,force)
    b.cellDevice=b.widget and b.widget.layoutID or H.db.layout
    b.cellAction,b.cellRecord,b.cellSelected,b.cellLit=action,record,selected,lit
    drawCell(b,force)
end

local function paintTile(b,layer,stance,force)
    local id=b.key.id
    local input,r=b.widget.deviceLive.inputs[id],b.widget.deviceLive.records[id]
    local a=H.displayCellAction(r,layer,stance)
    local temporary=b.temporaryIndices and b.temporaryIndices[layer]
    if temporary and H.isTemporaryPage() and GetActionButtonForID then
        local native=GetActionButtonForID(temporary)
        a=native and native.action and {kind="native",id=native.action} or nil
    end
    b.displayLayer,b.displayStance=layer,stance
    local mod=H.modKeys[input or ""] or (not input and b.key.role)
    local mask=(b.key.fixedThumb and H.layerNow() or layer)-1
    local on=mod=="SHIFT" and mask%2==1 or mod=="CTRL" and math.floor(mask/2)%2==1 or mod=="ALT" and mask>=4
    H.paintCell(b,r,a,false,on,force)
end
local matteRegions={"shell","rightShell","cutLeft","endRight","leftPaper","rightPaper","headerPaper","leftFlap","rightFlap","topHem","bottomHem"}
local function setMatteTexture(texture,strength)
    if texture.SetDesaturation then texture:SetDesaturation(strength)
    else texture:SetDesaturated(strength>=.5) end
end
local function setMatte(v,matte)
    local strength=matte and H.live.matteIntensity or 0
    if v.matte==matte and v.matteStrength==strength then return false end
    v.matte,v.matteStrength=matte,strength
    for _,name in ipairs(matteRegions) do
        local texture=v[name]
        setMatteTexture(texture,strength)
        ui.tintHardware(texture,matte and "matteHardware" or "hardware")
    end
    for _,b in ipairs(v.tiles) do
        b.matteAmount=nil
        setMatteTexture(b.cap,strength); setMatteTexture(b.pressedCap,strength)
        tintCaps(b)
    end
    return true
end
-- Fade only the key face and its press state. The face owns the icon,
-- labels, cooldowns and combat feedback. The cast and paper keep their
-- normal opacity, including during a slide across a continuous wrapper.
local function setKeyOpacity(b,alpha)
    b.face:SetAlpha(alpha)
    b.pressedCap:SetAlpha(alpha)
    if b.wheelTitle then b.wheelTitle:SetAlpha(alpha) end
end

local function uniformFinish(v,inactive,refresh)
    if setMatte(v,inactive and H.live.matte) or refresh then
        for _,name in ipairs(matteRegions) do v[name]:SetAlpha(1) end
        H.sculptureAlpha(v,1)
    end
    local alpha=inactive and H.live.inactive or 1
    if refresh or v.keyOpacity~=alpha then
        v.keyOpacity=alpha
        for _,b in ipairs(v.tiles) do setKeyOpacity(b,alpha) end
    end
end

local function paintViewOpacity(v,active)
    local inactive=v.deviceLive.multipleBars==true and not active and not hudPeeling
    local rootAlpha=hudPeeling and 1 or v.barOpacity
    if v.root:GetAlpha()~=rootAlpha then v.root:SetAlpha(rootAlpha) end
    H.setFoilOpacity(v,1)
    uniformFinish(v,inactive,true)
end

-- The contour is expressed in the destination deck's coordinate system.
-- Use each key's covered width so wide keys and staggered rows cross the
-- same edge as the outline. No protected buttons or bindings move.
local function slidingFinish(v,offset)
    local bands=perimeterBands(v)
    bands=v.finishBands or bands
    local matte=H.live.matte and H.live.matteIntensity>0
    if matte then
        v.matte=nil
        H.slideMatteArt(v,matteRegions,bands,offset)
    else
        H.clearMatteArt(v)
    end
    v.keyOpacity=nil
    for i,k in ipairs(v.layout.keys) do
        local b=v.tiles[i]
        local j=v.layout.rows and 4*(k.row-1)+1 or 1
        local overlap=math.min(k.x+k.w,bands[j+1]+offset)-math.max(k.x,bands[j]+offset)
        local coverage=math.max(0,math.min(1,overlap/k.w))
        if H.live.inactive<1 then
            setKeyOpacity(b,H.live.inactive+(1-H.live.inactive)*coverage)
        end
        if matte then
            b.matteAmount=1-coverage
            local strength=b.matteAmount*H.live.matteIntensity
            setMatteTexture(b.cap,strength)
            setMatteTexture(b.pressedCap,strength)
            tintCaps(b)
        end
    end
end

slideFinish=function(s,moving)
    s.movingFinish=moving
    local owner=s.owner
    local position=moving and s.bands[1]-perimeterBands(owner)[1]
    for _,v in ipairs(views) do
        local offset
        if moving and v.layoutID==owner.layoutID and not v.isThumb
            and v.dockRoot==owner.dockRoot and v.root:IsShown() then
            local dx=anchorOffset(owner.deck,v.deck)
            if dx then offset=position+dx/v.units end
        end
        if offset then
            v.finishSlide=s
            local distance=math.abs(offset)
            if distance>.0001 and distance<v.layout.dockPitch-.0001 then
                slidingFinish(v,offset)
            else
                -- The active area may be a whole bar away on a long jump.
                H.clearMatteArt(v)
                uniformFinish(v,distance>.0001)
            end
        elseif v.finishSlide==s then
            v.finishSlide=nil
            H.clearMatteArt(v)
            paintViewOpacity(v,v.activeCaption)
        end
    end
end

local function paintBarFocus(v,layer,captionChanged)
    local active=v.isThumb or v.deviceLive.fixed or v.displayLayer==layer
    if captionChanged or v.activeCaption~=active or v.captionFoil~=H.live.foil or v.captionMark~=H.live.printMark then
        v.activeCaption=active
        styleCaption(v)
    end
    local showCue=v.multipleBars and active and not hudPeeling
    local outline=showCue and H.live.barOutline
    if outline then placeBarOutline(v) end
    v.barOutline:SetShown(not not outline)
    if showCue and H.live.barGlow then
        v.barGlow=v.barGlow or makeBarGlow(v.deck)
        if v.barGlow.dirty then placeBarGlow(v) end
        if not v.barGlow:IsShown() then
            v.barGlow:SetAlpha(H.live.glowIntensity)
            v.barGlow:Show()
        end
    elseif v.barGlow and v.barGlow:IsShown() then
        v.barGlow:Hide()
    end
    paintViewOpacity(v,active)
end

-- Reapply traveling finishes after every member has refreshed its own art.
local function syncFocusIndicators()
    for _,v in ipairs(views) do
        if v.root:IsShown() and v.activeCaption and not v.isThumb then focusBarIndicators(v) end
    end
end

local function refreshBarFocus(forceCaption)
    local layer=H.layerNow()
    for _,v in ipairs(views) do
        if v.root:IsShown() and v.displayLayer then
            paintBarFocus(v,layer,forceCaption)
        end
    end
    syncFocusIndicators()
end

function H.setHUDOpacity(value)
    H.setPreference("hudOpacity",value)
    syncHUDOpacity()
end

function H.setHUDPeeling(playing)
    if not playing and H.hasCartons() then return end
    if hudPeeling==playing then return end
    hudPeeling=playing
    refreshBarFocus(true)
end

function H.refreshHUD(force)
    if not H.live then return end
    local active=H.layerNow()
    local currentStance=H.currentStance(H.live.stanceBySlot)
    local pressed={}
    wipe(rangeTiles)
    wipe(assignedTiles)
    for _,v in ipairs(views) do
        if v.root:IsShown() then
            local layer=v.routes[active]
            v.displayLayer=layer
            local previous=v.artworkMode
            ui.showDeviceLayer(v.root,v.isThumb and not v.deviceLive.thumbFollow and 0 or layer)
            local restyle=previous~=v.artworkMode
            if restyle then placeHems(v) end
            local stance=not v.deviceLive.fixed and (not v.isThumb or v.deviceLive.thumbFollow) and currentStance or 0
            if v.isThumb or layer==active or v.deviceLive.fixed then
                pressed[v]=layer
            end
            local label=v.isThumb and L("Thumb bar") or v.deviceLive.fixed and L("All layers") or H.layerName(layer,stance)
            local multiple=not v.isThumb and v.deviceLive.multipleBars
            local icon=H.stanceIcons[stance]
            local captionChanged=restyle or v.layerLabel~=label or v.multipleBars~=multiple or v.stanceTexture~=icon
            v.layerLabel,v.multipleBars,v.stanceTexture=label,multiple,icon
            paintBarFocus(v,active,captionChanged)
            for i=1,#v.layout.keys do
                local b=v.tiles[i]
                if restyle then
                    paintTileSurface(b,b.key,unit,v.artworkMode)
                    H.setKeyDepressed(b,b.depressed)
                end
                if restyle or force or b.displayLayer~=layer or b.displayStance~=stance or v.isThumb and H.modKeys[v.deviceLive.inputs[b.key.id]] then paintTile(b,layer,stance,force) end
                if b.cellAction then assignedTiles[#assignedTiles+1]=b end
                -- Returning to this layer during a drag must keep the source
                -- eligible for range updates as soon as Escape restores it.
                if b.nativeSlot or b.displaySpellID or b.displayItemID or b.petActionID or (b.cellAction and not b.displayAction) then
                    rangeTiles[#rangeTiles+1]=b
                end
            end
        end
    end
    H.updateWrapHems()
    H.refreshHUDPeels()
    syncFocusIndicators()
    if H.updateRangeSchedule then H.updateRangeSchedule() end
    H.trackPressedViews(pressed,active)
    H.syncMaxDps(views)
    if force then H.refreshKeyTooltip() end
end
function H.hudAnchor(id,layer,deviceID)
    deviceID=deviceID or H.db.layout
    for _,v in ipairs(views) do
        if v.layoutID==deviceID and v.root:IsShown() and (v.isThumb or v.deviceLive.fixed or v.routes[layer]==layer) then
            for _,b in ipairs(v.tiles) do if b:IsShown() and b.key.id==id then return b end end
        end
    end
    for _,v in ipairs(views) do if v.root:IsShown() then return v.root end end
end
local function setupView(v,layout,group,s,index,home,pressInputs,device)
    v.deviceLive=device
    local root,deck=v.root,v.deck
    if v.settings~=s then H.releaseEditView(v) end
    v.settings=s
    v.matte=nil -- Device and key textures are rebound when the layout is rebuilt.
    v.isThumb=layout.isThumb or false
    v.thumbAttached=false
    v.widgetName=v.isThumb and L("Thumb bar") or H.widgetName(index)
    v.routes={}
    for n=1,#H.layers do v.routes[n]=not device.fixed and ((v.isThumb and device.thumbFollow) or (not v.isThumb and H.ownsLayer(group,s,n))) and n or home end
    v.styles={}
    for n=0,#H.layers do
        local mode,side=H.presentation(device.id,s,n)
        v.styles[n]={mode=mode,side=side}
    end
    ui.showDeviceLayer(root,v.isThumb and not device.thumbFollow and 0 or v.routes[H.layerNow()])
    local height=H.deviceHeight(layout,nil,device.footprint)
    local headroom=device.headroom
    H.stopBiteRecoil(v)
    deck:SetPoint("TOPLEFT",root,"TOPLEFT",0,-headroom); deck:SetSize(layout.width*unit,height*unit)
    v.inputPlane:SetPoint("TOPLEFT",root,"TOPLEFT",0,-headroom)
    v.inputPlane:SetSize(layout.width*unit,height*unit)
    root:SetSize(layout.width*unit,height*unit+headroom)
    v.foilOverhang=not layout.mouse and H.hasChocolateArtwork(device.footprint) and (height-H.moldHeight(layout))*unit or 0
    v.barOpacity=s.opacity
    H.deviceArt(deck,v,layout,unit,s)
    for i,k in ipairs(layout.keys) do
        local b=v.tiles[i]
        if not b then
            b=H.makeTile(v.inputPlane,true,deck)
            b.face:SetScript("OnMouseWheel",function(_,delta) H.scrollSpellRank(b,delta) end)
            b.face:EnableMouseWheel(false)
            b:SetScript("OnEnter",function(self) tooltip(self) end)
            b:SetScript("OnLeave",function(self) self.face:EnableMouseWheel(false); GameTooltip:Hide() end)
            b:HookScript("OnHide",function(self) self.face:EnableMouseWheel(false) end)
            b:HookScript("OnClick",function(self,button,down)
                if button=="LeftButton" then H.clickShortcut(self,down) end
            end)
            local function place()
                if H.dropAbilityOn(b) then return end
                if H.hasDropPayload() then receive(b) end
            end
            H.registerDragTarget(b,b)
            b:SetScript("OnReceiveDrag",place)
            local target=CreateFrame("Button",nil,b)
            target:SetAllPoints(b); target:SetFrameLevel(b.recharge:GetFrameLevel()+5)
            H.registerDragTarget(target,b)
            H.watchKeyClicks(target,b)
            target:RegisterForClicks("LeftButtonUp","RightButtonUp","MiddleButtonUp")
            -- Blizzard treats a ping receiver without a pingable target as
            -- blocking UI. Only the editing overlay owns this attribute.
            target:SetAttribute("ping-receiver",true)
            target:RegisterForDrag("LeftButton","MiddleButton")
            target:SetScript("OnDragStart",function(_,button)
                if not H.arranging then return end
                if button=="MiddleButton" then H.copyAbility(b) else H.startAbilityDrag(b) end
            end)
            target:SetScript("OnDragStop",H.finishAbilityDrag)
            target:SetScript("OnReceiveDrag",place)
            target:SetScript("OnClick",function(_,button)
                if button=="MiddleButton" then H.copyAbility(b)
                elseif button=="RightButton" then
                    if H.isDraggingAbility() then H.cancelAbilityDrag()
                    elseif H.arranging and not GetCursorInfo() then H.focusDevice(v.layoutID); H.openEditor(b.key.id,v.routes[H.layerNow()]) end
                else place() end
            end)
            target:SetScript("OnEnter",dropTooltip)
            target:SetScript("OnLeave",function() b.rim:Hide(); GameTooltip:Hide() end)
            target:Hide(); b.dropTarget=target
            v.tiles[i]=b
        end
        b.widget=v
        b.pressInput=pressInputs[k.id]; b.wheelUntil=0
        b.displayLayer=nil
        local r=device.records[k.id] or {}
        b.temporaryIndices={}
        b:SetAttribute("cb-has-slot",nil)
        for n,layer in ipairs(H.layers) do
            local shown=k.pair and 1 or v.routes[n]
            local stances=H.stanceActions(r,shown)
            H.setStanceActions(b,stances,layer.prefix)
            local token=device.inputs[k.id]
            local owned=r[shown] or stances
            local index=owned and H.specialIndex(token and H.layers[shown].prefix:upper()..token,r.temporarySlots and r.temporarySlots[shown])
            b.temporaryIndices[shown]=index
            local command=H.cellBinding(r,shown)
            H.prepareSlotClick(b,layer.prefix,index,command)
            H.setAction(b,layer.prefix,r[shown],nil,command)
        end
        b:SetAttribute("cb-widget",true)
        if b.flyoutLaunchers then
            -- The first key row can start a fraction of a key below the title.
            local inset=k.y<1 and headroom>0 and headroom+k.y*unit or nil
            b:SetAttribute("cb-flyout-inset",inset)
        end
        H.placeTile(b,deck,k,unit)
    end
    for i=#layout.keys+1,#v.tiles do v.tiles[i]:Hide() end
    root:Show(); H.editView(v)
end
-- The spellbook counts every usable mapping, independent of which layer or
-- stance is showing. The live records already exclude protected movement,
-- unavailable forms and edits waiting for combat to finish.
function H.forEachMappedHUDAction(visit)
    for _,device in pairs(H.live.devices or {H.live}) do
    for _,record in pairs(device.records) do
        for layer=1,record.fixedThumb and 1 or #H.layers do
            local action=record[layer]
            if not action and H.cellBinding(record,layer,0) then
                action=H.displayCellAction(record,layer,0)
            end
            if action then visit(action) end
            for stance,variant in pairs(H.stanceActions(record,layer) or {}) do
                if variant then
                    local mapped=H.displayCellAction(record,layer,stance)
                    if mapped then visit(mapped) end
                end
            end
        end
    end
    end
    -- Vehicle and possession pages can temporarily replace the mapped actions.
    if not H.isTemporaryPage() then return end
    for _,v in ipairs(views) do
        if v.root:IsVisible() then
            for _,tile in ipairs(v.tiles) do
                if tile.displayAction and tile:IsVisible() then
                    local alpha=tile.face:GetEffectiveAlpha()
                    if H.public(alpha) and alpha>0 then visit(tile.displayAction) end
                end
            end
        end
    end
end
function H.refreshHUDPeels(appearanceEdit)
    for _,v in ipairs(views) do H.refreshWrapperPeel(v,appearanceEdit) end
    H.syncSnappedPeels()
end
function H.replayBarPreview(preview) H.replayWrapperPeels(preview,views) end
function H.revealStartupBars(initialLogin) H.playStartupPeels(views,initialLogin) end

function H.hideHUD()
    titleWatcher:Hide()
    H.finishWrapperPeels()
    focusBarIndicators(nil)
    H.trackPressedViews({})
    wipe(rangeTiles)
    wipe(assignedTiles)
    for _,v in ipairs(views) do v.root:Hide() end
    if H.updateRangeSchedule then H.updateRangeSchedule() end
    H.syncMaxDps(views)
    syncHUDOpacity()
end
-- Snapped decks share a baseline for the chosen artwork and title style.
local function hudHeadroom(device)
    if device.footprint=="wrapped" then return H.wrapperHeaderHeight*unit end
    if H.live.titleBars=="hidden" then return 0 end
    return H.hasChocolateArtwork(device.footprint) and H.wrapperHeaderHeight*unit or 20
end
function H.layoutHUD()
    local centers=H.editMode.captureCenters()
    focusBarIndicators(nil)
    local used=0
    for _,id in ipairs(H.live.order) do
        local device=H.live.devices[id]
        device.headroom=hudHeadroom(device)
        local layout,settings=device.layout,H.viewSettings(id)
        local pressInputs=H.pressInputs(layout,device.inputs)
        local before=used
        if H.live.enabled and not device.disabled then
            for i,w in ipairs(settings.widgets) do
                local home=H.widgetHome(settings,w)
                if home and (not device.fixed or i==1) then
                    used=used+1
                    views[used]=views[used] or makeView()
                    setupView(views[used],layout.refill or layout,settings,w,i,home,pressInputs,device)
                end
            end
        end
        device.multipleBars=used-before>1
        if id==H.db.layout then H.setDeviceGeometry(device) end
        if used>before and layout.family=="tartarus" and H.thumbMode(id)~="hidden" then
            used=used+1
            views[used]=views[used] or makeView()
            setupView(views[used],layout.thumbBar,settings,settings.thumb,0,1,pressInputs,device)
        end
    end
    for i=used+1,#views do H.releaseEditView(views[i]); views[i].root:Hide() end
    syncHUDOpacity()
    -- A bar added while unlocked needs its drag surface before positioning.
    H.updateArrangeButtons()
    H.positionBars(nil,centers)
    H.refreshHUD(true)
    H.refreshDropTargets(true)
end

function H.hasRangeTargets()
    for _,tile in ipairs(rangeTiles) do
        if tile.displayAction and tile:IsVisible() then return true end
    end
    return H.hasOpenFlyout()
end

H.spellTopics={
    SPELL_UPDATE_COOLDOWN="cooldown", SPELL_UPDATE_CHARGES="cooldown",
    ACTIONBAR_UPDATE_COOLDOWN="cooldown", BAG_UPDATE_COOLDOWN="itemCooldown",
    SPELL_UPDATE_USABLE="usability", ACTIONBAR_UPDATE_USABLE="usability",
    PET_BAR_UPDATE_COOLDOWN="petCooldown", PET_BAR_UPDATE_USABLE="petUsability",
    LOSS_OF_CONTROL_ADDED="lockout", LOSS_OF_CONTROL_UPDATE="lockout",
}
function H.refreshActionState(topic)
    local usability=topic=="usability" or topic=="petUsability"
    for _,b in ipairs(assignedTiles) do
        local action=b.displayAction
        if action and b:IsVisible() and (topic~="itemCooldown" or b.displayItemID or b.nativeSlot)
            and ((topic~="petUsability" and topic~="petCooldown") or b.petActionID) then
            local spell=b.displaySpellID or b.effectSpellID
            if usability then
                H.updateUsability(b)
            elseif topic=="lockout" then
                H.updateLockout(b,spell,b.nativeSlot)
            elseif action.kind=="spell" and spell then
                b.cd:Clear(); b.recharge:Clear()
                H.spellCooldown(b,spell)
                if C_Spell.GetSpellDisplayCount then b.count:SetText(C_Spell.GetSpellDisplayCount(spell)) end
                H.updateLockout(b,spell,b.nativeSlot)
                H.combatFeedback(b)
            elseif b.nativeSlot or spell or b.displayItemID or b.petActionID or action.kind=="pet" then
                H.paintAction(b,action)
            end
        end
    end
    H.refreshFlyouts()
end

function H.refreshRange(slot,combat,inRange,checksRange)
    for _,tile in ipairs(rangeTiles) do
        if tile:IsVisible() and (not slot or tile.nativeSlot==slot) then
            if combat then tile.combatFar=H.public(checksRange) and checksRange and H.public(inRange) and inRange==false end
            H.updateUsability(tile)
        end
    end
    H.refreshKeyTooltip(true)
end

function H.refreshInactiveCues()
    if not H.live then return end
    H.snapshotInactiveCues(H.live)
    H.refreshHUD(false)
end

function H.applyAppearance()
    H.resetArrangeTimeout()
    if InCombatLockdown() then H.pending=true; return end
    if not H.live then return end
    for _,v in ipairs(views) do
        if v.root:IsShown() then
            v.barOpacity=v.settings.opacity
        end
    end
    H.positionBars(true,H.editMode.captureCenters())
    H.refreshHUD(false)
end
