local _,H=...
local L=H.L
local labels={equipmentset=L("Equipment set"),toy=L("Toy"),flyout=L("Spell flyout"),mount=L("Mount")}
H.collectionTypes=labels

function H.collectionInfo(kind,id)
    if kind=="equipmentset" and C_EquipmentSet then
        local name,icon,_,equipped=C_EquipmentSet.GetEquipmentSetInfo(id)
        return name,icon,equipped
    elseif kind=="toy" and C_ToyBox then
        local _,name,icon=C_ToyBox.GetToyInfo(id)
        return name,icon
    elseif kind=="mount" and C_MountJournal then
        local name,spell,icon,active=C_MountJournal.GetMountInfoByID(id)
        return name,icon,active,spell
    elseif kind=="flyout" and C_Flyout then
        local info=C_Flyout.GetFlyoutInfo(id)
        if info then return info.name,C_Flyout.GetFlyoutTexture(id) end
    end
end

function H.collectionAction(kind,id)
    if kind=="item" and PlayerHasToy and type(id)=="number" and PlayerHasToy(id) then kind="toy" end
    if not labels[kind] then return end
    if kind=="equipmentset" and type(id)=="string" and C_EquipmentSet then id=C_EquipmentSet.GetEquipmentSetID(id) end
    if type(id)=="number" and H.collectionInfo(kind,id) then return {kind=kind,id=id} end
end

function H.collectionRows()
    local rows={}
    local function add(kind,id)
        local name,icon=H.collectionInfo(kind,id)
        if name then rows[#rows+1]={id=id,kind=kind,name=name,icon=icon,detail=labels[kind]} end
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
    return rows
end

-- Build flyout children while unlocked. The toggle and dismiss paths only
-- show/hide preconfigured secure frames, including when opened in combat.
local panels,manager={},nil
local toggle=[[
    local panel=self:GetFrameRef("panel")
    local anchor=self:GetFrameRef("anchor")
    local previous=openPanel
    if previous then previous:Hide() end
    openPanel=nil
    if previous==panel and panel:GetParent()==anchor then return end
    panel:SetParent(anchor)
    panel:ClearAllPoints()
    panel:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,2)
    panel:Show()
    openPanel=panel
]]
local function panelFor(id)
    local info=C_Flyout and C_Flyout.GetFlyoutInfo(id)
    if not info or not info.isKnown then return end
    manager=manager or CreateFrame("Frame",nil,UIParent,"SecureHandlerBaseTemplate")
    local panel=panels[id]
    if not panel then
        panel=CreateFrame("Frame",nil,UIParent,"SecureHandlerBaseTemplate")
        panel:SetFrameStrata("DIALOG"); panel:SetClampedToScreen(true); panel:Hide()
        panel.cells={}; panels[id]=panel
    end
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
                b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetSpellByID(self.spellID); GameTooltip:Show() end)
                b:SetScript("OnLeave",function() GameTooltip:Hide() end)
                SecureHandlerWrapScript(b,"OnClick",manager,[[return button,not down]],[[if message then self:GetParent():Hide(); openPanel=nil end]])
                panel.cells[count]=b
            end
            b.spellID=entry.overrideSpellID or entry.spellID
            H.setAction(b,"*",{kind="spell",id=b.spellID})
            b.icon:SetTexture(C_Spell.GetSpellTexture(b.spellID)); b:Show()
        end
    end
    for i=count+1,#panel.cells do panel.cells[i]:Hide() end
    panel:SetSize(math.max(1,math.min(8,count))*34,math.max(1,math.ceil(count/8))*34)
    panel.prepared,panel.generation=true,H.flyoutGeneration
    return panel
end

function H.flyoutLauncher(button,id,suffix)
    local panel=panelFor(id)
    if not panel then return end
    button.flyoutLaunchers=button.flyoutLaunchers or {}
    local launcher=button.flyoutLaunchers[suffix]
    if not launcher then
        launcher=CreateFrame("Button",nil,UIParent,"SecureHandlerBaseTemplate")
        launcher:RegisterForClicks("AnyUp")
        launcher:EnableMouse(false)
        SecureHandlerWrapScript(launcher,"OnClick",manager,toggle)
        button.flyoutLaunchers[suffix]=launcher
    end
    launcher:SetFrameRef("panel",panel)
    launcher:SetFrameRef("anchor",button.flyoutAnchor or button)
    return "click","clickbutton",launcher
end
function H.closeFlyouts()
    if not manager then return end
    for _,panel in pairs(panels) do panel:Hide() end
    manager:Execute("openPanel=nil")
end
