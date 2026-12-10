local _, H = ...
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
    for i=1,general do add(i,"Account macro") end
    for i=1,personal do add(limit+i,"Character macro") end
    for _,row in ipairs(macros) do
        if cache[row.id].duplicate then row.disabled=true; row.detail="Rename duplicate in Macros" end
    end
end
function H.availableMacros() return macros end
function H.macro(name)
    local m = cache[name]
    return m and not m.duplicate and m or nil
end

function H.actionLabel(a)
    if not a then return "Empty" end
    if a.kind=="spell" then return C_Spell.GetSpellName(a.id) or ("Spell "..a.id) end
    if a.kind=="item" then return C_Item.GetItemNameByID(a.id) or ("Item "..a.id) end
    return tostring(a.id)
end
function H.actionIcon(a)
    if a.kind=="spell" then local _, icon = H.spellAppearance(a.id); return icon end
    if a.kind=="item" then return C_Item.GetItemIconByID(a.id) or 134400 end
    local m=H.macro(a.id); return m and m.icon or 134400
end
local function secureValue(a)
    if not a then return end
    if a.kind=="spell" then return H.spellDispatch(a.id) end
    if a.kind=="item" then return "item","item","item:"..a.id end
    if a.kind=="macro" and H.macro(a.id) then return "macro","macro",a.id end
end
function H.setAction(button,prefix,a,suffix)
    suffix=suffix or "1"
    local kind,attribute,value = secureValue(a)
    local values=button.handCasterActions
    if not values then values={}; button.handCasterActions=values end
    local old=values[prefix..suffix]
    if old and old.kind==kind and old.value==value then return end
    if old and old.attribute and old.attribute~=attribute then button:SetAttribute(prefix..old.attribute..suffix,nil) end
    button:SetAttribute(prefix.."type"..suffix,kind or "")
    if attribute then button:SetAttribute(prefix..attribute..suffix,value) end
    values[prefix..suffix]={kind=kind,attribute=attribute,value=value}
end
-- Virtual button suffixes let Blizzard dispatch the complete action (including
-- a native stance-button click). The secure wrapper chooses a preloaded suffix
-- on the physical click, including combat, without rewriting any bindings.
local castHeader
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
    local rule=self:GetAttribute("hc-stance-rule")
    if rule then
        local name=SecureCmdOptionParse(rule)
        if name and name~="" then button=name end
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
function H.setStanceActions(button,stances,dynamic)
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
                conditions[#conditions+1]="["..(dynamic and "nomod," or "").."form:"..slot.."] "..name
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
function H.rebind(layout,inputs,records,enabled)
    H.bindingOwner = H.bindingOwner or CreateFrame("Frame",nil,UIParent)
    ClearOverrideBindings(H.bindingOwner)
    H.boundCount = 0
    if not enabled then return end
    local empty = target(0)
    H.setAction(empty,"*",nil)
    local active = 0
    for _,binding in ipairs(H.bindingPlan(layout,inputs,records)) do
        local b = empty
        if binding.move then
            SetOverrideBinding(H.bindingOwner,false,binding.key,binding.move)
        else
            local input=inputs[binding.id]
            local wheel=input=="MOUSEWHEELUP" or input=="MOUSEWHEELDOWN"
            if binding.action or binding.stances or wheel then
                active = active + 1
                b = target(active)
                b.wheelKey=wheel and binding.id or nil
                b.wheelLayer=binding.layer
                H.setAction(b,"*",binding.action)
                H.setStanceActions(b,binding.stances,false)
            end
            SetOverrideBindingClick(H.bindingOwner,false,binding.key,b:GetName(),"LeftButton")
        end
        H.boundCount = H.boundCount + 1
    end
end

local function spellPresentation(tile, assignedID)
    local id, icon, active = H.spellAppearance(assignedID)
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
    local usable = C_Spell.IsSpellUsable(id)
    local inRange = C_Spell.IsSpellInRange(id,"target")
    if public(inRange) and inRange == false then tile.icon:SetVertexColor(1,0.42,0.38)
    elseif public(usable) and usable == false then tile.icon:SetDesaturated(true) end
end
local function itemPresentation(tile,id)
    tile.icon:SetTexture(C_Item.GetItemIconByID(id) or 134400)
    local count = C_Item.GetItemCount(id,false,true)
    if not public(count) or count ~= 1 then tile.count:SetText(count) end
    local start,duration = C_Item.GetItemCooldown(id)
    if public(start) and public(duration) then tile.cd:SetCooldown(start,duration) end
    local usable = C_Item.IsUsableItem(id)
    if public(usable) and usable == false then tile.icon:SetDesaturated(true) end
end
function H.updateCurrentSpell(tile)
    local current=false
    if tile.displaySpellID then current=C_Spell.IsCurrentSpell(tile.displaySpellID) end
    tile.currentSpellBorder:SetAlphaFromBoolean(current)
end

function H.paintAction(tile,a)
    tile.displaySpellID=nil
    tile.activeGlow:SetAlpha(0)
    tile.icon:SetTexture(nil)
    tile.icon:SetVertexColor(1,1,1)
    tile.icon:SetDesaturated(false)
    tile.count:SetText("")
    tile.cd:Clear()
    tile.recharge:Clear()
    local kind=a and a.kind
    if kind=="spell" then spellPresentation(tile,a.id)
    elseif kind=="item" then itemPresentation(tile,a.id)
    elseif kind=="macro" then
        local m = H.macro(a.id)
        if m then
            local spell = GetMacroSpell and GetMacroSpell(m.index)
            if public(spell) and spell then spellPresentation(tile,spell)
            elseif GetMacroItem then
                local _,link=GetMacroItem(m.index)
                local id=link and C_Item.GetItemIDForItemInfo(link)
                if id then itemPresentation(tile,id) end
            end
            tile.icon:SetTexture(m.icon or 134400)
        else tile.icon:SetTexture(134400); tile.icon:SetDesaturated(true) end
    end
    H.updateCurrentSpell(tile)
end
