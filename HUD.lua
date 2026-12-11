local _, H = ...
local ui = H.ui
local unit = 36
local hotkeyFace = NumberFontNormalSmallGray:GetFont()
local views = {}
local hudPeeling=false
local allTiles={}
local countdownFonts={}
local countdownSetting="countdownForCooldowns"
local function updateCooldownNumbers()
    local hide=CVarCallbackRegistry:GetCVarValueBool(countdownSetting)~=true
    for _,tile in ipairs(allTiles) do tile.cd:SetHideCountdownNumbers(hide); tile.lockout:SetHideCountdownNumbers(hide) end
end
function H.watchCooldownNumbers()
    CVarCallbackRegistry:SetCVarCachable(countdownSetting)
    CVarCallbackRegistry:RegisterCallback(countdownSetting,updateCooldownNumbers,H)
end
local rangeTiles = {}
local media = ui.media
local artFiles={tartarus="TartarusV2",ansi="TypingKeysFull",left="TypingKeysLeft",right="TypingKeysRight"}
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
function H.makeTile(parent,secure)
    local b = CreateFrame("Button",nil,parent,secure and "SecureActionButtonTemplate" or nil)
    if secure then H.initSecureButton(b) end
    local face = CreateFrame("Frame",nil,b)
    face:SetPoint("CENTER",b,"CENTER")
    face:EnableMouse(false)
    b.face = face
    b.cap=face:CreateTexture(nil,"BACKGROUND")
    b.cap:SetAllPoints()
    b.rim=face:CreateTexture(nil,"BORDER")
    b.rim:SetAllPoints(b)
    ui.paint(b.rim,"SetVertexColor","hudAccent")
    b.rim:Hide()
    b.arrow=face:CreateTexture(nil,"ARTWORK"); b.arrow:SetTexture(media.."Directions"); b.arrow:Hide()
    b.wideRim=CreateFrame("Frame",nil,face,"BackdropTemplate")
    b.wideRim:SetAllPoints(); b.wideRim:SetBackdrop({edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    ui.paint(b.wideRim,"SetBackdropBorderColor","hudAccent"); b.wideRim:EnableMouse(false); b.wideRim:Hide()
    b.icon = face:CreateTexture(nil,"ARTWORK")
    b.icon:SetTexCoord(.07,.93,.07,.93)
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
    b.legendPlate=legend:CreateTexture(nil,"BACKGROUND")
    b.legendPlate:SetPoint("CENTER")
    ui.paint(b.legendPlate,"SetColorTexture","plate")
    b.count = font(legend,11,"BOTTOMRIGHT",-2,2)
    b.symbol = font(legend,12,"CENTER",0,2)
    local hover=face:CreateTexture(nil,"BORDER",nil,-1)
    hover:SetAllPoints(b); ui.paint(hover,"SetVertexColor","hudInk"); hover:SetAlpha(.8); hover:Hide()
    b.keyRims[6]=hover
    b:HookScript("OnEnter",function() hover:Show() end)
    b:HookScript("OnLeave",function() hover:Hide() end)
    b:HookScript("OnHide",function() hover:Hide() end)
    allTiles[#allTiles+1]=b
    return b
end

function H.refreshCombatFeedback()
    for _,tile in ipairs(allTiles) do
        if (tile.displaySpellID or tile.effectSpellID or tile.flyoutID) and tile:IsVisible() then H.combatFeedback(tile) end
    end
end

function H.refreshCurrentSpells()
    for _,tile in ipairs(allTiles) do
        if tile.displaySpellID and tile:IsVisible() then H.updateCurrentSpell(tile); H.combatFeedback(tile) end
    end
end

-- Only decorative regions change when the active layer switches flavors.
-- Icons, cooldowns and feedback all follow the top polygon of the same mold.
local function fitActionFace(b)
    if not b.keyExtent then return end
    local palette=ui.paletteFor(b)
    local flavor=palette.artwork
    if b.rimFlavor~=flavor or b.rimPressed~=b.depressed then
        local v=b.depressed and .5 or 0
        for index,rim in ipairs(b.keyRims) do
            if b.rimFlavor~=flavor then rim:SetTexture(media..flavor.."KeyRims") end
            local u=math.min(index-1,4)/8 -- Selection and hover share the fifth cell.
            rim:SetTexCoord(u,u+.125,v,v+.5)
        end
        b.rimFlavor,b.rimPressed=flavor,b.depressed
    end
    local shape=b.depressed and H.actionFaces[flavor.."Down"] or H.actionFaces[flavor]
    if shape==b.iconShape and b.iconExtent==b.keyExtent then return end
    if not b.iconShape or b.iconShape.texture~=shape.texture then
        local path=media..shape.texture
        b.actionMask:SetTexture(path,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        b.cd:SetSwipeTexture(path,unpack(palette.cooldownSwipe))
        b.lockout:SetSwipeTexture(path,unpack(palette.lockoutSwipe))
    end
    b.iconShape,b.iconExtent=shape,b.keyExtent
    local side=shape.span*b.keyExtent
    b.icon:SetSize(side,side)
    b.icon:SetPoint("CENTER",b.face,"CENTER",shape.x*b.keyExtent,shape.y*b.keyExtent)
    -- The directions atlas already leaves more space around each arrow.
    local glyphSize=b.directionGlyph and side or side*shape.glyphScale
    local glyphY=b.directionGlyph and 0 or side*shape.glyphY
    b.arrow:SetSize(glyphSize,glyphSize)
    b.arrow:SetPoint("CENTER",b.icon,"CENTER",b.arrowOffsetX,glyphY+b.arrowOffsetY)
end

function H.setKeyDepressed(tile,down)
    tile.depressed=down
    fitActionFace(tile)
    tile.pressedCap:SetShown(down)
    tile.cap:SetShown(not tile.baked and not down)
    -- Move only the decorative frame. Its children share one transform, so
    -- cooldown digits, arrows, counts and labels stay registered to the icon.
    local scale=down and .92 or 1
    tile.face:SetScale(scale)
    tile.face:SetPoint("CENTER",tile,"CENTER",0,down and -tile.keyTravel/scale or 0)
end

function H.placeTile(b,deck,k,size,fixedLayer)
    if b.key~=k or b.fixedLayer~=fixedLayer then H.resetKeyPress(b) end
    b.key,b.fixedLayer=k,fixedLayer
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT",deck,"TOPLEFT",k.x*size,-k.y*size)
    b:SetSize(k.w*size,k.h*size)
    b.face:SetSize(k.w*size,k.h*size)
    b.keyExtent=math.min(k.w,k.h)*size
    local markSize=math.min(13,math.max(8,b.keyExtent*.34))
    for _,mark in ipairs(b.feedbackMarks) do mark:SetSize(markSize,markSize) end
    -- Font size is in local keycap units. The native countdown inherits the
    -- view scale through its cooldown frame, including separate layer views.
    local digitSize=math.max(6,math.floor(math.min(b.keyExtent-7,size-5)*.48+.5))
    if not countdownFonts[digitSize] then
        local name="HandCasterCountdown"..digitSize
        CreateFont(name):SetFont(STANDARD_TEXT_FONT,digitSize,"OUTLINE")
        countdownFonts[digitSize]=name
    end
    b.cd:SetCountdownFont(countdownFonts[digitSize]); b.lockout:SetCountdownFont(countdownFonts[digitSize])
    if b.cd.GetCountdownFontString then
        ui.paint(b.cd:GetCountdownFontString(),"SetTextColor","hudInk")
        ui.paint(b.lockout:GetCountdownFontString(),"SetTextColor","warningInk")
    end
    b.legendSize=math.max(8,math.min(11,k.h*size*.45))
    b.hotkeySize=math.max(7,math.min(9,math.floor(k.h*size*.32+.5)))
    local cap=k.id:match("^PAD") and "PadKey" or (k.id=="WU" or k.id=="WC" or k.id=="WD") and "Roller" or "Keycap"
    b.band=ui.keyBand(k.id)
    ui.paint(b.symbol,"SetTextColor",b.band and "lightKeySecondary" or "keySecondary")
    ui.setHardwareTexture(b.cap,cap,"keycaps",b.band)
    b.keyTravel=math.min(k.w,k.h)*size*.068
    local pressed=b.pressedCap
    pressed:ClearAllPoints()
    if b.baked then
        local layout=H.layouts[H.db.layout]
        -- The angled Tartarus thumb key projects outside its rectangular hit area.
        local pad=k.id=="K20" and .15 or 0
        pressed:SetPoint("TOPLEFT",b,"TOPLEFT",0,pad*size)
        pressed:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",0,-pad*size)
        ui.setHardwareTexture(pressed,artFiles[H.db.layout].."Down")
        pressed:SetTexCoord(k.x/layout.width,(k.x+k.w)/layout.width,
            (k.y-pad)/layout.height,(k.y+k.h+pad)/layout.height)
    else
        pressed:SetAllPoints(b)
        ui.setHardwareTexture(pressed,cap.."Down","keycaps",b.band)
        pressed:SetTexCoord(0,1,0,1)
    end
    local short={BACKSPACE="Bksp",PRINTSCREEN="Prt",SCROLLLOCK="Scr",PAGEUP="PgU",PAGEDOWN="PgD",NUMPADENTER="Ent",WC="Mid",WU="Up",WD="Dn"}
    short.PAUSE="Pau"; short.HOME="Hm"
    b.keyLabel=size<33 and short[k.id] or nil
    b.keyLabel=b.keyLabel or k.label
    b.legend:SetText(b.keyLabel)
    b.legendPlate:SetSize(math.min(k.w*size-4,5+#b.keyLabel*6),13)
    local directions={PADN=0,PADNE=1,PADE=2,PADSE=3,PADS=4,PADSW=5,PADW=6,PADNW=7,UP=0,RIGHT=2,DOWN=4,LEFT=6}
    b.dir=directions[k.id]
    local shift=k.id:match("^PAD") and size*.19 or 0
    local angle=(b.dir or 0)*math.pi/4
    local offsetX,offsetY=-math.sin(angle)*shift,-math.cos(angle)*shift
    if b.arrowOffsetX~=offsetX or b.arrowOffsetY~=offsetY then b.iconExtent=nil end
    b.arrowOffsetX,b.arrowOffsetY=offsetX,offsetY
    H.setKeyDepressed(b,b.depressed)
    b.wheel=k.id=="WU" or k.id=="WC" or k.id=="WD"
    b.count:ClearAllPoints()
    b.count:SetPoint(b.wheel and "BOTTOMLEFT" or "BOTTOMRIGHT",b.wheel and 2 or -2,2)
    b.wide=k.w>1.8*k.h or k.h>1.8*k.w
    b:Show()
end

local function printFont(text,size,plain,hotkey)
    if text.printSize==size and text.plainPrint==plain and text.hotkeyFont==hotkey then return end
    if text.originalShadowX==nil then text.originalShadowX,text.originalShadowY=text:GetShadowOffset() end
    if plain or hotkey then text:SetShadowOffset(0,0)
    else text:SetShadowOffset(text.originalShadowX,text.originalShadowY) end
    text:SetFont(hotkey and hotkeyFace or STANDARD_TEXT_FONT,size,plain and "" or "OUTLINE")
    text.printSize,text.plainPrint,text.hotkeyFont=size,plain,hotkey
end

local function updateKeyFonts(b)
    if not b.legendSize then return end
    fitActionFace(b)
    local palette=ui.paletteFor(b)
    if b.cornerLegend then
        printFont(b.legend,b.hotkeySize,false,true)
    else
        local plain=palette.plainPrint and not b.legendPlate:IsShown()
        printFont(b.legend,b.legendSize+(plain and 1 or 0),plain)
    end
    printFont(b.symbol,12,palette.plainPrint)
end

function H.refreshKeyFonts()
    for _,b in ipairs(allTiles) do updateKeyFonts(b) end
end

local function tintCaps(b)
    local matte=b.widget and b.widget.matte
    local material=matte and "matteHardware" or "hardware"
    local capTint=b.displayMove and (matte and "matteMoveCap" or "moveCap") or material
    ui.tintHardware(b.cap,capTint)
    ui.tintHardware(b.pressedCap,b.baked and material or capTint)
end

function H.styleTile(b,action,command,selected,lit,binding)
    local move=H.moves[command]
    b.displayMove=move
    b.displayBinding=binding -- Keep the real shortcut available to the tooltip.
    if binding and H.isActionBarSlotOrPage(binding) then binding=nil end
    b.rim:SetShown((selected or lit) and not b.wide)
    b.wideRim:SetShown((selected or lit) and b.wide)
    local direction
    if move then direction=move.direction elseif not action and not binding and b.displayLayer==1 then direction=b.dir end
    local printedMove=H.moves[binding or command]
    local directionGlyph=(printedMove and printedMove.direction~=nil) or (not binding and direction~=nil)
    if b.directionGlyph~=directionGlyph then
        b.directionGlyph=directionGlyph
        b.iconExtent=nil
    end
    local keyAccent=b.band and "lightKeyAccent" or "keyAccent"
    if binding then H.showBindingIcon(b.arrow,binding,keyAccent)
    elseif direction then
        b.arrow:SetTexture(media.."Directions"); H.ui.setDirection(b.arrow,direction,b.band and "lightKeySecondary" or "keySecondary")
    end
    b.arrow:SetShown(direction~=nil or binding~=nil); b.legend:SetShown(move~=nil or direction==nil)
    b.cap:SetShown(not b.baked and not b.depressed)
    tintCaps(b)
    b.cornerLegend=action~=nil or move~=nil or binding~=nil
    b.legend:ClearAllPoints()
    local legendRole
    if b.cornerLegend then
        b.legend:SetPoint("TOPRIGHT",-3,-3)
        legendRole="hotkeyInk"
    else
        b.legend:SetPoint("CENTER",0,1)
        legendRole=selected and keyAccent or (b.band and "lightKeyInk" or "keyInk")
        if b.wheel then legendRole=selected and "hudAccent" or "hudMuted" end
    end
    ui.paint(b.legend,"SetTextColor",legendRole)
    b.legendPlate:SetShown(b.wheel and not b.cornerLegend)
    updateKeyFonts(b)
    b.symbol:SetText(move and not direction and move[3] or "")
end

local dropActive
local function receive(b)
    local layer=b.widget.routes[H.layerNow()]
    local ok,msg=H.receiveCursor(b.key.id,layer)
    H.feedback(msg,ok)
    H.refreshDropTargets(true)
end
function H.refreshDropTargets(force)
    -- Leave idle mouse clicks on the secure action button. Only a carried
    -- payload needs the overlay that consumes clicks as placements.
    local combat=InCombatLockdown()
    local active=H.live and not combat and (H.isDraggingAbility() or GetCursorInfo()~=nil) or false
    if active==dropActive and not force then return end
    dropActive=active
    for _,v in ipairs(views) do
        for _,b in ipairs(v.tiles) do
            if not combat and b.arrangeDrag~=H.arranging then
                if H.arranging then b:RegisterForDrag("LeftButton") else b:RegisterForDrag() end
                b.arrangeDrag=H.arranging
            end
            b.dropTarget:SetShown(active and v.root:IsShown() and b:IsShown())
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
    for _,v in ipairs(views) do
        paintLock(v); H.enableTitleDrag(v,H.arranging==true)
    end
    ui.refreshHelp()
end

local hoveredKey
local function tooltip(b)
    if not b.key then return end
    hoveredKey=b
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    local a = b.displayAction
    local subtext=H.keySpellSubtext(b)
    if b.nativeSlot then GameTooltip:SetAction(b.nativeSlot)
    elseif b.displaySpellID then GameTooltip:SetSpellByID(subtext and b.assignedSpellID or b.displaySpellID)
    elseif b.displayItemID then GameTooltip:SetItemByID(b.displayItemID)
    else GameTooltip:SetText((a and H.actionLabel(a)) or (b.displayMove and b.displayMove[2]) or (b.displayBinding and GetBindingName(b.displayBinding)) or b.key.label) end
    if a and a.kind=="native" and b.displayBinding then ui.tooltipLine("Linked to "..GetBindingName(b.displayBinding),"hudMuted",true) end
    if a and a.kind=="macro" and (b.displaySpellID or b.displayItemID) then ui.tooltipLine(a.id,"hudMuted") end
    local input = H.live.inputs[b.key.id] or "Unmapped"
    local binding=b.key.label.."  /  "..input.."  /  "..H.layerName(b.displayLayer,b.displayStance)
    if subtext then
        -- Some clients already put the rank to the right of the spell name.
        local header=GameTooltipTextRight1
        local nativeText=header and header:IsShown() and header:GetText()
        if not H.public(nativeText) or nativeText~=subtext then binding=binding.."  /  "..subtext end
    end
    ui.tooltipLine(binding,"hudSecondary")
    if a and a.kind=="spell" and H.heldUnavailable(a.id) then
        ui.tooltipLine("Held casting needs a free slot on a Blizzard secondary action bar.","hudMuted",true)
    end
    if b.key.pair and input=="Unmapped" then
        ui.tooltipLine("Paired direction when the device sends both cardinals.","hudMuted",true)
    end
    ui.tooltipLine(b.displayMove and "Movement protected. Right-click to edit." or b.displayBinding and "Drop an ability to replace this shortcut." or "Drop an action here. Right-click to edit.","hudAccent")
    if H.arranging and a and not b.displayMove then
        ui.tooltipLine("Click to use. Drag to move. Replaced abilities go on your cursor.", "hudMuted")
    end
    GameTooltip:Show()
end
local function dropTooltip(target)
    local b=target:GetParent()
    local v=b.widget
    local layer=v.routes[H.layerNow()]
    local locked=b.displayMove
    b.rim:SetShown(not locked)
    if H.isDraggingAbility() then return end
    hoveredKey=target
    GameTooltip:SetOwner(target,"ANCHOR_RIGHT")
    local subtext=H.keySpellSubtext(b)
    local label=b.displayAction and H.actionLabel(b.displayAction)
    if subtext and label then label=label.." ("..subtext..")" end
    local hint="Drop onto "..H.ui.controlName(b.key,H.live.layout.family)
    GameTooltip:SetText(locked and b.displayMove[2] or hint)
    if subtext and label and not locked then ui.tooltipLine(label,"hudSecondary") end
    ui.tooltipLine(locked and "Movement protected on "..H.layers[layer].name or H.layers[layer].name,"hudAccent")
    if not locked and v.routes[1]==1 and layer~=1 then ui.tooltipLine("Release modifiers to drop on Base.","hudMuted") end
    GameTooltip:Show()
end
function H.refreshKeyTooltip()
    if not hoveredKey or not GameTooltip:IsShown() or GameTooltip:GetOwner()~=hoveredKey then return end
    if hoveredKey.dropTarget then tooltip(hoveredKey) else dropTooltip(hoveredKey) end
end
function H.makeDeviceArt(deck)
    local art={deck=deck,palm=deck:CreateTexture(nil,"BACKGROUND",nil,-2)}
    for _,name in ipairs({"shell","rightShell","cutLeft","endRight","topHem","bottomHem"}) do
        art[name]=deck:CreateTexture(nil,"BACKGROUND",nil,name:find("Hem") and 0 or -1)
    end
    for _,name in ipairs({"headerPaper","leftFlap","rightFlap"}) do
        art[name]=deck:CreateTexture(nil,"BACKGROUND",nil,1)
    end
    for _,name in ipairs({"rollLeft","rollBody","rollRight"}) do
        art[name]=deck:CreateTexture(nil,"BACKGROUND",nil,1)
        art[name]:SetTexture(media.."FoilRollEnds")
    end
    art.rollBody:SetTexCoord(.125,.875,0,.5)
    art.leftStamp=deck:CreateTexture(nil,"BACKGROUND",nil,1)
    art.rightStamp=deck:CreateTexture(nil,"BACKGROUND",nil,1)
    return art
end
H.wrapperHeaderHeight=.90 -- Key units above the playable device.
local rollHeight,rollOverlap=.58,.16
function H.deviceHeight(layout)
    -- Reserve the roll's footprint once so switching wrapper overrides in combat keeps keys stationary.
    if layout.family=="keyboard" and H.db.artwork then return layout.height+rollHeight-rollOverlap end
    return layout.height+(H.db.artwork and H.db.palm and layout.palmHeight or 0)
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
local useGameFace=locale=="koKR" or locale=="zhCN" or locale=="zhTW"

function H.fitWrapperTitle(title,name,room,wrapped)
    local palette=ui.paletteFor(title)
    local face=wrapped and not useGameFace and titleFaces[palette.lettering] or STANDARD_TEXT_FONT
    if title.wrapperFace~=face or title.onPaper~=wrapped then
        title:SetFont(face,wrapped and 15 or 12,wrapped and "" or "OUTLINE")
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
    if wrapped or title:GetStringWidth()>available then
        title:SetWidth(math.min(math.ceil(title:GetStringWidth()),available))
    end
end
local function setPrintOpacity(v,alpha)
    v.captionOpacity=alpha
    -- Fading the ink more gently keeps inactive names readable through patterned paper.
    local ink=(v.captionStock or v.paperHeader) and math.sqrt(math.max(0,math.min(1,alpha))) or alpha
    v.header:SetAlpha(ink); v.arrange:SetAlpha(ink); v.settingsButton:SetAlpha(ink)
    local stamps=v.peeling and v.peeling.stamps
    local left=stamps and stamps[v.leftStamp] or v.leftStamp
    local right=stamps and stamps[v.rightStamp] or v.rightStamp
    left:SetAlpha(ink); right:SetAlpha(ink)
end
local function styleCaption(v)
    local appearance=v.captionStock or v
    local on=appearance.paperHeader
    local header,lock,gear,title=v.header,v.arrange,v.settingsButton,v.title
    local l=v.layout
    local u=v.units
    local keyboard=l.family=="keyboard"
    local seam=l.seam or .30
    local left=keyboard and (v.joinLeft and seam or appearance.wrappedLeft and on and .021 or seam-.12) or .18
    local right=keyboard and (v.joinRight and seam+l.dockPitch or
        on and appearance.wrappedRight and l.wrapWidth-.021 or seam+l.dockPitch+.12) or 5.68
    local lockX=right-(on and keyboard and appearance.wrappedRight and seam+.319 or .43)
    if on and appearance.tornRight then lockX=right-1.20 end
    local textX=math.max(left+(on and appearance.tornLeft and 1.05 or .12),seam+.14)*u
    local foil=v.multipleBars==true and H.live.foil
    local mark=v.multipleBars==true and H.live.printMark
    v.captionFoil,v.captionMark=H.live.foil,H.live.printMark
    local cueWidth=(foil and 18 or 0)+(mark and 11 or 0)
    if cueWidth>0 then
        local paperStart=left*u+(on and appearance.tornLeft and .85*u or 2)
        textX=math.max(textX,paperStart+cueWidth)
    end
    local room=(v.joinRight and right*u-5 or lockX*u-lock:GetWidth()/2-2-gear:GetWidth()-4)-textX
    local label=v.layerLabel or "Base"
    if v.captionMode~=on then
        v.captionMode=on
        setPrintOpacity(v,v.captionOpacity or 1)
        header:ClearAllPoints(); lock:ClearAllPoints()
        v.rail:SetShown(not on)
        for _,button in ipairs({lock,gear}) do
            button.rail:SetShown(not on); button.highlight:SetShown(not on)
            button.sealStock:SetShown(on); button.seal:SetShown(on); button.sealHighlight:SetShown(on)
            button.icon:SetSize(on and 12 or 16,on and 12 or 16)
        end
        ui.paint(gear.icon,"SetVertexColor",on and "wrapperInk" or "hudInk")
        paintLock(v)
    end
    local height=on and H.wrapperHeaderHeight*u or 20
    local center=height/2
    header:SetPoint("LEFT",v.deck,"TOPLEFT",left*u,center)
    header:SetSize((right-left)*u,height)
    local inkY=on and (H.wrapperHeaderHeight-.36)*u-center or 0
    local inset=on and 0 or 8
    title:SetPoint("LEFT",header,"LEFT",textX-left*u+inset,inkY)
    H.fitWrapperTitle(title,label,room-inset,on)
    local active=v.activeCaption==true
    v.foilTab:SetShown(foil and active)
    v.printMark:SetShown(mark)
    v.underline:SetShown(mark and active)
    if foil then
        v.foilTab:SetPoint("TOPLEFT",header,"TOPLEFT",textX-left*u+inset-cueWidth,6)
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
    lock:SetShown(not v.joinRight); gear:SetShown(not v.joinRight)
    local titleInk="hudInk"
    if on then titleInk="wrapperInk"
    elseif v.multipleBars then titleInk=active and "hudAccent" or "hudMuted" end
    ui.paint(title,"SetTextColor",titleInk)
end

local function headerTears(art)
    local leftContinues=art.joinLeft and art.leftBar and art.leftBar.wrapped
    local rightContinues=art.joinRight and art.rightBar and art.rightBar.wrapped
    return not (art.wrappedLeft or leftContinues),not (art.wrappedRight or rightContinues)
end

local function placeWrapperHeader(art,palette,continuous)
    local l,u=art.layout,art.units
    local on=art.showArtwork and art.wrapped
    art.paperHeader=on
    local path=ui.media..palette.artwork.."WrapperHeaderEnds"
    if art.headerPath~=path then
        art.headerPath=path
        for _,part in ipairs({art.headerPaper,art.leftFlap,art.rightFlap}) do part:SetTexture(path) end
    end
    art.headerPaper:SetShown(on)
    local keyboard=l.family=="keyboard"
    local tornLeft,tornRight=headerTears(art)
    if continuous then tornLeft,tornRight=false,false end
    art.tornLeft,art.tornRight=tornLeft,tornRight
    art.leftFlap:SetShown(on and keyboard and (art.wrappedLeft or tornLeft))
    art.rightFlap:SetShown(on and (not keyboard or art.wrappedRight or tornRight))
    local top=-H.wrapperHeaderHeight
    if on and keyboard then
        local x=l.seam
        local columns=art.wrappedRight and l.wrapWidth-2*x-l.bottomStagger or l.dockPitch
        local full=H.layouts.ansi
        local origin=96/1024
        local cell=(800/1024)/(full.wrapWidth-2*full.seam)
        local first=tornLeft and 1 or 0
        local last=tornRight and columns-1 or columns
        region(art.headerPaper,art.deck,x+first,top,last-first,1,u)
        art.headerPaper:SetTexCoord(origin+cell*first,origin+cell*last,0,.25)
        if tornLeft then
            region(art.leftFlap,art.deck,x,top,1,1,u)
            art.leftFlap:SetTexCoord(origin,origin+cell,.5,.75)
        elseif art.wrappedLeft then
            region(art.leftFlap,art.deck,.021,top,x-.021,1,u)
            art.leftFlap:SetTexCoord(0,origin,0,.25)
        end
        if tornRight then
            region(art.rightFlap,art.deck,x+last,top,1,1,u)
            art.rightFlap:SetTexCoord(origin+cell*last,origin+cell*columns,.5,.75)
        elseif art.wrappedRight then
            region(art.rightFlap,art.deck,x+columns,top,l.wrapWidth-.021-x-columns,1,u)
            if palette.id=="peppermintbark" and art.layoutID~="ansi" then
                local leftHand=art.layoutID=="left"
                art.rightFlap:SetTexCoord(leftHand and 0 or 896/1024,leftHand and origin or 1,.5,.75)
            else
                art.rightFlap:SetTexCoord(896/1024,1,0,.25)
            end
        end
    elseif on then
        -- The two ends of the sloping keypad roof can tear independently.
        local half=l.width/2
        region(art.headerPaper,art.deck,0,top,half,1.68,u)
        region(art.rightFlap,art.deck,half,top,half,1.68,u)
        local leftRow=tornLeft and .75 or .25
        local rightRow=tornRight and .75 or .25
        art.headerPaper:SetTexCoord(0,.5,leftRow,leftRow+.25)
        art.rightFlap:SetTexCoord(.5,1,rightRow,rightRow+.25)
    end
    if art.header then styleCaption(art) end
end

local function placeHems(art)
    local l=art.layout
    local width=l.wrapWidth
    local height=l.height+(art.hemPalm and l.palmHeight or 0)
    for row,tex in ipairs({art.topHem,art.bottomHem}) do
        local bottom=row==2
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
        region(tex,art.deck,start,bottom and height/2 or 0,finish-start,height/2,art.units)
        if art.hemPalm then tex:SetTexCoord(0,1,bottom and .5 or 0,bottom and 1 or .5)
        else tex:SetTexCoord(u1,u2,bottom and .75 or .5,bottom and 1 or .75) end
    end
end
function H.foilSpan(art,continuousOnly)
    local layout=art.layout
    local seam=layout.seam+layout.bottomStagger
    local last=layout.keys[#layout.keys]
    local joinedLeft=art.joinLeft and (not continuousOnly or not art.tornLeft)
    local joinedRight=art.joinRight and (not continuousOnly or not art.tornRight)
    local start=joinedLeft and seam or (art.wrappedLeft and 1.62 or seam-.12)
    local finish=joinedRight and seam+layout.dockPitch or (art.wrappedRight and layout.wrapWidth-.64 or last.x+last.w+.17)
    return start,finish
end

local function placeFoilRoll(art)
    local l=art.layout
    local visible=art.showArtwork and art.wrapped and l.family=="keyboard"
    art.rollBody:SetShown(visible)
    local leftCap=art.wrappedLeft or art.tornLeft
    local rightCap=art.wrappedRight or art.tornRight
    art.rollLeft:SetShown(visible and leftCap); art.rollRight:SetShown(visible and rightCap)
    if not visible then return end
    local geometry=H.peelGeometry(art)
    if geometry and art.foilGeometry~=geometry then
        art.foilGeometry=geometry
        local path=media.."PeelRest"..geometry
        art.rollLeft:SetTexture(path); art.rollBody:SetTexture(path); art.rollRight:SetTexture(path)
    end
    local start,finish=H.foilSpan(art,false)
    local y,cap=l.height-rollOverlap,.50
    region(art.rollLeft,art.deck,start,y,cap,rollHeight,art.units)
    local leftRow=art.tornLeft and .5 or 0
    local rightRow=art.tornRight and .5 or 0
    art.rollLeft:SetTexCoord(0,.125,leftRow,leftRow+.5)
    art.rollRight:SetTexCoord(.875,1,rightRow,rightRow+.5)
    local bodyStart=start+(leftCap and cap or 0)
    local bodyEnd=finish-(rightCap and cap or 0)
    region(art.rollBody,art.deck,bodyStart,y,bodyEnd-bodyStart,rollHeight,art.units)
    region(art.rollRight,art.deck,finish-cap,y,cap,rollHeight,art.units)
end

local function showWrapperStamps(art,left,right)
    local keyboard=art.layout.family=="keyboard"
    local sameFlavor=keyboard and left.wrappedLeft and right.wrappedRight
        and ui.paletteFor(left.deck)==ui.paletteFor(right.deck)
    -- A continuous wrapper prints each exposed flavor once. When the two
    -- ends match, keep the mark on the keyboard's usual wrapping side.
    local preferRight=art.layoutID=="right"
    art.leftStamp:SetShown(art.showArtwork and art.wrappedLeft and (keyboard or art.hemPalm)
        and not (sameFlavor and preferRight))
    art.rightStamp:SetShown(art.showArtwork and art.wrappedRight and keyboard
        and not (sameFlavor and not preferRight))
end

function H.paintBarEnds(art,palette)
    placeWrapperHeader(art,palette)
    placeFoilRoll(art)
    local name=ui.media..palette.artwork..artFiles[art.layoutID].."Ends"
    if art.endPath~=name then
        art.endPath=name
        art.cutLeft:SetTexture(name); art.endRight:SetTexture(name)
        local stamp=ui.media..palette.artwork.."WrapperStamp"
        art.leftStamp:SetTexture(stamp); art.rightStamp:SetTexture(stamp)
    end
    local hem=art.hemPalm and (ui.media..palette.artwork.."TartarusPalmHems") or name
    if art.hemPath~=hem then
        art.hemPath=hem
        art.topHem:SetTexture(hem); art.bottomHem:SetTexture(hem)
    end
    local right=art.joinRight or art.wrappedRight
    art.shell:SetShown(art.showArtwork and not art.joinLeft)
    art.cutLeft:SetShown(art.showArtwork and art.joinLeft)
    art.rightShell:SetShown(art.showArtwork and not right)
    art.endRight:SetShown(art.showArtwork and right)
    if art.joinRight then art.endRight:SetTexCoord(.5,1,0,.5) else art.endRight:SetTexCoord(0,.5,.5,1) end
    showWrapperStamps(art,art,art)
    local both=art.showArtwork and art.wrappedLeft and art.wrappedRight
    art.topHem:SetShown(both); art.bottomHem:SetShown(both)
end
-- Only decorative regions move. The real bare mold, keys and their secure
-- buttons stay at their final positions for the entire reveal.
function H.prepareUnwrapStock(v,peel)
    local frame=peel.frame
    local stock=v.peelRegions.stock
    if not stock then
        stock={textures={},deck=CreateFrame("Frame",nil,frame)}
        v.peelRegions.stock=stock
        stock.deck:EnableMouse(false)
        for _,name in ipairs({"shell","endRight","topHem","bottomHem","headerPaper","leftFlap","rightFlap","leftStamp","rightStamp"}) do
            local stamp=name=="leftStamp" or name=="rightStamp"
            local tex=frame:CreateTexture(nil,stamp and "OVERLAY" or "BACKGROUND",nil,
                stamp and 1 or (name=="shell" or name=="endRight") and -2 or 0)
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
    local half=l.width/2
    stock.units,stock.layout,stock.layoutID=u,l,v.layoutID
    stock.showArtwork,stock.wrapped=true,true
    stock.joinLeft,stock.joinRight=v.joinLeft,v.joinRight
    stock.wrappedLeft,stock.wrappedRight=not v.joinLeft,not v.joinRight
    stock.deck:SetSize(l.wrapWidth*u,l.height*u)
    stock.deck:SetPoint("TOPLEFT",frame,"TOPLEFT",0,-H.wrapperHeaderHeight*u)
    for _,anchor in ipairs({stock.leftAnchor,stock.rightAnchor}) do
        anchor:ClearAllPoints(); anchor:SetPoint("TOPLEFT",stock.deck,"TOPLEFT",0,0)
    end
    local path=media..palette.artwork..artFiles[v.layoutID]
    local masks=media.."Unwrap"..peel.geometry:sub(1,-3)
    stock.leftMask:SetTexture(masks.."LeftMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    stock.rightMask:SetTexture(masks.."RightMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    stock.shell:SetTexture(path); stock.shell:SetTexCoord(0,.5,0,1)
    stock.endRight:SetTexture(path.."Ends"); stock.endRight:SetTexCoord(0,.5,.5,1)
    region(stock.shell,stock.leftAnchor,0,0,half,l.height,u)
    region(stock.endRight,stock.rightAnchor,half,0,l.wrapWidth-half,l.height,u)
    stock.shell:SetShown(stock.wrappedLeft); stock.endRight:SetShown(stock.wrappedRight)
    for _,hem in ipairs({stock.topHem,stock.bottomHem}) do hem:SetTexture(path.."Ends"); hem:Show() end
    placeHems(stock)
    placeWrapperHeader(stock,palette,true)
    local size=1.1
    region(stock.leftStamp,stock.leftAnchor,.62-size/2,l.height-.621-size/2,size,size,u)
    region(stock.rightStamp,stock.rightAnchor,l.wrapWidth-.62-size/2,.621-size/2,size,size,u)
    local first,last=v,v
    while first.leftBar do first=first.leftBar end
    while last.rightBar do last=last.rightBar end
    local same=ui.paletteFor(first.deck)==ui.paletteFor(last.deck)
    stock.leftStamp:SetTexture(media..palette.artwork.."WrapperStamp")
    stock.rightStamp:SetTexture(media..palette.artwork.."WrapperStamp")
    stock.leftStamp:SetShown(stock.wrappedLeft and (not same or v.layoutID~="right"))
    stock.rightStamp:SetShown(stock.wrappedRight and (not same or v.layoutID=="right"))
    peel.stock=stock
    if v.header then
        v.captionStock=stock
        stock.headerLevel=v.header:GetFrameLevel()
        stock.lockLevel=v.arrange:GetFrameLevel()
        stock.gearLevel=v.settingsButton:GetFrameLevel()
        -- The title and both clickable controls print above the closed label,
        -- including the highest member of an eight-bar panorama.
        local level=frame:GetFrameLevel()+#H.layers
        v.header:SetFrameLevel(level)
        v.arrange:SetFrameLevel(level+1)
        v.settingsButton:SetFrameLevel(level+1)
        styleCaption(v)
    elseif v.isSettingsPreview then
        if not stock.caption then
            stock.caption=font(frame,15,"LEFT",0,0)
            stock.caption:SetJustifyH("LEFT"); stock.caption:SetWordWrap(false)
        end
        stock.caption:SetPoint("LEFT",stock.deck,"TOPLEFT",(l.seam+.14)*u,.54*u)
        local layer=v.previewLayer or (v.settings and H.widgetHome(H.viewSettings(v.layoutID),v.settings)) or 1
        local name=H.layerName(layer,layer==1 and H.currentStance() or 0)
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
        styleCaption(v)
    end
end

function H.setBarJoins(art,left,right)
    left,right=not not left,not not right
    if art.joinLeft~=left or art.joinRight~=right then
        ui.setBarEnds(art.deck,art,art.styleBar,left,right)
        placeHems(art)
    end
end
function H.deviceArt(deck,art,layout,units,settings)
    art.deck,art.layout,art.layoutID,art.units=deck,layout,H.db.layout,units
    art.showArtwork=H.db.artwork
    art.hemPalm=layout.palmHeight and H.db.palm
    -- The printing stays upright on either cuff. The Tartarus palm uses its wider paper field.
    if layout.family=="keyboard" then
        local size=1.1
        region(art.leftStamp,deck,.62-size/2,layout.height-.621-size/2,size,size,units)
        region(art.rightStamp,deck,layout.wrapWidth-.62-size/2,.621-size/2,size,size,units)
    else
        region(art.leftStamp,deck,3.04-.45,6.70-.45,.90,.90,units)
    end
    local half=layout.width/2
    for _,t in ipairs({art.shell,art.cutLeft}) do region(t,deck,0,0,half,layout.height,units) end
    region(art.rightShell,deck,half,0,half,layout.height,units)
    region(art.endRight,deck,half,0,layout.wrapWidth-half,layout.height,units)
    art.shell:SetTexCoord(0,.5,0,1); art.rightShell:SetTexCoord(.5,1,0,1)
    art.cutLeft:SetTexCoord(0,.5,0,.5)
    for _,t in ipairs({art.shell,art.rightShell}) do
        ui.tintHardware(t,"hardware"); ui.setHardwareTexture(t,artFiles[H.db.layout])
    end
    ui.tintHardware(art.palm,"hardware")
    region(art.palm,deck,0,0,layout.width,layout.height+(layout.palmHeight or 0),units)
    if H.layouts.tartarus then ui.setHardwareTexture(art.palm,"TartarusPalm") end
    art.palm:SetShown(H.db.artwork and H.db.palm and layout.palmHeight~=nil)
    ui.setBarEnds(deck,art,settings,false,false)
    H.paintBarEnds(art,ui.paletteFor(deck)); placeHems(art)
end
function H.updateWrapHems()
    for _,v in ipairs(views) do
        if v.root:IsShown() and v.endPath and (v.leftBar or v.rightBar) then
            local left,right=v,v
            while left.leftBar and left.leftBar.wrapped do left=left.leftBar end
            while right.rightBar and right.rightBar.wrapped do right=right.rightBar end
            showWrapperStamps(v,left,right)
            local hem=v.showArtwork and v.wrapped and left.wrappedLeft and right.wrappedRight
            v.topHem:SetShown(hem); v.bottomHem:SetShown(hem)
            if v.paperHeader then
                local tornLeft,tornRight=headerTears(v)
                if v.tornLeft~=tornLeft or v.tornRight~=tornRight then
                    placeWrapperHeader(v,ui.paletteFor(v.deck))
                    placeFoilRoll(v)
                end
            end
        end
    end
end

local function titleButton(root,header,icon)
    local button=CreateFrame("Button",nil,root)
    button:SetFrameLevel(header:GetFrameLevel()+1)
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

local function makeView()
    local root = CreateFrame("Frame",nil,UIParent)
    root:SetClampedToScreen(true)
    root:SetFrameStrata("MEDIUM")
    ui.registerDevice(root)
    H.registerDragSurface(root)
    local v = {root=root, tiles={}}
    local deck = CreateFrame("Frame",nil,root)
    v.deck = deck
    for name,part in pairs(H.makeDeviceArt(deck)) do v[name]=part end
    local header = CreateFrame("Frame",nil,root)
    v.header = header
    header:SetSize(136,18)
    v.rail = texture(header,"BACKGROUND","rail")
    v.title = font(header,12,"LEFT",8,0)
    v.title:SetJustifyH("LEFT"); v.title:SetWordWrap(false)
    v.foilTab=header:CreateTexture(nil,"OVERLAY")
    v.foilTab:SetTexture(media.."LayerCues"); v.foilTab:SetTexCoord(0,.5,0,1); v.foilTab:SetSize(17,22)
    v.printMark=header:CreateTexture(nil,"OVERLAY")
    v.printMark:SetTexture(media.."LayerCues"); v.printMark:SetSize(9,9)
    v.printMark:SetPoint("RIGHT",v.title,"LEFT",-2,0)
    v.underline=header:CreateTexture(nil,"ARTWORK")
    v.underline:SetHeight(1.5); v.underline:SetPoint("TOPLEFT",v.title,"BOTTOMLEFT",0,-1)
    local arrange=titleButton(root,header,"Arrange")
    local gear=titleButton(root,header,"SettingsGear")
    v.arrange,v.settingsButton=arrange,gear
    gear:SetPoint("RIGHT",arrange,"LEFT",-2,0)
    local function onlySettingsButton()
        for _,other in ipairs(views) do
            if other~=v and other.settingsButton:IsVisible() then return false end
        end
        return true
    end
    ui.help(gear,"ChocolateBars settings",function()
        if onlySettingsButton() then return "Open Shared defaults for all your bars in Blizzard AddOn Settings outside combat." end
        return "Open settings for this bar or its snapped group outside combat. The gear selects the active layer if it belongs to this group."
    end)
    gear:SetScript("OnClick",function()
        if onlySettingsButton() then H.openSharedDefaults(); return end
        local layer=H.layerNow()
        local member=v
        while member and member.displayLayer~=layer do member=member.leftBar end
        local bar=member or v
        H.openEditor(nil,bar.displayLayer,bar.settings)
    end)
    ui.help(arrange,function() return H.arranging and "Finish arranging" or "Arrange abilities" end,function()
        if H.arranging then return "Click an ability to use it, or drag it to move it. A replaced ability goes on your cursor. Click the open padlock to lock the bars and abilities in place. Drag off a layer and right-click to remove the ability. Press Escape to cancel a drag. Changes are saved immediately." end
        return "Click the closed padlock outside combat and Edit Mode to unlock arrangement. Drag a title bar to move it. Drag an ability to move it. If you replace an explicit mapping, click another key to place the ability now on your cursor. Drag off the layer and right-click to remove it."
    end)
    arrange:SetScript("OnClick",function() H.setArranging(not H.arranging) end)
    ui.help(header,function()
        return v.layerLabel or "ChocolateBars settings"
    end,function()
        if H.arranging then return "Drag the title bar to move this bar. Drag the anchor to move its group or pull an attached bar away to break it off. Hold Ctrl to snap to the global Edit Mode grid." end
        return "Unlock Arrange with the padlock to drag bars by their titles."
    end)
    return v
end
local function paintTile(b,layer,stance,force)
    local id=b.key.id
    local input,r=H.live.inputs[id],H.live.records[id]
    local a=H.displayCellAction(r,layer,stance)
    local temporary=b.temporaryIndices and b.temporaryIndices[layer]
    if temporary and H.isTemporaryPage() and GetActionButtonForID then
        local native=GetActionButtonForID(temporary)
        a=native and native.action and {kind="native",id=native.action} or nil
    end
    if a~=b.displayAction or (force and a) then H.paintAction(b,a) end
    b.displayLayer,b.displayAction,b.displayStance=layer,a,stance
    local mod=H.modKeys[input or ""] or (not input and b.key.role)
    local mask=layer-1
    local on=mod=="SHIFT" and mask%2==1 or mod=="CTRL" and math.floor(mask/2)%2==1 or mod=="ALT" and mask>=4
    H.styleTile(b,a,layer==1 and r and r.move,false,on,H.cellBinding(r,layer))
end
local matteRegions={"shell","rightShell","cutLeft","endRight","headerPaper","leftFlap","rightFlap","topHem","bottomHem","palm"}
local function setMatteTexture(texture,matte)
    if texture.SetDesaturation then texture:SetDesaturation(matte and .67 or 0)
    else texture:SetDesaturated(matte) end
end
local function setMatte(v,matte)
    if v.matte==matte then return end
    v.matte=matte
    for _,name in ipairs(matteRegions) do
        local texture=v[name]
        setMatteTexture(texture,matte)
        ui.tintHardware(texture,matte and "matteHardware" or "hardware")
    end
    for _,b in ipairs(v.tiles) do
        setMatteTexture(b.cap,matte); setMatteTexture(b.pressedCap,matte)
        tintCaps(b)
    end
end
local function paintViewOpacity(v,active)
    local inactive=H.live.multipleBars==true and not active and not hudPeeling
    setMatte(v,inactive and H.live.matte)
    local alpha=inactive and H.live.inactive or 1
    local rootAlpha=hudPeeling and 1 or v.barOpacity
    if v.root:GetAlpha()~=rootAlpha then v.root:SetAlpha(rootAlpha) end
    if v.captionOpacity~=alpha then setPrintOpacity(v,alpha) end
    v.headerPaper:SetAlpha(alpha); v.leftFlap:SetAlpha(alpha); v.rightFlap:SetAlpha(alpha)
    v.shell:SetAlpha(alpha); v.palm:SetAlpha(alpha)
    v.rightShell:SetAlpha(alpha); v.cutLeft:SetAlpha(alpha); v.endRight:SetAlpha(alpha)
    v.topHem:SetAlpha(alpha); v.bottomHem:SetAlpha(alpha)
    H.setFoilOpacity(v,alpha)
    for _,b in ipairs(v.tiles) do
        b.face:SetAlpha(alpha); b.pressedCap:SetAlpha(alpha)
    end
end

function H.setHUDPeeling(playing)
    if hudPeeling==playing then return end
    hudPeeling=playing
    local active=H.layerNow()
    for _,v in ipairs(views) do
        if v.root:IsShown() and v.displayLayer then paintViewOpacity(v,v.displayLayer==active) end
    end
end

function H.refreshHUD(force)
    if not H.live then return end
    local active=H.layerNow()
    local currentStance=H.currentStance(H.live.stanceBySlot)
    local activeView
    wipe(rangeTiles)
    for _,v in ipairs(views) do
        if v.root:IsShown() then
            local layer=v.routes[active]
            v.displayLayer=layer
            ui.showDeviceLayer(v.root,layer)
            local stance=layer==1 and currentStance or 0
            local isActive=layer==active
            if isActive then activeView=v end
            local label=H.layerName(layer,stance)
            if v.layerLabel~=label or v.activeCaption~=isActive or v.multipleBars~=H.live.multipleBars
                or v.captionFoil~=H.live.foil or v.captionMark~=H.live.printMark then
                v.layerLabel,v.activeCaption,v.multipleBars=label,isActive,H.live.multipleBars
                styleCaption(v)
            end
            paintViewOpacity(v,isActive)
            for i=1,#H.live.layout.keys do
                local b=v.tiles[i]
                if force or b.displayLayer~=layer or b.displayStance~=stance then paintTile(b,layer,stance,force) end
                if b.nativeSlot or b.displaySpellID or b.displayItemID then rangeTiles[#rangeTiles+1]=b end
            end
        end
    end
    H.updateWrapHems()
    H.refreshHUDPeels()
    H.trackPressedView(activeView,active)
    if force then H.refreshKeyTooltip() end
end
function H.hudAnchor(id,layer)
    for _,v in ipairs(views) do
        if v.root:IsShown() and v.routes[layer]==layer then
            for _,b in ipairs(v.tiles) do if b:IsShown() and b.key.id==id then return b end end
        end
    end
    for _,v in ipairs(views) do if v.root:IsShown() then return v.root end end
end
local function setupView(v,layout,group,s,index,home,pressInputs)
    local root,deck=v.root,v.deck
    if v.settings~=s then H.releaseEditView(v) end
    v.settings=s
    v.matte=nil -- Device and key textures are rebound when the layout is rebuilt.
    v.widgetName=H.widgetName(index)
    v.routes={}
    for n=1,#H.layers do v.routes[n]=H.ownsLayer(group,s,n) and n or home end
    ui.showDeviceLayer(root,v.routes[H.layerNow()])
    local height=H.deviceHeight(layout)
    local headroom=H.db.artwork and H.wrapperHeaderHeight*unit or 20
    -- Reserve the same space for every modifier so a cosmetic switch in combat
    -- never needs to reposition the secure keys, including on snapped bars.
    deck:SetPoint("TOPLEFT",0,-headroom); deck:SetSize(layout.width*unit,height*unit)
    root:SetSize(layout.width*unit,height*unit+headroom)
    v.barOpacity=s.opacity
    H.deviceArt(deck,v,layout,unit,s)
    for i,k in ipairs(layout.keys) do
        local b=v.tiles[i]
        if not b then
            b=H.makeTile(deck,true)
            b:SetScript("OnEnter",tooltip)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            b:HookScript("OnClick",function(self,button,down)
                if button=="RightButton" and not down then H.openEditor(self.key.id,v.routes[H.layerNow()]) end
            end)
            local function place()
                if H.dropAbilityOn(b) then return end
                if H.hasDropPayload() then receive(b) end
            end
            H.registerDragTarget(b,b)
            b:SetScript("OnDragStart",function(self) if H.arranging then H.startAbilityDrag(self) end end)
            b:SetScript("OnDragStop",H.finishAbilityDrag)
            b:SetScript("OnReceiveDrag",place)
            local target=CreateFrame("Button",nil,b)
            target:SetAllPoints(b); target:SetFrameLevel(b.recharge:GetFrameLevel()+5)
            H.registerDragTarget(target,b)
            H.watchKeyClicks(target,b)
            target:RegisterForClicks("LeftButtonUp","RightButtonUp")
            target:SetScript("OnReceiveDrag",place)
            target:SetScript("OnClick",function(_,button)
                if button=="RightButton" then
                    if H.isDraggingAbility() then H.cancelAbilityDrag()
                    elseif not GetCursorInfo() then H.openEditor(b.key.id,v.routes[H.layerNow()]) end
                else place() end
            end)
            target:SetScript("OnEnter",dropTooltip)
            target:SetScript("OnLeave",function() b.rim:Hide(); GameTooltip:Hide() end)
            target:Hide(); b.dropTarget=target
            v.tiles[i]=b
        end
        b.widget=v
        b.baked=H.db.artwork
        b.pressInput=pressInputs[k.id]; b.wheelUntil=0
        b.displayLayer=nil
        local r=H.live.records[k.id] or {}
        b.temporaryIndices={}
        b:SetAttribute("hc-has-slot",nil)
        for n,layer in ipairs(H.layers) do
            local shown=v.routes[n]
            b:SetAttribute(layer.prefix.."hc-base1",shown==1)
            local token=H.live.inputs[k.id]
            local owned=r[shown] or (shown==1 and r.hasStanceAction)
            local index=owned and H.specialIndex(token and H.layers[shown].prefix:upper()..token,r.temporarySlots and r.temporarySlots[shown])
            b.temporaryIndices[shown]=index
            H.prepareSlotClick(b,layer.prefix,index,H.cellBinding(r,shown))
            H.setAction(b,layer.prefix,r[shown])
        end
        b:SetAttribute("hc-widget",true)
        H.setStanceActions(b,home==1 and r.stances or nil)
        H.placeTile(b,deck,k,unit)
    end
    for i=#layout.keys+1,#v.tiles do v.tiles[i]:Hide() end
    root:Show(); H.editView(v)
end
function H.forEachVisibleHUDAction(visit)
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
function H.refreshHUDPeels()
    for _,v in ipairs(views) do H.refreshWrapperPeel(v) end
    H.syncSnappedPeels()
end
function H.revealStartupBars(initialLogin) H.playStartupPeels(views,initialLogin) end

function H.hideHUD()
    H.finishWrapperPeels()
    H.trackPressedView(nil,nil)
    wipe(rangeTiles)
    for _,v in ipairs(views) do v.root:Hide() end
end
function H.layoutHUD(layout,settings)
    local used=0
    local pressInputs=H.pressInputs(layout,H.live.inputs)
    if H.db.enabled then
        for i,w in ipairs(settings.widgets) do
            local home=H.widgetHome(settings,w)
            if home then
                used=used+1
                views[used]=views[used] or makeView()
                setupView(views[used],layout,settings,w,i,home,pressInputs)
            end
        end
    end
    for i=used+1,#views do H.releaseEditView(views[i]); views[i].root:Hide() end
    H.live.multipleBars=used>1
    H.positionBars()
    H.refreshHUD(true)
    H.refreshDropTargets(true)
    H.updateArrangeButtons()
end

function H.refreshRange()
    for _,tile in ipairs(rangeTiles) do H.updateUsability(tile) end
end

function H.refreshInactiveCues()
    if not H.live then return end
    H.snapshotInactiveCues(H.live)
    H.refreshHUD(false)
end

function H.applyAppearance()
    if InCombatLockdown() then H.pending=true; return end
    if not H.live then return end
    for _,v in ipairs(views) do
        if v.root:IsShown() then
            v.barOpacity=v.settings.opacity
        end
    end
    H.positionBars(true)
    H.refreshHUD(false)
end
