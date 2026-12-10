local _, H = ...
local unit = 36
local views = {}
local cooldownFrames={}
local countdownFonts={}
local countdownSetting="countdownForCooldowns"
local function updateCooldownNumbers()
    local hide=CVarCallbackRegistry:GetCVarValueBool(countdownSetting)~=true
    for _,cooldown in ipairs(cooldownFrames) do cooldown:SetHideCountdownNumbers(hide) end
end
function H.watchCooldownNumbers()
    CVarCallbackRegistry:SetCVarCachable(countdownSetting)
    CVarCallbackRegistry:RegisterCallback(countdownSetting,updateCooldownNumbers,H)
end
local rangeTiles, rangeStates = {}, {}
local media = "Interface\\AddOns\\HandCaster\\Media\\"
local function texture(parent,layer,r,g,b,a)
    local t = parent:CreateTexture(nil,layer)
    t:SetAllPoints()
    t:SetColorTexture(r,g,b,a)
    return t
end
local function font(parent,size,anchor,x,y)
    local t = parent:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    t:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE")
    t:SetPoint(anchor,x,y)
    t:SetTextColor(.91,.95,.97)
    return t
end
function H.makeTile(parent,secure)
    local b = CreateFrame("Button",nil,parent,secure and "SecureActionButtonTemplate" or nil)
    if secure then H.initSecureButton(b) end
    local face = CreateFrame("Frame",nil,b)
    face:SetAllPoints()
    face:EnableMouse(false)
    b.face = face
    b.cap=face:CreateTexture(nil,"BACKGROUND")
    b.cap:SetAllPoints()
    b.rim=face:CreateTexture(nil,"BORDER")
    b.rim:SetAllPoints(); b.rim:SetTexture(media.."KeyRim")
    b.rim:Hide()
    b.arrow=face:CreateTexture(nil,"ARTWORK"); b.arrow:SetTexture(media.."Directions"); b.arrow:Hide()
    b.wideRim=CreateFrame("Frame",nil,face,"BackdropTemplate")
    b.wideRim:SetAllPoints(); b.wideRim:SetBackdrop({edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    b.wideRim:SetBackdropBorderColor(unpack(H.ui.gold)); b.wideRim:EnableMouse(false); b.wideRim:Hide()
    b.icon = face:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetTexCoord(.07,.93,.07,.93)
    for _,field in ipairs({"cd","recharge"}) do
        local cd = CreateFrame("Cooldown",nil,face,"CooldownFrameTemplate")
        cd:SetAllPoints(b.icon)
        cd:EnableMouse(false)
        cd:SetDrawEdge(false)
        if field=="recharge" then
            cd:SetDrawSwipe(false)
            cd:SetDrawEdge(true)
            cd:SetHideCountdownNumbers(true)
        else
            cooldownFrames[#cooldownFrames+1]=cd
            cd:SetHideCountdownNumbers(CVarCallbackRegistry:GetCVarValueBool(countdownSetting)~=true)
        end
        b[field] = cd
    end
    local legend = CreateFrame("Frame",nil,face)
    legend:SetAllPoints()
    legend:EnableMouse(false)
    legend:SetFrameLevel(b.recharge:GetFrameLevel()+2)
    b.activeGlow=legend:CreateTexture(nil,"BACKGROUND",nil,-1)
    b.activeGlow:SetAllPoints(b.icon)
    b.activeGlow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.activeGlow:SetBlendMode("ADD")
    b.activeGlow:SetAlpha(0)
    b.legend = font(legend,11,"CENTER",0,1)
    b.legendPlate=legend:CreateTexture(nil,"BACKGROUND")
    b.legendPlate:SetColorTexture(.035,.035,.04,.86)
    b.count = font(legend,11,"TOPRIGHT",-2,-1)
    b.symbol = font(legend,12,"CENTER",0,2)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    return b
end
function H.placeTile(b,deck,k,size)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT",deck,"TOPLEFT",k.x*size,-k.y*size)
    b:SetSize(k.w*size,k.h*size)
    local iconSize = math.max(6,math.min(k.w*size-7,k.h*size-7,size-5))
    b.icon:SetSize(iconSize,iconSize)
    -- Font size is in local keycap units. The native countdown inherits the
    -- view scale through its cooldown frame, including separate layer views.
    local digitSize=math.max(6,math.floor(iconSize*.48+.5))
    if not countdownFonts[digitSize] then
        local name="HandCasterCountdown"..digitSize
        CreateFont(name):SetFont(STANDARD_TEXT_FONT,digitSize,"OUTLINE")
        countdownFonts[digitSize]=name
    end
    b.cd:SetCountdownFont(countdownFonts[digitSize])
    b.legend:SetFont(STANDARD_TEXT_FONT,math.max(8,math.min(11,k.h*size*.45)),"OUTLINE")
    b.cap:SetTexture(media..(k.id:match("^PAD") and "PadKey" or (k.id=="WU" or k.id=="WC" or k.id=="WD") and "Roller" or "Keycap"))
    local short={BACKSPACE="Bksp",PRINTSCREEN="Prt",SCROLLLOCK="Scr",PAGEUP="PgU",PAGEDOWN="PgD",NUMPADENTER="Ent",WC="Mid",WU="Up",WD="Dn"}
    short.PAUSE="Pau"; short.HOME="Hm"
    b.keyLabel=size<33 and short[k.id] or nil
    b.keyLabel=b.keyLabel or k.label
    b.legend:SetText(b.keyLabel)
    b.legendPlate:ClearAllPoints()
    b.legendPlate:SetPoint("BOTTOMLEFT",2,2)
    b.legendPlate:SetSize(math.min(k.w*size-4,5+#b.keyLabel*6),13)
    local directions={PADN=0,PADNE=1,PADE=2,PADSE=3,PADS=4,PADSW=5,PADW=6,PADNW=7,UP=0,RIGHT=2,DOWN=4,LEFT=6}
    b.dir=directions[k.id]
    local shift=k.id:match("^PAD") and size*.19 or 0
    local angle=(b.dir or 0)*math.pi/4
    b.arrow:ClearAllPoints(); b.arrow:SetPoint("CENTER",-math.sin(angle)*shift,-math.cos(angle)*shift)
    local arrowSize=math.min(k.w,k.h)*size*.82; b.arrow:SetSize(arrowSize,arrowSize)
    b.wheel=k.id=="WU" or k.id=="WC" or k.id=="WD"
    b.wide=k.w>1.8*k.h or k.h>1.8*k.w
    b:Show()
end

function H.styleTile(b,action,move,selected,lit)
    b.rim:SetShown((selected or lit) and not b.wide)
    b.wideRim:SetShown((selected or lit) and b.wide)
    local direction
    if move then direction=move.direction elseif not action then direction=b.dir end
    if direction then H.ui.setDirection(b.arrow,direction) end
    b.arrow:SetShown(direction~=nil); b.legend:SetShown(move~=nil or direction==nil)
    b.cap:SetShown(not b.baked)
    b.cap:SetVertexColor(unpack(move and {.70,.94,.91} or {1,1,1}))
    b.legend:ClearAllPoints()
    if action or move then b.legend:SetPoint("BOTTOMLEFT",4,2)
    else b.legend:SetPoint("CENTER",0,1) end
    b.legend:SetTextColor(unpack(selected and H.ui.gold or action and H.ui.ink or {.79,.78,.75}))
    b.legendPlate:ClearAllPoints()
    if b.wheel and not action and not move then b.legendPlate:SetPoint("CENTER")
    else b.legendPlate:SetPoint("BOTTOMLEFT",2,2) end
    b.legendPlate:SetShown(action~=nil or move~=nil or b.wheel)
    b.symbol:SetText(move and not direction and move[3] or "")
end

local dropActive
local function receive(b,fixed)
    local layer=fixed or H.layerNow()
    local ok,msg=H.receiveCursor(b.key.id,layer)
    H.feedback(msg,ok)
    H.refreshDropTargets(true)
end
function H.refreshDropTargets(force)
    local active=H.live and not InCombatLockdown() and (H.arranging or GetCursorInfo()~=nil) or false
    if active==dropActive and not force then return end
    dropActive=active
    for _,v in ipairs(views) do
        for _,b in ipairs(v.tiles) do b.dropTarget:SetShown(active and v.root:IsShown() and b:IsShown()) end
    end
end

local function arrangeTooltip(button)
    GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
    GameTooltip:SetText(H.arranging and "Finish arranging" or "Arrange abilities")
    GameTooltip:AddLine(H.arranging and "Click to resume casting by mouse." or "Click to drag abilities between keys.",.82,.78,.70)
    GameTooltip:Show()
end
function H.updateArrangeButtons()
    local left=H.arranging and .5 or 0
    for _,v in ipairs(views) do
        v.arrange.icon:SetTexCoord(left,left+.5,0,1)
        v.arrange.icon:SetVertexColor(unpack(H.arranging and H.ui.gold or H.ui.ink))
        if GameTooltip:IsShown() and GameTooltip:GetOwner()==v.arrange then arrangeTooltip(v.arrange) end
    end
end

local function tooltip(b)
    if not b.key then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    local a = b.displayAction
    if a and a.kind=="spell" then GameTooltip:SetSpellByID(b.displaySpellID or a.id)
    elseif a and a.kind=="item" then GameTooltip:SetItemByID(a.id)
    else GameTooltip:SetText((a and H.actionLabel(a)) or (b.displayMove and b.displayMove[2]) or b.key.label) end
    local input = H.live.inputs[b.key.id] or "Unmapped"
    GameTooltip:AddLine(b.key.label.."  /  "..input.."  /  "..H.layerName(b.displayLayer,b.displayStance),.55,.85,.8)
    if b.key.pair and input=="Unmapped" then
        GameTooltip:AddLine("Paired direction when the device sends both cardinals.",.78,.8,.8,true)
    end
    local locked=b.displayMove and H.protectsMovement(b.displayLayer,H.live.allowModifiedMovement)
    GameTooltip:AddLine(locked and "Movement protected. Right-click to edit." or "Drop an action here. Right-click to edit.",.82,.74,.58)
    GameTooltip:Show()
end
local artFiles={tartarus="TartarusV2",ansi="TypingKeysFull",left="TypingKeysLeft",right="TypingKeysRight"}
function H.makeDeviceArt(deck)
    return {palm=deck:CreateTexture(nil,"BACKGROUND",nil,-2),shell=deck:CreateTexture(nil,"BACKGROUND",nil,-1)}
end
function H.deviceArt(deck,art,layout,units,palm,visible)
    art.shell:ClearAllPoints(); art.shell:SetPoint("TOPLEFT",deck,"TOPLEFT")
    art.shell:SetSize(layout.width*units,layout.height*units)
    art.shell:SetTexture(media..artFiles[H.db.layout]); art.shell:SetShown(visible)
    art.palm:ClearAllPoints(); art.palm:SetPoint("TOPLEFT",deck,"TOPLEFT")
    art.palm:SetSize(layout.width*units,(layout.height+(layout.palmHeight or 0))*units)
    art.palm:SetTexture(media.."TartarusPalm"); art.palm:SetShown(visible and palm and layout.palmHeight~=nil)
end

local function makeView()
    local root = CreateFrame("Frame",nil,UIParent)
    root:SetMovable(true)
    root:SetClampedToScreen(true)
    root:SetFrameStrata("MEDIUM")
    local v = {root=root, tiles={}}
    local deck = CreateFrame("Frame",nil,root)
    deck:SetPoint("TOPLEFT",0,-20)
    v.deck = deck
    v.palm = deck:CreateTexture(nil,"BACKGROUND",nil,-2)
    v.shell = deck:CreateTexture(nil,"BACKGROUND",nil,-1)
    local header = CreateFrame("Button",nil,root)
    header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); header:SetHeight(20)
    v.rail = texture(header,"BACKGROUND",.075,.073,.08,.88)
    v.rail:ClearAllPoints(); v.rail:SetPoint("LEFT"); v.rail:SetSize(136,18)
    v.indicator=header:CreateTexture(nil,"ARTWORK")
    v.indicator:SetPoint("LEFT",3,0); v.indicator:SetSize(2,12); v.indicator:SetColorTexture(.86,.70,.44,1)
    v.title = font(header,12,"LEFT",7,0)
    local arrange=CreateFrame("Button",nil,root)
    v.arrange=arrange
    arrange:SetFrameLevel(header:GetFrameLevel()+1)
    arrange:SetPoint("LEFT",v.rail,"RIGHT",3,0); arrange:SetSize(24,20)
    texture(arrange,"BACKGROUND",.075,.073,.08,.88)
    texture(arrange,"HIGHLIGHT",.90,.76,.52,.20)
    arrange.icon=arrange:CreateTexture(nil,"ARTWORK")
    arrange.icon:SetTexture(media.."Arrange"); arrange.icon:SetSize(16,16); arrange.icon:SetPoint("CENTER")
    arrange:SetScript("OnEnter",arrangeTooltip)
    arrange:SetScript("OnLeave",function() GameTooltip:Hide() end)
    arrange:SetScript("OnClick",function() H.setArranging(not H.arranging) end)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart",function()
        if H.db.locked or InCombatLockdown() then return end
        -- A separate drag surface can safely disappear if combat starts mid-drag.
        if not v.ghost then
            local ghost=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
            ghost:SetFrameStrata("DIALOG")
            ghost:SetMovable(true)
            ghost:SetClampedToScreen(true)
            ghost:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=2})
            ghost:SetBackdropColor(.09,.28,.28,.45); ghost:SetBackdropBorderColor(.44,.9,.8)
            font(ghost,14,"CENTER",0,0):SetText("Release to place")
            v.ghost=ghost
        end
        local ghost=v.ghost
        local ratio=root:GetEffectiveScale()/UIParent:GetEffectiveScale()
        local x,y=root:GetCenter()
        ghost:SetSize(root:GetWidth()*ratio,root:GetHeight()*ratio)
        ghost:ClearAllPoints(); ghost:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x*ratio,y*ratio)
        ghost:Show(); ghost:StartMoving(); v.moving=true
    end)
    header:SetScript("OnDragStop",function()
        if not v.moving then return end
        v.ghost:StopMovingOrSizing(); v.moving=false
        local x,y=v.ghost:GetCenter()
        v.ghost:Hide()
        if InCombatLockdown() then return end
        H.saveViewPosition(v,x,y)
    end)
    header:SetScript("OnClick",function() H.openEditor(nil,v.fixed) end)
    return v
end
function H.stopDragging()
    for _,v in ipairs(views) do
        if v.moving then v.ghost:StopMovingOrSizing(); v.ghost:Hide(); v.moving=false end
    end
end
local function paintTile(b,layer,stance,force)
    local id=b.key.id
    local input,r=H.live.inputs[id],H.live.records[id]
    local a=H.cellAction(r,layer,stance)
    if a~=b.displayAction or (force and a) then H.paintAction(b,a) end
    b.displayLayer,b.displayAction,b.displayStance=layer,a,stance
    local move=r and H.moves[r.moves[layer]]
    b.displayMove=move
    local mod=H.modKeys[input or ""] or (not input and b.key.role)
    local mask=layer-1
    local on=mod=="SHIFT" and mask%2==1 or mod=="CTRL" and math.floor(mask/2)%2==1 or mod=="ALT" and mask>=4
    H.styleTile(b,a,move,false,on)
end
function H.refreshHUD(force)
    if not H.live then return end
    local active=H.layerNow()
    local currentStance=H.currentStance(H.live.stanceBySlot)
    wipe(rangeTiles)
    for _,v in ipairs(views) do
        if v.root:IsShown() then
            local layer=v.fixed or active
            local stance=layer==1 and currentStance or 0
            local isActive=layer==active
            local alpha=isActive and 1 or H.live.inactive
            v.title:SetText(H.layerName(layer,stance).." / "..(H.live.layout.family=="tartarus" and "Tartarus" or "Keyboard"))
            v.rail:SetWidth(v.title:GetStringWidth()+16); v.indicator:SetAlpha(isActive and 1 or .3)
            v.title:SetTextColor(unpack(isActive and H.ui.gold or H.ui.muted))
            v.rail:SetAlpha(alpha); v.shell:SetAlpha(alpha); v.palm:SetAlpha(alpha)
            for i=1,#H.live.layout.keys do
                local b=v.tiles[i]
                b.face:SetAlpha(alpha)
                if force or b.displayLayer~=layer or b.displayStance~=stance then paintTile(b,layer,stance,force) end
                if b.displayAction and b.displayAction.kind=="spell" then rangeTiles[#rangeTiles+1]=b end
            end
        end
    end
end
local function setupView(v,layout,s,fixed)
    local root,deck=v.root,v.deck
    v.settings,v.fixed=s,fixed
    local height=layout.height+((layout.palmHeight and H.db.palm) and layout.palmHeight or 0)
    deck:SetSize(layout.width*unit,height*unit)
    root:SetSize(layout.width*unit,height*unit+20)
    root:SetAlpha(s.opacity)
    H.anchorView(v)
    H.deviceArt(deck,v,layout,unit,H.db.palm,s.background)
    for i,k in ipairs(layout.keys) do
        local b=v.tiles[i]
        if not b then
            b=H.makeTile(deck,true)
            b:SetScript("OnEnter",tooltip)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            b:HookScript("OnClick",function(self,button,down)
                if button=="RightButton" and not down then H.openEditor(self.key.id,v.fixed or H.layerNow()) end
            end)
            local function place()
                if H.dropAbilityOn(b) then return end
                if GetCursorInfo() then receive(b,v.fixed) end
            end
            b:SetScript("OnReceiveDrag",place)
            local target=CreateFrame("Button",nil,b)
            target:SetAllPoints(b); target:SetFrameLevel(b.recharge:GetFrameLevel()+5)
            H.registerDragTarget(target,b)
            target:RegisterForClicks("LeftButtonUp","RightButtonUp"); target:RegisterForDrag("LeftButton")
            target:SetScript("OnDragStart",function() if H.arranging then H.startAbilityDrag(b) end end)
            target:SetScript("OnDragStop",H.finishAbilityDrag)
            target:SetScript("OnReceiveDrag",place)
            target:SetScript("OnClick",function(_,button)
                if button=="RightButton" and not GetCursorInfo() then H.openEditor(b.key.id,v.fixed or H.layerNow())
                elseif GetCursorInfo() then receive(b,v.fixed) end
            end)
            target:SetScript("OnEnter",function()
                local layer=v.fixed or H.layerNow()
                local locked=b.displayMove and H.protectsMovement(layer,H.live.allowModifiedMovement)
                b.rim:SetShown(not locked)
                if H.isDraggingAbility() then return end
                GameTooltip:SetOwner(target,"ANCHOR_RIGHT")
                local arranging=H.arranging and not GetCursorInfo()
                local hint=arranging and b.displayAction and H.actionLabel(b.displayAction)
                    or "Drop onto "..H.ui.controlName(b.key,H.live.layout.family)
                GameTooltip:SetText(locked and b.displayMove[2] or hint)
                GameTooltip:AddLine(locked and "Movement protected on "..H.layers[layer].name or H.layers[layer].name,.9,.76,.52)
                if arranging and b.displayAction then GameTooltip:AddLine("Drag to move or swap abilities.",.85,.84,.79)
                elseif not locked and not v.fixed and layer~=1 then GameTooltip:AddLine("Release modifiers to drop on Base.",.85,.84,.79) end
                GameTooltip:Show()
            end)
            target:SetScript("OnLeave",function() b.rim:Hide(); GameTooltip:Hide() end)
            target:Hide(); b.dropTarget=target
            v.tiles[i]=b
        end
        b.key=k; b.baked=s.background; b.fixedLayer=fixed
        b.displayLayer=nil
        local r=H.live.records[k.id] or {}
        for n,layer in ipairs(H.layers) do H.setAction(b,layer.prefix,r[fixed or n]) end
        H.setStanceActions(b,(not fixed or fixed==1) and r.stances or nil,not fixed)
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
function H.hideHUD()
    wipe(rangeTiles)
    for _,v in ipairs(views) do v.root:Hide() end
end
function H.layoutHUD(layout,settings)
    local used=0
    local function show(s,fixed)
        used=used+1
        views[used]=views[used] or makeView()
        setupView(views[used],layout,s,fixed)
    end
    if H.db.enabled then
        if H.db.mode=="dynamic" then show(settings.dynamic)
        else
            for n=1,8 do if settings.shown[n] then show(settings.fixed[n],n) end end
        end
    end
    for i=used+1,#views do views[i].root:Hide() end
    H.refreshHUD(true)
    H.refreshDropTargets(true)
    H.updateArrangeButtons()
end

function H.refreshRange()
    wipe(rangeStates)
    for _,tile in ipairs(rangeTiles) do
        local id=tile.displaySpellID or tile.displayAction.id
        local tint=rangeStates[id]
        if not tint then
            local inside=C_Spell.IsSpellInRange(id,"target")
            tint=H.public(inside) and inside==false and "far" or "normal"
            rangeStates[id]=tint
        end
        if tint=="far" then tile.icon:SetVertexColor(1,.42,.38) else tile.icon:SetVertexColor(1,1,1) end
    end
end

function H.applyAppearance()
    if InCombatLockdown() then H.pending=true; return end
    if not H.live then return end
    H.live.inactive=H.db.inactive
    for _,v in ipairs(views) do
        if v.root:IsShown() then
            v.root:SetAlpha(v.settings.opacity); H.anchorView(v)
        end
    end
    H.refreshHUD(false)
end
