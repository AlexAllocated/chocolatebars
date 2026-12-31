local _,H=...
local L=H.L
local labels={petaction=L("Combat pet"),special=L("Collections"),equipmentset=L("Equipment set"),toy=L("Toy"),flyout=L("Spell flyout"),mount=L("Mount"),
    battlepet=L("Companion pet"),outfit=L("Transmog outfit")}
H.collectionTypes=labels

-- Journal utility buttons have no owned journal entry. Use the same
-- spell identities as the collection frames and the client's flight mode.
local function specialSpell(id)
    if id=="favorite" and C_MountJournal and C_MountJournal.Pickup then return 150544 end
    if id=="randompet" and C_PetJournal and C_PetJournal.PickupSummonRandomPet then return 243819 end
    if id=="flight" and C_MountJournal and C_MountJournal.GetDynamicFlightModeSpellID then
        return C_MountJournal.GetDynamicFlightModeSpellID()
    end
end
local specials={"favorite","randompet","flight"}
local function special(id)
    if specialSpell(id) then return {kind="special",id=id} end
end
function H.specialAssignment(kind,id)
    if (kind=="mount" or kind=="summonmount") and id==0 then return special("favorite") end
    if kind=="spell" and id then
        if id==H.clearOutfitSpellID() then return {kind="outfit",id=0} end
        for _,key in ipairs(specials) do
            if specialSpell(key)==id then return special(key) end
        end
    end
end
function H.pickupSpecial(id)
    if not specialSpell(id) then return end
    if id=="favorite" then C_MountJournal.Pickup(0)
    elseif id=="randompet" then C_PetJournal.PickupSummonRandomPet()
    elseif C_MountJournal.PickupDynamicFlightMode then C_MountJournal.PickupDynamicFlightMode()
    else C_Spell.PickupSpell(specialSpell(id)) end
end
local usedFavorites
function H.petFavoritesChanged()
    local value=not not (C_PetJournal and C_PetJournal.HasFavoritePets and C_PetJournal.HasFavoritePets())
    if usedFavorites==value then return false end
    usedFavorites=value
    return true
end
local journalCursor
function H.watchJournalPickups()
    local function watch(api,method,id)
        if not api or not api[method] then return end
        hooksecurefunc(api,method,function(index)
            journalCursor=nil
            if id=="favorite" and index~=0 then return end
            local c=H.cursorPayload()
            if c then journalCursor={action=special(id),cursor=c} end
        end)
    end
    watch(C_MountJournal,"Pickup","favorite")
    watch(C_MountJournal,"PickupDynamicFlightMode","flight")
    watch(C_PetJournal,"PickupSummonRandomPet","randompet")
end
function H.journalCursorAction(cursor)
    if journalCursor and H.sameCursorPayload(cursor,journalCursor.cursor) then return journalCursor.action end
    journalCursor=nil
end

-- The journal cursor identifies an individual pet, even for duplicate species.
-- Only a GUID may enter the secure command, never a nickname or arbitrary saved text.
local function petGUID(id)
    return type(id)=="string" and id:match("^BattlePet%-%d+%-%x+$")
end

local function petInfo(id)
    if not petGUID(id) or not C_PetJournal then return end
    if C_PetJournal.GetPetInfoTableByPetID then return C_PetJournal.GetPetInfoTableByPetID(id) end
    if C_PetJournal.GetPetInfoByPetID then
        local species,custom,_,_,_,_,_,name,icon=C_PetJournal.GetPetInfoByPetID(id)
        if species then return {customName=custom,name=name,icon=icon} end
    end
end

local function outfitInfo(id)
    if not C_TransmogOutfitInfo or type(id)~="number" or id<0 or id~=math.floor(id) then return end
    if id==0 then
        -- The wardrobe's "Show Equipped Gear" button is a separate action.
        local spell=H.clearOutfitSpellID()
        if spell then return {name=TRANSMOG_SHOW_EQUIPPED_GEAR or C_Spell.GetSpellName(spell),icon=C_Spell.GetSpellTexture(spell)} end
    elseif C_TransmogOutfitInfo.GetOutfitInfo then
        local info=C_TransmogOutfitInfo.GetOutfitInfo(id)
        if info and not info.isDisabled and type(info.playerFacingOutfitIndex)=="number" then return info end
    end
end

function H.secureJournalAction(kind,id)
    if kind=="special" then
        local spell=specialSpell(id)
        if not spell then return end
        if id=="randompet" then
            local favorites=C_PetJournal.HasFavoritePets and C_PetJournal.HasFavoritePets()
            return "macro","macrotext",favorites and (SLASH_RANDOMFAVORITEPET1 or "/randomfavoritepet") or (SLASH_RANDOMPET1 or "/randompet")
        end
        return "spell","spell",spell
    end
    if kind=="battlepet" and petGUID(id) and C_PetJournal then
        return "macro","macrotext",(SLASH_SUMMON_BATTLE_PET1 or "/summonpet").." "..id
    elseif kind=="outfit" then
        -- Keep the stable outfit ID in saved mappings. Blizzard's secure button
        -- takes the current wardrobe index, which can change after an edit.
        local info=outfitInfo(id)
        if not info then return end
        if id==0 then return "outfit","action","clear" end
        return "outfit","outfit-index",info.playerFacingOutfitIndex
    end
end

function H.collectionInfo(kind,id)
    if kind=="petaction" then return H.petActionInfo(id) end
    if kind=="special" then
        local spell=specialSpell(id)
        if spell then return C_Spell.GetSpellName(spell),C_Spell.GetSpellTexture(spell),nil,spell end
    elseif kind=="equipmentset" and C_EquipmentSet then
        local name,icon,_,equipped=C_EquipmentSet.GetEquipmentSetInfo(id)
        return name,icon,equipped
    elseif kind=="toy" and C_ToyBox then
        local _,name,icon=C_ToyBox.GetToyInfo(id)
        return name,icon
    elseif kind=="mount" and C_MountJournal then
        local name,spell,icon,active=C_MountJournal.GetMountInfoByID(id)
        return name,icon,active,spell
    elseif kind=="battlepet" then
        local info=petInfo(id)
        if info then
            local name=info.customName and info.customName~="" and info.customName or info.name
            local active=C_PetJournal.IsCurrentlySummoned and C_PetJournal.IsCurrentlySummoned(id)
            return name,info.icon,active,nil,info.name
        end
    elseif kind=="outfit" then
        local info=outfitInfo(id)
        if info then
            local active=C_TransmogOutfitInfo.GetActiveOutfitID and C_TransmogOutfitInfo.GetActiveOutfitID()==id
            return info.name,info.icon,active
        end
    elseif kind=="flyout" and C_Flyout then
        local info=C_Flyout.GetFlyoutInfo(id)
        if info then return info.name,C_Flyout.GetFlyoutTexture(id) end
    end
end

function H.collectionAction(kind,id)
    if kind=="item" and PlayerHasToy and type(id)=="number" and PlayerHasToy(id) then kind="toy" end
    if kind=="special" then return special(id) end
    if kind=="petaction" then
        if not H.petActionInfo(id) then id=H.petActionID(id) end
        if id then return {kind=kind,id=id} end
        return
    end
    if not labels[kind] then return end
    if kind=="equipmentset" and type(id)=="string" and C_EquipmentSet then id=C_EquipmentSet.GetEquipmentSetID(id) end
    if (kind=="battlepet" or type(id)=="number") and H.collectionInfo(kind,id) then return {kind=kind,id=id} end
end

function H.collectionRows()
    local rows={}
    local function add(kind,id)
        local name,icon,_,_,species=H.collectionInfo(kind,id)
        if not name then return end
        local detail=labels[kind]
        if species and species~=name then detail=detail.." - "..species end
        rows[#rows+1]={id=id,kind=kind,name=name,icon=icon,detail=detail}
    end
    H.eachPetAction(add)
    for _,id in ipairs(specials) do
        if id~="randompet" or not C_PetJournal or not C_PetJournal.GetNumPets or (select(2,C_PetJournal.GetNumPets()) or 0)>0 then
            add("special",id)
        end
    end
    if C_Flyout then
        for i=1,C_Flyout.GetNumFlyouts() do
            local id=C_Flyout.GetFlyoutID(i)
            local info=id and C_Flyout.GetFlyoutInfo(id)
            if info and info.isKnown then add("flyout",id) end
        end
    end
    if C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs then
        for _,id in ipairs(C_EquipmentSet.GetEquipmentSetIDs()) do add("equipmentset",id) end
    end
    if C_ToyBox and PlayerHasToy then
        for i=1,C_ToyBox.GetNumFilteredToys() do
            local id=C_ToyBox.GetToyFromIndex(i)
            if id and PlayerHasToy(id) then add("toy",id) end
        end
    end
    if C_MountJournal and C_MountJournal.GetMountIDs then
        for _,id in ipairs(C_MountJournal.GetMountIDs()) do
            if select(11,C_MountJournal.GetMountInfoByID(id)) then add("mount",id) end
        end
    end
    if C_PetJournal and C_PetJournal.GetOwnedPetIDs then
        for _,id in ipairs(C_PetJournal.GetOwnedPetIDs()) do add("battlepet",id) end
    end
    if C_TransmogOutfitInfo and C_TransmogOutfitInfo.GetOutfitsInfo then
        local outfits=C_TransmogOutfitInfo.GetOutfitsInfo() or {}
        if #outfits>0 then add("outfit",0) end
        for _,info in ipairs(outfits) do add("outfit",info.outfitID) end
    end
    return rows
end

-- Build flyout children while unlocked. The toggle and dismiss paths only
-- show/hide preconfigured secure frames, including when opened in combat.
local panels,manager,visible={},nil,nil
local toggle=[[
    local panel=self:GetFrameRef("panel")
    local anchor=self:GetFrameRef("anchor")
    -- A restricted GetPoint can omit the relative frame. Remember the key
    -- that opened this shared panel instead of inferring it from geometry.
    if openPanel then
        local closing=openPanel==panel and openAnchor==anchor and panel:IsShown()
        openPanel:Hide()
        openPanel,openAnchor=nil,nil
        if closing then return end
    end
    -- Stay above the flattened HUD artwork. Match the key's scale without
    -- inheriting its render layer, alpha or clipping.
    panel:ClearAllPoints()
    local screen=self:GetFrameRef("screen")
    local scale=anchor:GetEffectiveScale()/screen:GetEffectiveScale()
    panel:SetScale(scale)
    local gap=2+(anchor:GetAttribute("hc-flyout-inset") or 0)
    local below=false
    if anchor.GetRect then
        local left,bottom,width,height=anchor:GetRect()
        if bottom and height then
            local top=screen:GetHeight()/scale
            below=bottom+height+panel:GetHeight()+gap>top and bottom>=panel:GetHeight()+2
        end
    end
    if below then panel:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-2)
    else panel:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,gap) end
    panel:Show()
    openPanel,openAnchor=panel,anchor
]]
local function refreshChild(b)
    local id=b.spellID
    if not id then return end
    local spell,icon,active=H.spellAppearance(id)
    b.icon:SetTexture(icon)
    b.cd:Clear(); b.recharge:Clear()
    b.cd:SetHideCountdownNumbers(CVarCallbackRegistry:GetCVarValueBool("countdownForCooldowns")~=true)
    H.spellCooldown(b,spell)
    b.count:SetText(C_Spell.GetSpellDisplayCount and C_Spell.GetSpellDisplayCount(spell))
    local current=C_Spell.IsCurrentSpell(spell)
    if H.public(current) and not current then current=active end
    b.current:SetAlphaFromBoolean(current)
    local usable,low=C_Spell.IsSpellUsable(spell)
    local range=C_Spell.IsSpellInRange(spell,"target")
    local far=H.public(range) and range==false
    local resource=H.public(low) and low
    local unavailable=H.public(usable) and usable==false
    b.icon:SetDesaturated(unavailable and not resource and not far)
    H.ui.paint(b.icon,"SetVertexColor",far and "farTint" or resource and "lowTint" or unavailable and "unusableTint" or "white")
end
local function refreshPanel(panel)
    for _,b in ipairs(panel.cells) do if b:IsShown() then refreshChild(b) end end
end
function H.hasOpenFlyout()
    return visible and visible:IsVisible()
end
function H.refreshFlyouts()
    if visible and not visible.menu then refreshPanel(visible) end
end
local function dragChild(b)
    if InCombatLockdown() or GetCursorInfo() or H.isDraggingAbility() then return end
    C_Spell.PickupSpell(b.spellID)
    if GetCursorInfo() then H.closeFlyouts() end
end

function H.openRankPanel()
    if visible and visible.menu then return visible end
end

function H.flyoutPanel(id,onOpen)
    manager=manager or CreateFrame("Frame",nil,UIParent,"SecureHandlerBaseTemplate")
    local panel=panels[id]
    if not panel then
        panel=CreateFrame("Frame",nil,UIParent,"SecureHandlerBaseTemplate")
        panel:SetFrameStrata("DIALOG"); panel:SetClampedToScreen(true); panel:Hide()
        panel.cells={}; panels[id]=panel
        panel:SetScript("OnHide",function(panel)
            if visible==panel then visible=nil end
            panel.source,panel.anchor=nil,nil
        end)
        panel:SetScript("OnShow",function(panel)
            visible=panel
            local _,anchor=panel:GetPoint(1)
            panel.anchor=anchor
            if onOpen then return onOpen(panel) end
            refreshPanel(panel)
            if H.updateRangeSchedule then H.updateRangeSchedule() end
        end)
    end
    return panel
end

function H.dismissAfterFlyoutCast(b)
    SecureHandlerWrapScript(b,"OnClick",manager,[[return button,button=="LeftButton" and not down]],[[
        if message then
            self:GetParent():Hide()
            openPanel,openAnchor=nil,nil
        end
    ]])
end

local function panelFor(id)
    local info=C_Flyout and C_Flyout.GetFlyoutInfo(id)
    if not info or not info.isKnown then return end
    local panel=H.flyoutPanel(id)
    if panel.generation==H.flyoutGeneration and panel.prepared then return panel end
    local count=0
    for index=1,info.numSlots do
        local entry=C_Flyout.GetFlyoutSlotInfo(id,index)
        if entry and entry.isKnown then
            count=count+1
            local b=panel.cells[count]
            if not b then
                b=CreateFrame("Button",nil,panel,"SecureActionButtonTemplate")
                H.initSecureButton(b)
                b:SetSize(32,32); b:SetPoint("TOPLEFT",panel,"TOPLEFT",((count-1)%8)*34,-math.floor((count-1)/8)*34)
                b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetAllPoints()
                b.cd=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate")
                b.cd:SetAllPoints(b)
                b.recharge=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate")
                b.recharge:SetAllPoints(b); b.recharge:SetDrawSwipe(false); b.recharge:SetHideCountdownNumbers(true)
                b.current=b.recharge:CreateTexture(nil,"OVERLAY")
                b.current:SetTexture("Interface\\\\Buttons\\\\UI-ActionButton-Border")
                b.current:SetBlendMode("ADD"); b.current:SetPoint("CENTER",b); b.current:SetSize(56,56)
                H.ui.paint(b.current,"SetVertexColor","queueInk")
                b.count=b.recharge:CreateFontString(nil,"OVERLAY","NumberFontNormalSmall")
                b.count:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-1,1)
                b:RegisterForDrag("LeftButton")
                b:SetScript("OnDragStart",dragChild)
                b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetSpellByID(self.spellID); GameTooltip:Show() end)
                b:SetScript("OnLeave",function() GameTooltip:Hide() end)
                H.dismissAfterFlyoutCast(b)
                panel.cells[count]=b
            end
            b.spellID=entry.overrideSpellID and entry.overrideSpellID>0 and entry.overrideSpellID or entry.spellID
            H.setAction(b,"*",{kind="spell",id=b.spellID})
            b.icon:SetTexture(C_Spell.GetSpellTexture(b.spellID)); b:Show()
        end
    end
    for i=count+1,#panel.cells do panel.cells[i]:Hide() end
    if count==0 then return end
    panel:SetSize(math.max(1,math.min(8,count))*34,math.max(1,math.ceil(count/8))*34)
    panel.prepared,panel.generation=true,H.flyoutGeneration
    return panel
end

function H.flyoutLauncher(button,id,suffix)
    local panel=panelFor(id)
    if panel then return "click","clickbutton",H.panelLauncher(button,panel,suffix) end
end

function H.panelLauncher(button,panel,suffix)
    button.flyoutLaunchers=button.flyoutLaunchers or {}
    local launcher=button.flyoutLaunchers[suffix]
    if not launcher then
        launcher=CreateFrame("Button",nil,UIParent,"SecureHandlerBaseTemplate")
        launcher:SetFrameRef("screen",UIParent)
        launcher:RegisterForClicks("AnyUp")
        launcher:EnableMouse(false)
        SecureHandlerWrapScript(launcher,"OnClick",manager,toggle)
        button.flyoutLaunchers[suffix]=launcher
    end
    launcher:SetFrameRef("panel",panel)
    launcher:SetFrameRef("anchor",button.flyoutAnchor or button)
    return launcher
end
function H.closeFlyouts()
    if not manager then return end
    for _,panel in pairs(panels) do panel:Hide() end
    manager:Execute("openPanel,openAnchor=nil,nil")
end
