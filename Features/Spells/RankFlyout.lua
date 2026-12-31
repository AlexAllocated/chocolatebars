local _,H=...
local L=H.L

-- Estimate the strongest useful rank from the Classic aura convention
-- (target + 10). The upper end is a recommendation, never a cast limit.
-- Cache only the derived labels. Target changes never affect secure routing.
local guides=setmetatable({},{__mode="k"})
local function guideFor(menu)
    if guides[menu]~=nil then return guides[menu] end
    local guide,previous,upper={}
    for _,rank in ipairs(menu) do
        local learned=H.friendlyRankLevel(rank.id)
        local low=learned and math.max(1,learned-10)
        if not low or (previous and low>previous) then
            guides[menu]=false
            return
        end
        if previous and low<previous then upper=previous-1 end
        local band=upper and (low==upper and tostring(low) or low.."–"..upper) or low.."+"
        guide[rank.id]={minimum=low,band=band}
        previous=low
    end
    guides[menu]=guide
    return guide
end

-- Only replace the digits in the localized spellbook rank. The target level
-- and range are ordinary numbers, and secure cast names always stay plain.
local function rankLabel(rank,highest,p,guide)
    local label=rank.label
    if H.db.showRankBadges then
        local cell,role=H.rankBadge(rank,highest)
        local x,y=cell%8*64,math.floor(cell/8)*64
        local ink=p[role]
        local badge=string.format("|T%sRankMarks:18:18:0:0:512:512:%d:%d:%d:%d:%d:%d:%d|t",
            H.ui.media,x,x+64,y,y+64,math.floor(ink[1]*255+.5),math.floor(ink[2]*255+.5),math.floor(ink[3]*255+.5))
        label=label:gsub("%d+",badge,1)
    end
    return guide and H.F("{1} (~Lv {2})",label,guide[rank.id].band) or label
end

local function recommendation(menu,guide,p)
    local level=guide and H.friendlyTargetLevel()
    if not level then return end
    for _,rank in ipairs(menu) do
        if level>=guide[rank.id].minimum then
            return rank,H.F("Level {1} target · Try {2}",level,rankLabel(rank,rank==menu[1],p))
        end
    end
end

function H.rankTooltip(menu,id,anchor)
    local index=menu and menu.ids[id]
    if not index then return end
    local guide=guideFor(menu)
    if not guide and not H.db.showRankBadges then return end
    local p=H.ui.paletteFor(anchor)
    H.ui.tooltipLine(rankLabel(menu[index],index==1,p,guide),"hudSecondary",true)
    if not guide then return true end
    local _,hint=recommendation(menu,guide,p)
    if hint then H.ui.tooltipLine(hint,"hudAccent",true) end
    H.ui.tooltipLine(L("Estimated target levels. Higher levels can use this rank too."),"hudMuted",true)
    return true
end

-- Remember the actual page at open time. Releasing Shift while choosing a
-- rank must never change the destination. Inherited spells belong to Base.
local function target(tile,menu)
    local a=tile.displayAction
    if not a or a.kind~="spell" or not menu.ids[a.id] then return end
    local key,device=tile.key.id,tile.cellDevice
    local layer,stance=H.mappingPage(key,tile.displayLayer,tile.displayStance or 0,device)
    if stance~=0 and H.savedCellValue(tile.cellRecord,layer,stance)==nil then stance=0 end
    return {key=key,device=device,layer=layer,stance=stance,action=a,menu=menu}
end

local function editable()
    return not InCombatLockdown() and not H.pending and not H.arranging and not H.editMode.active
        and not H.isDraggingAbility() and not GetCursorInfo()
end

local function save(source,id,pinned)
    if not source or not editable() or H.spellRankMenu(id)~=source.menu then return end
    local _,_,records=H.current(source.device)
    local current=H.cellAction(records[source.key],source.layer,source.stance)
    if not current or current.kind~="spell" or H.effectiveSpellAction(current).id~=source.action.id then return end
    local ok,why=H.assignAbility(source.key,source.layer,{kind="spell",id=id,pinnedRank=pinned or nil},
        source.stance,source.device)
    if ok then H.refreshEditor() else H.feedback(why,false) end
    return ok
end

function H.scrollSpellRank(tile,delta)
    if not editable() or delta==0 or not tile:IsVisible() then return end
    local menu=tile.rankMenu
    local source=menu and target(tile,menu)
    if not source then return end
    local i=menu.ids[source.action.id]
    local nextIndex=i+(delta>0 and -1 or 1)
    -- No wraparound. An explicit pin on the highest rank can also be
    -- released with one upward tick. Never change the global preference.
    if nextIndex==0 and source.action.pinnedRank then nextIndex=1 end
    local rank=menu[nextIndex]
    if rank and save(source,rank.id,nextIndex~=1) then H.refreshKeyTooltip() end
end

local function pinned(row)
    local source=row:GetParent().source
    return source and source.action.pinnedRank and source.action.id==row.spellID
end

local function describe(row)
    GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
    GameTooltip:SetSpellByID(row.spellID)
    H.rankTooltip(row:GetParent().menu,row.spellID,row:GetParent().anchor)
    H.ui.tooltipLine(L("Left-click to cast once."),"hudAccent",true)
    if editable() then
        local highest=row:GetParent().menu[1].id==row.spellID
        local hint=highest and L("Right-click to use the highest rank.") or
            (pinned(row) and L("Right-click to unpin this rank.") or L("Right-click to pin this rank."))
        H.ui.tooltipLine(hint,"hudSecondary",true)
        H.ui.tooltipLine(L("Drag to map this rank on another key."),"hudMuted",true)
    end
    GameTooltip:Show()
end

local function changePin(row,button,down)
    if button~="RightButton" or down or not row:IsVisible() then return end
    local panel=row:GetParent()
    save(panel.source,row.spellID,panel.menu[1].id~=row.spellID and not pinned(row))
end

local function hideTip(row)
    if GameTooltip:GetOwner()==row then GameTooltip:Hide() end
end

local width,step=292,26
local function makeRow(panel,index)
    local row=CreateFrame("Button",nil,panel,"SecureActionButtonTemplate")
    H.initSecureButton(row)
    row:SetSize(width-12,step-1)
    row:SetPoint("TOPLEFT",panel,"TOPLEFT",6,-34-(index-1)*step)
    row:SetAttribute("*type1","spell")
    row.back=row:CreateTexture(nil,"BACKGROUND"); row.back:SetAllPoints()
    row.highlight=row:CreateTexture(nil,"HIGHLIGHT"); row.highlight:SetAllPoints()
    row.star=row:CreateTexture(nil,"ARTWORK")
    row.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
    row.star:SetSize(15,15); row.star:SetPoint("LEFT",5,0)
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    row.label:SetPoint("LEFT",25,0)
    row.cost=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    row.cost:SetPoint("RIGHT",-7,0)
    row.cost:SetPoint("LEFT",row.label,"RIGHT",4,0)
    row.cost:SetJustifyH("RIGHT"); row.cost:SetWordWrap(false)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart",function(self)
        if editable() and self:IsVisible() then H.carrySpellRank(self.spellID) end
    end)
    row:SetScript("OnDragStop",H.finishAbilityDrag)
    row:SetScript("OnEnter",describe)
    row:SetScript("OnLeave",hideTip)
    row:SetScript("OnHide",hideTip)
    H.dismissAfterFlyoutCast(row)
    row:HookScript("OnClick",changePin)
    return row
end

-- OnShow can run in combat. Only change the artwork and read spell costs.
local function paint(panel)
    local p=H.ui.paletteFor(panel.anchor)
    local guide=guideFor(panel.menu)
    local suggested,hint=recommendation(panel.menu,guide,p)
    panel.note:SetText(hint
        or guide and L("Suggested target levels (estimated)") or L("Left-click to cast once."))
    panel.note:SetTextColor(unpack(p.hudSecondary))
    panel.border:SetColorTexture(unpack(p.line))
    panel.body:SetColorTexture(unpack(p.deep))
    panel.title:SetTextColor(unpack(p.hudAccent))
    for i,rank in ipairs(panel.menu) do
        local row=panel.cells[i]
        local mapped=panel.source and panel.source.action.id==rank.id
        row.star:SetShown(not not mapped)
        local selected=suggested==rank or (not suggested and mapped)
        row.back:SetColorTexture(unpack(selected and p.selected or p.panel))
        row.label:SetText(rankLabel(rank,i==1,p,guide))
        row.highlight:SetColorTexture(unpack(p.highlight))
        row.label:SetTextColor(unpack(selected and p.hudAccent or p.ink))
        row.cost:SetTextColor(unpack(p.hudMuted))
        row.cost:SetText(H.rankPowerCost(rank.id) or "")
    end
end

local function opened(panel)
    -- The key's spell tooltip lives above dialogs and can cover the list.
    if panel.anchor and GameTooltip:GetOwner()==panel.anchor then GameTooltip:Hide() end
    panel.source=panel.anchor and target(panel.anchor,panel.menu)
    paint(panel)
end

function H.refreshRankPanel(reset)
    if reset then wipe(guides) end
    local panel=H.openRankPanel()
    if panel then paint(panel) end
end

function H.rankLauncher(tile,id,suffix)
    local menu=H.spellRankMenu(id)
    if not menu then return end
    local panel=H.flyoutPanel("rank:"..menu.name,opened)
    if not panel.title then
        panel:EnableMouse(true)
        panel.border=panel:CreateTexture(nil,"BACKGROUND"); panel.border:SetAllPoints()
        panel.body=panel:CreateTexture(nil,"BORDER")
        panel.body:SetPoint("TOPLEFT",1,-1); panel.body:SetPoint("BOTTOMRIGHT",-1,1)
        panel.icon=panel:CreateTexture(nil,"ARTWORK")
        panel.icon:SetSize(20,20); panel.icon:SetPoint("TOPLEFT",8,-7)
        panel.title=panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
        panel.title:SetPoint("LEFT",panel.icon,"RIGHT",7,0)
        panel.title:SetPoint("RIGHT",panel,"RIGHT",-8,0)
        panel.title:SetJustifyH("LEFT"); panel.title:SetWordWrap(false)
        panel.note=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        panel.note:SetPoint("BOTTOM",0,7); panel.note:SetWidth(width-14); panel.note:SetWordWrap(false)
    end
    if panel.menu~=menu then
        panel.menu=menu
        panel:SetSize(width,59+step*#menu)
        panel.title:SetText(menu.name)
        panel.icon:SetTexture(H.actionIcon({kind="spell",id=menu[1].id}))
        for index,rank in ipairs(menu) do
            local row=panel.cells[index] or makeRow(panel,index)
            panel.cells[index]=row
            row.spellID=rank.id
            row:SetAttribute("*spell1",rank.id)
            row:Show()
        end
        for i=#menu+1,#panel.cells do panel.cells[i]:Hide() end
    end
    return H.panelLauncher(tile,panel,"ranks"..suffix)
end
