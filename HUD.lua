local _, H = ...
local unit = 36
local views = {}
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
    b.border = texture(face,"BACKGROUND",.29,.36,.41,1)
    b.fill = texture(face,"BORDER",.11,.14,.17,1)
    b.fill:ClearAllPoints()
    b.fill:SetPoint("TOPLEFT",1,-1)
    b.fill:SetPoint("BOTTOMRIGHT",-1,1)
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
        end
        b[field] = cd
    end
    local legend = CreateFrame("Frame",nil,face)
    legend:SetAllPoints()
    legend:EnableMouse(false)
    legend:SetFrameLevel(b.recharge:GetFrameLevel()+2)
    b.legend = font(legend,10,"BOTTOMLEFT",2,1)
    b.count = font(legend,11,"TOPRIGHT",-2,-1)
    b.symbol = font(legend,12,"CENTER",0,2)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    return b
end
function H.placeTile(b,deck,k,size)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT",deck,"TOPLEFT",k.x*size,-k.y*size)
    b:SetSize(k.w*size,k.h*size)
    local iconSize = math.max(6,math.min(k.w*size-3,k.h*size-3,size-2))
    b.icon:SetSize(iconSize,iconSize)
    b.legend:SetFont(STANDARD_TEXT_FONT,math.max(8,math.min(11,k.h*size*.45)),"OUTLINE")
    b.legend:SetText(k.label)
    b:Show()
end

local function tooltip(b)
    if not b.key then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    local a = b.displayAction
    if a and a.kind=="spell" then GameTooltip:SetSpellByID(a.id)
    elseif a and a.kind=="item" then GameTooltip:SetItemByID(a.id)
    else GameTooltip:SetText((a and H.actionLabel(a)) or b.key.label) end
    local input = H.live.inputs[b.key.id] or "Unmapped"
    GameTooltip:AddLine(b.key.label.."  /  "..input.."  /  "..H.layers[b.displayLayer].name,.55,.85,.8)
    if b.key.pair and input=="Unmapped" then
        GameTooltip:AddLine("Paired direction when the device sends both cardinals.",.78,.8,.8,true)
    end
    GameTooltip:AddLine("Right-click to configure.",.7,.72,.74)
    GameTooltip:Show()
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
    v.rail = texture(header,"BACKGROUND",.09,.16,.18,.92)
    v.title = font(header,12,"LEFT",7,0)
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
        v.settings.x,v.settings.y=x/UIParent:GetWidth(),y/UIParent:GetHeight()
        root:ClearAllPoints()
        root:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/v.settings.scale,y/v.settings.scale)
    end)
    header:SetScript("OnClick",function() H.openEditor(nil,v.fixed) end)
    return v
end
function H.stopDragging()
    for _,v in ipairs(views) do
        if v.moving then v.ghost:StopMovingOrSizing(); v.ghost:Hide(); v.moving=false end
    end
end
local function paintTile(b,layer,force)
    local id=b.key.id
    local input,r=H.live.inputs[id],H.live.records[id]
    local a=r and r[layer]
    if a~=b.displayAction or (force and a) then H.paintAction(b,a) end
    b.displayLayer,b.displayAction=layer,a
    local move=r and H.moves[r.move]
    local mod=H.modKeys[input or ""] or (not input and b.key.role)
    local mask=layer-1
    local on=mod=="SHIFT" and mask%2==1 or mod=="CTRL" and math.floor(mask/2)%2==1 or mod=="ALT" and mask>=4
    if move then
        b.fill:SetColorTexture(.09,.24,.25,1); b.symbol:SetText(move[3])
    elseif mod and on then
        b.fill:SetColorTexture(.1,.42,.38,1); b.symbol:SetText("")
    else
        b.fill:SetColorTexture(.11,.14,.17,1); b.symbol:SetText("")
    end
end
function H.refreshHUD(force)
    if not H.live then return end
    local active=H.layerNow()
    wipe(rangeTiles)
    for _,v in ipairs(views) do
        if v.root:IsShown() then
            local layer=v.fixed or active
            local isActive=layer==active
            local alpha=isActive and 1 or H.live.inactive
            v.title:SetText(H.live.layout.name.."   /   "..H.layers[layer].name)
            v.title:SetTextColor(isActive and .52 or .74,isActive and 1 or .78,.88)
            v.rail:SetAlpha(alpha); v.shell:SetAlpha(alpha); v.palm:SetAlpha(alpha)
            for i=1,#H.live.layout.keys do
                local b=v.tiles[i]
                b.face:SetAlpha(alpha)
                if force or b.displayLayer~=layer then paintTile(b,layer,force) end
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
    root:SetScale(s.scale); root:SetAlpha(s.opacity)
    root:ClearAllPoints()
    root:SetPoint("CENTER",UIParent,"BOTTOMLEFT",s.x*UIParent:GetWidth()/s.scale,s.y*UIParent:GetHeight()/s.scale)
    v.palm:ClearAllPoints(); v.palm:SetAllPoints(deck)
    v.palm:SetTexture(media.."Palm")
    v.palm:SetShown(layout.family=="tartarus" and H.db.palm and s.background)
    v.shell:ClearAllPoints(); v.shell:SetPoint("TOPLEFT",deck,"TOPLEFT")
    v.shell:SetSize(layout.width*unit,layout.height*unit)
    if layout.family=="tartarus" then v.shell:SetTexture(media.."Tartarus")
    else v.shell:SetColorTexture(.065,.085,.105,.95) end
    v.shell:SetShown(s.background)
    for i,k in ipairs(layout.keys) do
        local b=v.tiles[i]
        if not b then
            b=H.makeTile(deck,true)
            b:SetScript("OnEnter",tooltip)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            b:HookScript("OnClick",function(self,button,down)
                if button=="RightButton" and not down then H.openEditor(self.key.id,v.fixed or H.layerNow()) end
            end)
            v.tiles[i]=b
        end
        b.key=k
        b.displayLayer=nil
        local r=H.live.records[k.id] or {}
        for n,layer in ipairs(H.layers) do H.setAction(b,layer.prefix,r[fixed or n]) end
        H.placeTile(b,deck,k,unit)
    end
    for i=#layout.keys+1,#v.tiles do v.tiles[i]:Hide() end
    root:Show()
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
end

function H.refreshRange()
    wipe(rangeStates)
    for _,tile in ipairs(rangeTiles) do
        local id=tile.displayAction.id
        local tint=rangeStates[id]
        if not tint then
            local inside=C_Spell.IsSpellInRange(id,"target")
            tint=H.public(inside) and inside==false and "far" or "normal"
            rangeStates[id]=tint
        end
        if tint=="far" then tile.icon:SetVertexColor(1,.42,.38) else tile.icon:SetVertexColor(1,1,1) end
    end
end
