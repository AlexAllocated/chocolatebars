local _, H = ...
local L=H.L
local targets = {}
local cache = {}
local macros = {}
local function public(value)
    return not issecretvalue or not issecretvalue(value)
end
H.public = public

function H.reindexMacros()
    wipe(cache); wipe(macros)
    local general, personal = GetNumMacros()
    local limit = (Constants and Constants.MacroConsts and Constants.MacroConsts.MAX_ACCOUNT_MACROS) or MAX_ACCOUNT_MACROS or 120
    local function add(i,scope)
        local name, icon = GetMacroInfo(i)
        if name then
            macros[#macros+1]={id=name,name=name,icon=icon,group=scope,detail=scope}
            if cache[name] then cache[name].duplicate = true
            else cache[name] = {index=i,icon=icon} end
        end
    end
    for i=1,general do add(i,L("Account macro")) end
    for i=1,personal do add(limit+i,L("Character macro")) end
    for _,row in ipairs(macros) do
        if cache[row.id].duplicate then row.disabled=true; row.detail=L("Rename duplicate in Macros") end
    end
end
function H.availableMacros()
    for _,row in ipairs(macros) do
        local m=H.macro(row.id)
        if m then row.icon=select(2,GetMacroInfo(m.index)) end
    end
    return macros
end
function H.macro(name)
    local m = cache[name]
    return m and not m.duplicate and m or nil
end

function H.actionLabel(a)
    if not a then return L("Empty") end
    if a.kind=="binding" then return GetBindingName(a.id) or a.id end
    if a.kind=="native" then
        local mapped=H.slotAssignment(a.id)
        if mapped then return H.actionLabel(mapped) end
        local text=C_ActionBar.GetActionText and C_ActionBar.GetActionText(a.id)
        return public(text) and type(text)=="string" and text~="" and text or (H.F("WoW action slot {1}",a.id))
    end
    if a.kind=="spell" then return C_Spell.GetSpellName(a.id) or (H.F("Spell {1}",a.id)) end
    if a.kind=="item" then return C_Item.GetItemNameByID(a.id) or (H.F("Item {1}",a.id)) end
    local name=H.collectionInfo(a.kind,a.id)
    return name or tostring(a.id)
end
function H.actionIcon(a)
    if a.kind=="native" then return C_ActionBar.GetActionTexture(a.id) end
    if a.kind=="spell" then local _, icon = H.spellAppearance(a.id); return icon end
    if a.kind=="item" then return C_Item.GetItemIconByID(a.id) or 134400 end
    if H.collectionTypes[a.kind] then return select(2,H.collectionInfo(a.kind,a.id)) or 134400 end
    local m=H.macro(a.id)
    if m then return select(2,GetMacroInfo(m.index)) or 134400 end
    return 134400
end
local function secureValue(a,button,suffix)
    if not a then return end
    if a.kind=="spell" then
        local slot=H.nativeSpellSlot(a.id)
        if slot then return "action","action",slot end
        return H.spellDispatch(a.id)
    end
    if a.kind=="item" then return "item","item","item:"..a.id end
    if a.kind=="toy" then return "toy","toy",a.id end
    if a.kind=="equipmentset" then return "equipmentset","equipmentset",H.collectionInfo(a.kind,a.id) end
    if a.kind=="flyout" then return H.flyoutLauncher(button,a.id,suffix) end
    if a.kind=="mount" then
        local spell=select(4,H.collectionInfo(a.kind,a.id))
        if spell then return H.spellDispatch(spell) end
    end
    if a.kind=="macro" and H.macro(a.id) then return "macro","macro",a.id end
end
function H.setAction(button,prefix,a,suffix,command)
    suffix=suffix or "1"
    local kind,attribute,value = secureValue(a,button,prefix..suffix)
    if not a and command then kind,attribute,value=H.secureShortcut(command) end
    local values=button.handCasterActions
    if not values then values={}; button.handCasterActions=values end
    local old=values[prefix..suffix]
    local hold=kind=="action" and C_Spell.IsPressHoldReleaseSpell and C_Spell.IsPressHoldReleaseSpell(C_Spell.GetOverrideSpell(a.id) or a.id)
    if old and old.kind==kind and old.attribute==attribute and old.value==value and old.hold==hold then return end
    if old and old.attribute and old.attribute~=attribute then button:SetAttribute(prefix..old.attribute..suffix,nil) end
    button:SetAttribute(prefix.."type"..suffix,kind or "")
    if attribute then button:SetAttribute(prefix..attribute..suffix,value) end
    if kind=="action" or (old and old.kind=="action") then

        button:SetAttribute(prefix.."hc-empower"..suffix,hold or false)
        button:SetAttribute(prefix.."typerelease"..suffix,kind=="action" and "actionrelease" or "")
        button:SetAttribute(prefix.."checkmouseovercast"..suffix,kind=="action")
        button:SetAttribute("hc-native-casts",true)
    end
    values[prefix..suffix]={kind=kind,attribute=attribute,value=value,hold=hold}
end
-- Virtual button suffixes let Blizzard dispatch the complete action (including
-- a native stance-button click). The secure wrapper chooses a preloaded suffix
-- on the physical click, including combat, without rewriting any bindings.
local castHeader
-- Native action buttons use their explicit actionpage or the current main page.
-- Read that same secure attribute at click time, including combat transitions.
function H.prepareSlotClick(tile,prefix,index,command)
    local route,button,slot=H.slotRoute(command)
    local ref=route and (route.main and "main" or route.name)
    if button and ref~="main" then castHeader:SetFrameRef(ref,button) end
    tile:SetAttribute(prefix.."hc-linked1",ref)
    tile:SetAttribute(prefix.."hc-index1",route and route.paged and route.index or nil)
    tile:SetAttribute(prefix.."hc-slot1",route and not route.paged and slot or nil)
    tile:SetAttribute(prefix.."hc-temp1",index)
    if index or route then
        tile:SetAttribute("hc-has-slot",true)
        tile:SetAttribute("hc-native-casts",true)
        tile:SetAttribute("*type-HCBarSlot","action")
        tile:SetAttribute("*typerelease-HCBarSlot","actionrelease")
        tile:SetAttribute("*checkmouseovercast-HCBarSlot",true)
    end
end
function H.refreshMouseoverCasting()
    if not castHeader or InCombatLockdown() then return end
    local modifier=GetCVarBool("enableMouseoverCast") and GetModifiedClick("MOUSEOVERCAST") or nil
    if modifier~=castHeader:GetAttribute("hc-mouseover") then castHeader:SetAttribute("hc-mouseover",modifier) end
end

-- Blizzard's checkmouseovercast looks up an action-bar slot. These buttons
-- cast a spell or item directly. Resolve that payload after selecting its
-- form and let the secure click handler use the hovered unit for this click.
local selectCast=[[
    if button~="LeftButton" then return end
    if self:GetAttribute("hc-has-slot") then
        local ref=self:GetEffectiveAttribute("hc-linked",button)
        local index=self:GetEffectiveAttribute("hc-index",button)
        local slot=self:GetEffectiveAttribute("hc-slot",button)
        local temporary=self:GetEffectiveAttribute("hc-temp",button)
        if temporary and SecureCmdOptionParse("[vehicleui][overridebar][possessbar][shapeshift][bonusbar:5] yes")=="yes" then
            ref,index,slot="main",temporary,nil
        end
        if ref then
            if ref=="main" then
                local override=control:GetFrameRef("overridebar")
                ref=(override and override:IsShown() and "OverrideActionBarButton" or "ActionButton")..index
            end
            local native=control:GetFrameRef(ref)
            if not native then return false end
            if index then
                local page=native:GetEffectiveAttribute("actionpage","LeftButton") or GetActionBarPage()
                slot=(page-1)*12+index
            end
            if not slot then return false end
            self:SetAttribute("*action-HCBarSlot",slot)
            self:SetAttribute("pressAndHoldAction",native:GetAttribute("pressAndHoldAction") or false)
            return "HCBarSlot"
        end
    end
    local rule=self:GetAttribute("hc-stance-rule")
    if rule and (not self:GetAttribute("hc-widget") or self:GetEffectiveAttribute("hc-base",button)) then
        local name=SecureCmdOptionParse(rule)
        if name and name~="" then button=name end
    end
    if self:GetAttribute("hc-native-casts") then self:SetAttribute("pressAndHoldAction",self:GetEffectiveAttribute("hc-empower",button) or false) end
    local modifier=control:GetAttribute("hc-mouseover")
    if modifier and (modifier=="NONE" or IsModifiedClick("MOUSEOVERCAST")) and UnitExists("mouseover") then
        local kind=self:GetEffectiveAttribute("type",button)
        if kind=="spell" or kind=="item" then
            local value=self:GetEffectiveAttribute(kind,button)
            local helpful=kind=="spell" and IsSpellHelpful or IsHelpfulItem
            local harmful=kind=="spell" and IsSpellHarmful or IsHarmfulItem
            if value and ((PlayerCanAssist("mouseover") and helpful(value)) or (PlayerCanAttack("mouseover") and harmful(value))) then
                self:SetAttribute("unit","mouseover")
                return button,true
            end
        end
    end
    return button
]]
local clearMouseover=[[self:SetAttribute("unit",nil)]]
function H.setStanceActions(button,stances)
    local prior=button.hcStances
    if not stances and not prior then return end
    for id in pairs(prior or {}) do
        if not stances or stances[id]==nil then H.setAction(button,"*",nil,"-HCForm"..id) end
    end
    local conditions={}
    if stances then
        for slot,id in pairs(H.stanceBySlot) do
            if stances[id]~=nil then
                local name="HCForm"..id
                H.setAction(button,"*",stances[id] or nil,"-"..name)
                conditions[#conditions+1]="[form:"..slot.."] "..name
            end
        end
    end
    button:SetAttribute("hc-stance-rule",#conditions>0 and table.concat(conditions,"; ") or nil)
    button.hcStances=stances
end
function H.initSecureButton(b)
    if not castHeader then
        castHeader=CreateFrame("Frame",nil,UIParent,"SecureHandlerBaseTemplate")
        H.refreshMouseoverCasting()
    end
    SecureHandlerWrapScript(b,"OnClick",castHeader,selectCast,clearMouseover)
    b:RegisterForClicks("AnyDown","AnyUp")
    b:SetAttribute("checkselfcast",true)
    b:SetAttribute("checkfocuscast",true)
end
local function target(index)
    if not targets[index] then
        local b = CreateFrame("Button","HandCasterInput"..index,UIParent,"SecureActionButtonTemplate")
        b:SetSize(1,1)
        b:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",0,0)
        b:EnableMouse(false)
        H.initSecureButton(b)
        b:HookScript("OnClick",function(self)
            if self.wheelKey then H.flashWheelKey(self.wheelKey,self.wheelLayer) end
        end)
        targets[index] = b
    end
    return targets[index]
end
function H.rebind(layout,inputs,records,enabled,plan)
    H.bindingOwner = H.bindingOwner or CreateFrame("Frame",nil,UIParent)
    ClearOverrideBindings(H.bindingOwner)
    H.boundCount = 0
    H.clearNativeRoutes()
    if castHeader then H.prepareBarReferences(castHeader) end
    if not plan then
        plan=enabled and H.bindingPlan(layout,inputs,records) or {}
        H.prepareNativeSlots(plan,enabled and layout,records)
    end
    if not enabled then return end
    local empty = target(0)
    H.setAction(empty,"*",nil)
    local active = 0
    for index,binding in ipairs(plan) do
        local b = empty
        if binding.move then
            SetOverrideBinding(H.bindingOwner,false,binding.key,binding.move)
        else
            local input=inputs[binding.id]
            local wheel=input=="MOUSEWHEELUP" or input=="MOUSEWHEELDOWN" or binding.id=="WU" or binding.id=="WD"
            if binding.action or binding.stances or wheel then
                active = active + 1
                b = target(active)
                b.wheelKey=wheel and binding.id or nil
                b.wheelLayer=binding.layer
                b.flyoutAnchor=H.hudAnchor(binding.id,binding.layer)
                H.setAction(b,"*",binding.action)
                H.setStanceActions(b,binding.stances)
            end
            SetOverrideBindingClick(H.bindingOwner,false,binding.key,b:GetName(),"LeftButton")
            H.routeKey(index,binding)
        end
        H.boundCount = H.boundCount + 1
    end
end

local function spellPresentation(tile, assignedID)
    tile.assignedSpellID=assignedID
    local id, icon, active = H.spellAppearance(H.assistedDisplay(assignedID))
    tile.displaySpellID = id
    tile.icon:SetTexture(icon)
    tile.activeGlow:SetAlphaFromBoolean(active)
    if C_Spell.GetSpellDisplayCount then tile.count:SetText(C_Spell.GetSpellDisplayCount(id)) end
    if C_Spell.GetSpellCooldownDuration and tile.cd.SetCooldownFromDurationObject then
        local duration = C_Spell.GetSpellCooldownDuration(id)
        if duration then tile.cd:SetCooldownFromDurationObject(duration) end
        if C_Spell.GetSpellChargeDuration then
            local recharge = C_Spell.GetSpellChargeDuration(id)
            if recharge then tile.recharge:SetCooldownFromDurationObject(recharge) end
        end
    else
        local info = C_Spell.GetSpellCooldown(id)
        if info and public(info.startTime) and public(info.duration) then tile.cd:SetCooldown(info.startTime,info.duration) end
    end

end
local function itemPresentation(tile,id)
    tile.displayItemID=id
    tile.icon:SetTexture(C_Item.GetItemIconByID(id) or 134400)
    if C_Item.GetItemSpell then
        local effect=select(2,C_Item.GetItemSpell(id))
        if public(effect) then tile.effectSpellID=effect end
    end
    local count = C_Item.GetItemCount(id,false,true)
    if not public(count) or count ~= 1 then tile.count:SetText(count) end
    local start,duration = C_Item.GetItemCooldown(id)
    if public(start) and public(duration) then tile.cd:SetCooldown(start,duration) end

end
function H.updateCurrentSpell(tile)
    local current=false
    if tile.nativeSlot and C_ActionBar.IsCurrentAction then current=C_ActionBar.IsCurrentAction(tile.nativeSlot)
    elseif tile.displaySpellID then current=C_Spell.IsCurrentSpell(tile.displaySpellID) end
    tile.currentSpellBorder:SetAlphaFromBoolean(current)
end

-- Blizzard evaluates macro conditions. Resolve an explicit #showtooltip
-- separately because its display target can differ from what the macro casts.
local function macroDisplay(index,body)
    local spell=GetMacroSpell and GetMacroSpell(index)
    if not public(spell) then spell=nil end
    local _,link
    if GetMacroItem then _,link=GetMacroItem(index) end
    local item=public(link) and link and C_Item.GetItemIDForItemInfo(link)
    if body and SecureCmdOptionParse then
        for line in body:gmatch("[^\r\n]+") do
            local directive,options=line:match("^%s*#(%a+)%s*(.-)%s*$")
            if directive and (directive:lower()=="showtooltip" or directive:lower()=="show") then
                local value=SecureCmdOptionParse(options)
                if public(value) and value and value~="" then
                    local inventory=tonumber(value)
                    local targetItem=value:match("^item:(%d+)")
                    if inventory and inventory>=0 and inventory<=19 and GetInventoryItemID then
                        targetItem=GetInventoryItemID("player",inventory)
                    end
                    if targetItem then return nil,tonumber(targetItem) end
                    local selected=C_Spell.GetSpellIDForSpellIdentifier(value)
                    if selected then return selected end
                    targetItem=C_Item.GetItemIDForItemInfo and C_Item.GetItemIDForItemInfo(value)
                    if targetItem then return nil,targetItem end
                end
                break
            end
        end
    end
    return spell,item
end
function H.paintAction(tile,a)
    tile.displaySpellID,tile.displayItemID,tile.assignedSpellID,tile.effectSpellID=nil,nil,nil,nil
    tile.flyoutID,tile.nativeSlot,tile.toyID=nil,nil,nil
    tile.activeGlow:SetAlpha(0)
    tile.icon:SetTexture(nil)
    H.ui.paint(tile.icon,"SetVertexColor","white"); tile.icon:SetDesaturated(false)
    tile.count:SetText("")
    tile.cd:Clear(); tile.recharge:Clear()
    tile.lowMask:SetAlpha(0); tile.farMask:SetAlpha(0); tile.unusableMask:SetAlpha(0)
    tile.lowMark:SetAlpha(0); tile.farMark:SetAlpha(0); tile.unusableMark:SetAlpha(0)
    local kind=a and a.kind
    if kind=="spell" then spellPresentation(tile,a.id)
    elseif kind=="item" or kind=="toy" then
        itemPresentation(tile,a.id)
        if kind=="toy" then tile.count:SetText(""); tile.toyID=a.id end
    elseif kind=="macro" then
        local m=H.macro(a.id)
        local name,icon,body
        if m then name,icon,body=GetMacroInfo(m.index) end
        if name==a.id then
            local spell,item=macroDisplay(m.index,body)
            if spell then spellPresentation(tile,spell) elseif item then itemPresentation(tile,item) end
            if (icon and icon~=134400) or (not spell and not item) then tile.icon:SetTexture(icon or 134400) end
        else tile.icon:SetTexture(134400); tile.icon:SetDesaturated(true) end
    elseif kind=="native" then
        local slot=a.id
        tile.nativeSlot=slot
        local act,id=GetActionInfo(slot)
        if public(act) and public(id) then
            if act=="spell" then tile.displaySpellID=H.nativeSpellID(slot)
            elseif act=="item" then tile.displayItemID=id
            elseif act=="flyout" then tile.flyoutID=id
            elseif act=="macro" and GetMacroSpell then
                local text=C_ActionBar.GetActionText(slot)
                if public(text) and text then
                    local spell=GetMacroSpell(text)
                    if public(spell) then tile.displaySpellID=spell end
                end
            end
        end
        if C_ActionBar.GetActionTexture then tile.icon:SetTexture(C_ActionBar.GetActionTexture(slot)) end
        if C_ActionBar.GetActionDisplayCount then tile.count:SetText(C_ActionBar.GetActionDisplayCount(slot)) end
        if C_ActionBar.GetActionCooldownDuration then
            local duration=C_ActionBar.GetActionCooldownDuration(slot)
            if duration then tile.cd:SetCooldownFromDurationObject(duration) end
        end
        if C_ActionBar.GetActionChargeDuration then
            local duration=C_ActionBar.GetActionChargeDuration(slot)
            if duration then tile.recharge:SetCooldownFromDurationObject(duration) end
        end
    elseif H.collectionTypes[kind] then
        local name,icon,active,spell=H.collectionInfo(kind,a.id)
        if spell then spellPresentation(tile,spell) end
        tile.icon:SetTexture(icon or 134400)
        if public(active) and active~=nil then tile.activeGlow:SetAlphaFromBoolean(active) end
        if kind=="flyout" then tile.flyoutID=a.id end
        tile.icon:SetDesaturated(not name)
    end
    H.updateUsability(tile)
    H.updateLockout(tile,tile.displaySpellID or tile.effectSpellID,tile.nativeSlot)
    H.updateCurrentSpell(tile)
    H.combatFeedback(tile)
end
