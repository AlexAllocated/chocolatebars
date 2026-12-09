local _, H = ...
local targets = {}
local cache = {}
local function public(value)
    return not issecretvalue or not issecretvalue(value)
end
H.public = public

function H.reindexMacros()
    wipe(cache)
    local general, personal = GetNumMacros()
    local limit = (Constants and Constants.MacroConsts and Constants.MacroConsts.MAX_ACCOUNT_MACROS) or MAX_ACCOUNT_MACROS or 120
    local function add(i)
        local name, icon = GetMacroInfo(i)
        if name then
            if cache[name] then cache[name].duplicate = true
            else cache[name] = {index=i,icon=icon} end
        end
    end
    for i=1,general do add(i) end
    for i=1,personal do add(limit+i) end
end
function H.macro(name)
    local m = cache[name]
    return m and not m.duplicate and m or nil
end

function H.cursorAction()
    local kind,id,book,spellID = GetCursorInfo()
    if kind == "spell" then
        if not spellID and C_SpellBook and C_SpellBook.GetSpellBookItemInfo and type(id)=="number" then
            local bank = type(book)=="number" and book or (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player)
            if bank then
                local info = C_SpellBook.GetSpellBookItemInfo(id,bank)
                spellID = info and info.spellID
            end
        end
        if type(spellID)=="number" and spellID > 0 then return {kind="spell",id=spellID} end
    elseif kind == "item" and type(id)=="number" then return {kind="item",id=id}
    elseif kind == "macro" then
        local name = GetMacroInfo(id)
        if name and H.macro(name) then return {kind="macro",id=name} end
        return nil,"Give this macro a unique name first."
    end
    return nil,"Drag a spellbook spell, inventory item, or existing macro here."
end

function H.actionLabel(a)
    if not a then return "Empty" end
    if a.kind=="spell" then return C_Spell.GetSpellName(a.id) or ("Spell "..a.id) end
    if a.kind=="item" then return C_Item.GetItemNameByID(a.id) or ("Item "..a.id) end
    return tostring(a.id)
end
local function secureValue(a)
    if not a then return end
    if a.kind=="spell" then return "spell",a.id end
    if a.kind=="item" then return "item","item:"..a.id end
    if a.kind=="macro" and H.macro(a.id) then return "macro",a.id end
end
function H.setAction(button,prefix,a)
    local kind,value = secureValue(a)
    local values=button.handCasterActions
    if not values then values={}; button.handCasterActions=values end
    local old=values[prefix]
    if old and old.kind==kind and old.value==value then return end
    if old and old.kind and old.kind~=kind then button:SetAttribute(prefix..old.kind.."1",nil) end
    button:SetAttribute(prefix.."type1",kind or "")
    if kind then button:SetAttribute(prefix..kind.."1",value) end
    values[prefix]={kind=kind,value=value}
end
function H.initSecureButton(b)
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
            if binding.action then
                active = active + 1
                b = target(active)
                H.setAction(b,"*",binding.action)
            end
            SetOverrideBindingClick(H.bindingOwner,false,binding.key,b:GetName(),"LeftButton")
        end
        H.boundCount = H.boundCount + 1
    end
end

local function spellPresentation(tile, id)
    tile.icon:SetTexture(C_Spell.GetSpellTexture(id) or 134400)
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
function H.paintAction(tile,a)
    tile.icon:SetTexture(nil)
    tile.icon:SetVertexColor(1,1,1)
    tile.icon:SetDesaturated(false)
    tile.count:SetText("")
    tile.cd:Clear()
    tile.recharge:Clear()
    if not a then return end
    if a.kind=="spell" then spellPresentation(tile,a.id)
    elseif a.kind=="item" then itemPresentation(tile,a.id)
    elseif a.kind=="macro" then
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
end
