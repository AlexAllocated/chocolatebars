local _, H = ...
local L=H.L
local targets = {}
local cache = {}
local macros = {}
local function public(value)
    return not issecretvalue or not issecretvalue(value)
end
H.public = public

local scoped={account={},character={}}
local macroIndex={}
function H.macro(name,scope)
    local list=scope and scoped[scope] or not scope and cache
    local m=list and list[name]
    return m and not m.duplicate and m or nil
end
function H.macroAt(index)
    local m=macroIndex[index]
    if m and H.macro(m.name,m.scope) and GetMacroInfo(index)==m.name then return m end
end
function H.reindexMacros()
    wipe(cache); wipe(macros); wipe(macroIndex)
    wipe(scoped.account); wipe(scoped.character)
    local general,personal=GetNumMacros()
    local limit=(Constants and Constants.MacroConsts and Constants.MacroConsts.MAX_ACCOUNT_MACROS) or MAX_ACCOUNT_MACROS or 120
    local function add(index,scope,group)
        local name,icon=GetMacroInfo(index)
        if not name then return end
        local row={index=index,id=name,name=name,icon=icon,scope=scope,group=group,detail=group}
        macros[#macros+1]=row
        macroIndex[index]=row
        if cache[name] then cache[name].duplicate=true else cache[name]={index=index,icon=icon,scope=scope} end
        local list=scoped[scope]
        if list[name] then list[name].duplicate=true else list[name]=row end
    end
    for i=1,general do add(i,"account",L("Account macro")) end
    for i=1,personal do add(limit+i,"character",L("Character macro")) end
    for _,row in ipairs(macros) do
        if not H.macro(row.id,row.scope) then row.disabled=true; row.detail=L("Rename duplicate in Macros") end
    end
end
function H.availableMacros()
    for _,row in ipairs(macros) do
        local m=H.macro(row.id,row.scope)
        if m then row.icon=select(2,GetMacroInfo(m.index)) end
    end
    return macros
end

-- An actual rename supplies the old index and the new name. Never infer a
-- rename from a delete, a matching icon/body, or indices shifting on reload.
function H.watchMacroRenames()
    if not EditMacro or not hooksecurefunc then return end
    hooksecurefunc("EditMacro",function(index,name)
        if not H.char or not public(index) or not public(name) or type(name)~="string" or name=="" then return end
        local old=macroIndex[index]
        if not old or old.name==name or not H.macro(old.name,old.scope) then return end
        local unique=H.macro(old.name)
        H.reindexMacros()
        if H.macro(old.name,old.scope) or not H.macro(name,old.scope) then return end
        H.forEachSavedAction(function(action)
            if action.kind=="macro" and action.id==old.name and (action.scope==old.scope or (not action.scope and unique)) then
                action.id,action.scope=name,old.scope
            end
        end)
    end)
end
function H.sameMapping(a,b)
    if not a or not b or a.kind~=b.kind or a.id~=b.id then return false end
    if a.kind~="macro" or a.scope==b.scope then return true end
    local m,n=H.macro(a.id,a.scope),H.macro(b.id,b.scope)
    return m and n and m.index==n.index or false
end

function H.actionLabel(a)
    if not a then return L("Empty") end
    if a.kind=="petaction" and not H.petActionInfo(a.id) then
        if type(a.id)=="string" then return _G[a.id] or L("Combat pet") end
        return C_Spell.GetSpellName(a.id) or L("Combat pet")
    end
    if a.kind=="binding" then return GetBindingName(a.id) or a.id end
    if a.kind=="slot" or a.kind=="native" then
        local mapped=H.slotAssignment(a.id)
        if mapped then return H.actionLabel(mapped) end
        local text=C_ActionBar.GetActionText and C_ActionBar.GetActionText(a.id)
        return public(text) and type(text)=="string" and text~="" and text or (H.F("WoW action slot {1}",a.id))
    end
    if a.kind=="spell" then return C_Spell.GetSpellName(a.id) or (H.F("Spell {1}",a.id)) end
    if a.kind=="item" then return C_Item.GetItemNameByID(a.id) or (H.F("Item {1}",a.id)) end
    local name=H.collectionInfo(a.kind,a.id)
    return name or H.collectionTypes[a.kind] or tostring(a.id)
end
function H.actionIcon(a)
    if a.kind=="slot" or a.kind=="native" then return C_ActionBar.GetActionTexture and C_ActionBar.GetActionTexture(a.id) or 134400 end
    if a.kind=="spell" then local _, icon = H.spellAppearance(a.id); return icon end
    if a.kind=="item" then return C_Item.GetItemIconByID(a.id) or 134400 end
    if H.collectionTypes[a.kind] then return select(2,H.collectionInfo(a.kind,a.id)) or 134400 end
    local m=H.macro(a.id,a.scope)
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
    if a.kind=="slot" and type(a.id)=="number" and a.id>0 and a.id==math.floor(a.id) then return "action","action",a.id end
    if a.kind=="item" then return "item","item","item:"..a.id end
    if a.kind=="petaction" then return H.petDispatch(a.id) end
    if a.kind=="special" or a.kind=="battlepet" or a.kind=="outfit" then return H.secureJournalAction(a.kind,a.id) end
    if a.kind=="toy" then return "toy","toy",a.id end
    if a.kind=="equipmentset" then return "equipmentset","equipmentset",H.collectionInfo(a.kind,a.id) end
    if a.kind=="flyout" then return H.flyoutLauncher(button,a.id,suffix) end
    if a.kind=="mount" then
        local spell=select(4,H.collectionInfo(a.kind,a.id))
        if spell then return H.spellDispatch(spell) end
    end
    if a.kind=="macro" then
        local m=H.macro(a.id,a.scope)
        if m then return "macro","macro",H.macro(a.id) and a.id or m.index end
    end
end
function H.setAction(button,prefix,a,suffix,command)
    suffix=suffix or "1"
    local kind,attribute,value = secureValue(a,button,prefix..suffix)
    if not a and command then kind,attribute,value=H.secureShortcut(command) end
    local values=button.handCasterActions
    if not values then values={}; button.handCasterActions=values end
    local old=values[prefix..suffix]
    local toggle=a and a.kind=="petaction" and H.petToggle(a.id) or nil
    if toggle or (old and old.toggle) then
        local auto=suffix=="1" and "3" or suffix.."Auto"
        button:SetAttribute(prefix.."type"..auto,toggle and "macro" or "")
        button:SetAttribute(prefix.."macrotext"..auto,toggle)
    end
    local hold=kind=="action" and a and a.kind=="spell" and C_Spell.IsPressHoldReleaseSpell and C_Spell.IsPressHoldReleaseSpell(C_Spell.GetOverrideSpell(a.id) or a.id)
    if old and old.kind==kind and old.attribute==attribute and old.value==value and old.hold==hold and old.toggle==toggle then return end
    if old and old.attribute and old.attribute~=attribute then button:SetAttribute(prefix..old.attribute..suffix,nil) end
    button:SetAttribute(prefix.."type"..suffix,kind or "")
    if attribute then button:SetAttribute(prefix..attribute..suffix,value) end
    if kind=="action" or (old and old.kind=="action") then

        button:SetAttribute(prefix.."hc-empower"..suffix,hold or false)
        button:SetAttribute(prefix.."typerelease"..suffix,kind=="action" and "actionrelease" or "")
        button:SetAttribute(prefix.."checkmouseovercast"..suffix,kind=="action")
        button:SetAttribute("hc-native-casts",true)
    end
    values[prefix..suffix]={kind=kind,attribute=attribute,value=value,hold=hold,toggle=toggle}
end
-- Virtual button suffixes let Blizzard dispatch the complete action (including
-- a native stance-button click). The secure wrapper chooses a preloaded suffix
-- on the physical click, including combat, without rewriting any bindings.
local castHeader
-- Native action buttons use their explicit actionpage or the current main page.
-- Read that same secure attribute at click time, including combat transitions.
function H.prepareSlotClick(tile,prefix,index,command,suffix)
    suffix=suffix or "1"
    local route,button,slot=H.slotRoute(command)
    local ref=route and (route.main and "main" or route.name)
    if button and ref~="main" then castHeader:SetFrameRef(ref,button) end
    tile:SetAttribute(prefix.."hc-linked"..suffix,ref)
    tile:SetAttribute(prefix.."hc-index"..suffix,route and route.paged and route.index or nil)
    tile:SetAttribute(prefix.."hc-slot"..suffix,route and not route.paged and slot or nil)
    tile:SetAttribute(prefix.."hc-temp"..suffix,index)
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
    -- A HUD tile may show its home layer while another bar owns the
    -- physical modifier. Use the same prefix routing as the default cast.
    local rule
    if self:GetAttribute("hc-widget") then
        rule=self:GetEffectiveAttribute("hc-stance","LeftButton")
    else
        rule=self:GetAttribute("*hc-stance1")
    end
    if button=="MiddleButton" then
        if rule then
            local name=SecureCmdOptionParse(rule)
            if name and name~="" then return name.."Auto" end
        end
        return
    end
    if button~="LeftButton" then return end
    -- Finish an empowered press on its original slot if a modifier, form
    -- or vehicle page changes before the release.
    local pressed=self:GetAttribute("hc-held-slot")
    if pressed then
        self:SetAttribute("hc-held-slot",nil)
        if not down then
            self:SetAttribute("*action-HCRelease",pressed)
            self:SetAttribute("pressAndHoldAction",true)
            return "HCRelease"
        end
    end
    local form
    if rule then
        local name=SecureCmdOptionParse(rule)
        if name and name~="" then form=name end
    end
    if self:GetAttribute("hc-has-slot") then
        local ref=self:GetEffectiveAttribute("hc-linked",form or button)
        local index=self:GetEffectiveAttribute("hc-index",form or button)
        local slot=self:GetEffectiveAttribute("hc-slot",form or button)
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
            local hold=native:GetAttribute("pressAndHoldAction") or false
            self:SetAttribute("pressAndHoldAction",hold)
            if down and hold then self:SetAttribute("hc-held-slot",slot) end
            return "HCBarSlot"
        end
    end
    if form then button=form end
    if self:GetAttribute("hc-native-casts") then
        local hold=self:GetEffectiveAttribute("hc-empower",button) or false
        if self:GetEffectiveAttribute("type",button)=="action" then
            local slot=self:GetEffectiveAttribute("action",button)
            if slot and not hold and IsPressHoldReleaseSpell then
                local kind,id=GetActionInfo(slot)
                if kind=="spell" and id then hold=IsPressHoldReleaseSpell(id) end
            end
            if down and hold then self:SetAttribute("hc-held-slot",slot) end
        end
        self:SetAttribute("pressAndHoldAction",hold or false)
    end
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
function H.setStanceActions(button,stances,prefix)
    prefix=prefix or "*"
    local prior=button.hcStances and button.hcStances[prefix]
    if not stances and not prior then return end
    for id,old in pairs(prior or {}) do
        local suffix="-HCForm"..id
        if not stances or stances[id]==nil then H.setAction(button,prefix,nil,suffix) end
        if old and old.kind=="binding" and H.isNativeSlotBinding(old.id) then
            H.prepareSlotClick(button,prefix,nil,nil,suffix)
        end
    end
    local conditions={}
    if stances then
        for slot,id in pairs(H.stanceBySlot) do
            local action=stances[id]
            if action~=nil then
                local name="HCForm"..id
                local command
                if action and action.kind=="binding" then
                    command,action=action.id,nil
                    if H.isNativeSlotBinding(command) then H.prepareSlotClick(button,prefix,nil,command,"-"..name) end
                end
                H.setAction(button,prefix,action or nil,"-"..name,command)
                conditions[#conditions+1]="[form:"..slot.."] "..name
            end
        end
    end
    button:SetAttribute(prefix.."hc-stance1",#conditions>0 and table.concat(conditions,"; ") or nil)
    button.hcStances=button.hcStances or {}
    button.hcStances[prefix]=stances
end
function H.initSecureButton(b)
    if not castHeader then
        castHeader=CreateFrame("Frame",nil,UIParent,"SecureHandlerBaseTemplate")
        H.refreshMouseoverCasting()
    end
    SecureHandlerWrapScript(b,"OnClick",castHeader,selectCast,clearMouseover)
    b:RegisterForClicks("AnyDown","AnyUp")
    b:SetAttribute("*type-HCRelease","action")
    b:SetAttribute("*typerelease-HCRelease","actionrelease")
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
            if self.wheelKey then H.flashWheelKey(self.wheelKey,self.wheelLayer,self.wheelDevice) end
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
            local input=binding.token or inputs[binding.id]
            local wheel=input=="MOUSEWHEELUP" or input=="MOUSEWHEELDOWN" or binding.id=="WU" or binding.id=="WD"
            if binding.action or binding.stances or wheel then
                active = active + 1
                b = target(active)
                b.wheelKey=wheel and binding.id or nil
                b.wheelLayer,b.wheelDevice=binding.layer,binding.device
                b.flyoutAnchor=H.hudAnchor(binding.id,binding.layer,binding.device)
                H.setAction(b,"*",binding.action)
                H.setStanceActions(b,binding.stances)
            end
            SetOverrideBindingClick(H.bindingOwner,false,binding.key,b:GetName(),"LeftButton")
            H.routeKey(index,binding)
        end
        H.boundCount = H.boundCount + 1
    end
end

local function cooldown(cd,id,duration,data,charges)
    if duration and cd.SetCooldownFromDurationObject then
        local timer=duration(id)
        if timer then cd:SetCooldownFromDurationObject(timer) end
    elseif data then
        local info=data(id)
        if not public(info) or not info then return end
        local start,length,rate
        if charges then start,length,rate=info.cooldownStartTime,info.cooldownDuration,info.chargeModRate
        else start,length,rate=info.startTime,info.duration,info.modRate end
        if public(start) and public(length) and start and length then
            cd:SetCooldown(start,length,public(rate) and rate or 1)
        end
    end
end
local function spellCooldown(tile,id)
    cooldown(tile.cd,id,C_Spell.GetSpellCooldownDuration,C_Spell.GetSpellCooldown)
    cooldown(tile.recharge,id,C_Spell.GetSpellChargeDuration,C_Spell.GetSpellCharges,true)
end
H.spellCooldown=spellCooldown
local function spellPresentation(tile, assignedID)
    tile.assignedSpellID=assignedID
    local id, icon, active = H.spellAppearance(H.assistedDisplay(assignedID))
    tile.displaySpellID = id
    tile.icon:SetTexture(icon)
    tile.activeGlow:SetAlphaFromBoolean(active)
    if C_Spell.GetSpellDisplayCount then tile.count:SetText(C_Spell.GetSpellDisplayCount(id)) end
    spellCooldown(tile,id)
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
local function itemFeedback(tile)
    local id,slot=tile.displayItemID,tile.nativeSlot
    local quality
    if id and not tile.toyID then
        local equipped
        if slot and C_ActionBar.IsEquippedAction then equipped=C_ActionBar.IsEquippedAction(slot)
        elseif C_Item.IsEquippedItem then equipped=C_Item.IsEquippedItem(id) end
        if not public(equipped) or equipped~=nil then tile.activeGlow:SetAlphaFromBoolean(equipped) end
        if slot and C_ActionBar.GetProfessionQualityInfo then
            quality=C_ActionBar.GetProfessionQualityInfo(slot)
        elseif C_TradeSkillUI then
            if C_TradeSkillUI.GetItemReagentQualityInfo then quality=C_TradeSkillUI.GetItemReagentQualityInfo(id) end
            if public(quality) and not quality and C_TradeSkillUI.GetItemCraftedQualityInfo then
                quality=C_TradeSkillUI.GetItemCraftedQualityInfo(id)
            end
        end
    end
    local atlas=public(quality) and quality and quality.iconInventory
    if public(atlas) and atlas then
        tile.quality:SetAtlas(atlas)
        tile.quality:Show()
    else tile.quality:Hide() end
end

function H.paintAction(tile,a)
    tile.displaySpellID,tile.displayItemID,tile.assignedSpellID,tile.effectSpellID=nil,nil,nil,nil
    if not a or tile.nativeSlot~=a.id or (a.kind~="slot" and a.kind~="native") then tile.combatFar=nil end
    tile.flyoutID,tile.nativeSlot,tile.toyID,tile.petError=nil,nil,nil,nil
    tile.petActionID,tile.petAuto,tile.outfitLocked=nil,nil,nil
    tile.activeGlow:SetAlpha(0)
    tile.icon:SetTexture(nil)
    H.ui.paint(tile.icon,"SetVertexColor","white"); tile.icon:SetDesaturated(false)
    tile.count:SetText("")
    tile.actionText:SetText("")
    tile.cd:Clear(); tile.recharge:Clear()
    tile.lowMask:SetAlpha(0); tile.farMask:SetAlpha(0); tile.unusableMask:SetAlpha(0)
    tile.lowMark:SetAlpha(0); tile.farMark:SetAlpha(0); tile.unusableMark:SetAlpha(0)
    local kind=a and a.kind
    if kind=="spell" then spellPresentation(tile,a.id)
    elseif kind=="item" or kind=="toy" then
        itemPresentation(tile,a.id)
        if kind=="toy" then tile.count:SetText(""); tile.toyID=a.id end
    elseif kind=="macro" then
        local m=H.macro(a.id,a.scope)
        local name,icon,body
        if m then name,icon,body=GetMacroInfo(m.index) end
        if name==a.id then
            local spell,item=macroDisplay(m.index,body)
            if spell then spellPresentation(tile,spell) elseif item then itemPresentation(tile,item) end
            if (icon and icon~=134400) or (not spell and not item) then tile.icon:SetTexture(icon or 134400) end
        else tile.icon:SetTexture(134400); tile.icon:SetDesaturated(true) end
    elseif kind=="slot" or kind=="native" then
        local slot=a.id
        tile.nativeSlot=slot
        local act,id=GetActionInfo(slot)
        if public(act) and public(id) then
            if act=="spell" then tile.displaySpellID=H.nativeSpellID(slot)
            elseif act=="item" then
                tile.displayItemID=id
                local spell=C_ActionBar.GetSpell and C_ActionBar.GetSpell(slot)
                if public(spell) and spell and spell>0 then tile.effectSpellID=spell end
            elseif act=="flyout" then tile.flyoutID=id
            elseif act=="petaction" then
                local pet=H.petActionID(id)
                if type(pet)=="number" then tile.displaySpellID=pet end
            elseif act=="macro" and GetMacroSpell then
                local action=H.slotAssignment(slot)
                local m=action and H.macro(action.id,action.scope)
                if m then
                    local spell=GetMacroSpell(m.index)
                    if public(spell) then tile.displaySpellID=spell end
                end
            end
        end
        if C_ActionBar.GetActionTexture then tile.icon:SetTexture(C_ActionBar.GetActionTexture(slot)) end
        if C_ActionBar.GetActionDisplayCount then tile.count:SetText(C_ActionBar.GetActionDisplayCount(slot)) end
        cooldown(tile.cd,slot,C_ActionBar.GetActionCooldownDuration,C_ActionBar.GetActionCooldown)
        cooldown(tile.recharge,slot,C_ActionBar.GetActionChargeDuration,C_ActionBar.GetActionCharges,true)
    elseif kind=="petaction" then H.paintPetAction(tile,a.id)
    elseif H.collectionTypes[kind] then
        local name,icon,active,spell=H.collectionInfo(kind,a.id)
        if spell then spellPresentation(tile,spell) end
        tile.icon:SetTexture(icon or 134400)
        if public(active) and active~=nil then tile.activeGlow:SetAlphaFromBoolean(active) end
        if kind=="flyout" then tile.flyoutID=a.id end
        local unavailable=not name
        if name and (kind=="battlepet" or (kind=="special" and a.id=="randompet")) then
            if C_PetJournal.GetSummonBattlePetCooldown then
                local start,duration=C_PetJournal.GetSummonBattlePetCooldown()
                if public(start) and public(duration) and start and duration then tile.cd:SetCooldown(start,duration) end
            end
            if kind=="special" then
                tile.displaySpellID=nil
                unavailable=not not (C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle())
            elseif C_PetJournal.GetPetSummonInfo and public(active) and not active then
                local canSummon,_,reason=C_PetJournal.GetPetSummonInfo(a.id)
                unavailable=public(canSummon) and canSummon==false
                if unavailable and public(reason) and reason~="" then tile.petError=reason end
            end
        elseif name and kind=="outfit" then
            local data=Constants and Constants.TransmogOutfitDataConsts
            local spellID=data and data.EQUIP_TRANSMOG_OUTFIT_MANUAL_SPELL_ID
            if spellID then spellCooldown(tile,spellID) end
        end
        tile.icon:SetDesaturated(unavailable)
        if unavailable then tile.unusableMark:SetAlpha(1) end
    end
    -- Display short names when there is room. Keep the full name in the
    -- tooltip for narrow keys and avoid crowding a stack or charge count.
    local caption
    if tile.nativeSlot and C_ActionBar.UsesActionText and C_ActionBar.GetActionText then
        local uses=C_ActionBar.UsesActionText(tile.nativeSlot)
        if public(uses) and uses then caption=C_ActionBar.GetActionText(tile.nativeSlot) end
    elseif kind=="macro" then caption=a.id end
    local count=tile.count:GetText()
    if public(caption) and caption and public(count) and (not count or count=="") then
        tile.actionText:SetText(caption)
        if tile.actionText:GetStringWidth()>(tile.slotWidth or 32)-6 then tile.actionText:SetText("") end
    end
    H.paintActionStatus(tile,a)
    itemFeedback(tile)
    H.updateUsability(tile)
    H.updateLockout(tile,tile.displaySpellID or tile.effectSpellID,tile.nativeSlot)
    H.updateCurrentSpell(tile)
    H.combatFeedback(tile)
end
