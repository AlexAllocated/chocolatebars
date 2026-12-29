local _,H=...
local bars={"MultiBarBottomLeft","MultiBarBottomRight","MultiBarRight","MultiBarLeft","MultiBar5","MultiBar6","MultiBar7"}
-- Only commands which address an actual player action slot can be mirrored.
-- Pet orders, stance selectors and paging commands have separate game semantics.
local slotRoutes={}
local function addSlot(name,index,parent,command,paged)
    local route={name=name,index=index,parent=parent,paged=paged}
    slotRoutes["CLICK "..name..":LeftButton"]=route
    if command then slotRoutes[command]=route end
end
for index=1,12 do
    local main="ActionButton"..index
    slotRoutes["ACTIONBUTTON"..index]={name=main,index=index,parent="MainActionBar",paged=true,main=true}
    addSlot(main,index,"MainActionBar",nil,true)
    addSlot("OverrideActionBarButton"..index,index,nil,nil,true)
    for bar,parent in ipairs(bars) do
        addSlot(parent.."Button"..index,index,parent,"MULTIACTIONBAR"..bar.."BUTTON"..index)
    end
end
addSlot("ExtraActionButton1",1,nil,"EXTRAACTIONBUTTON1")

local function routeButton(route)
    if route.main and GetActionButtonForID then return GetActionButtonForID(route.index) end
    local parent=route.parent and _G[route.parent]
    return _G[route.name] or (parent and parent.actionButtons and parent.actionButtons[route.index])
end
local function buttonSlot(button)
    if not button then return end
    local slot=button.CalculateAction and button:CalculateAction("LeftButton")
    if H.public(slot) and not slot then slot=button.action end
    if H.public(slot) and type(slot)=="number" and slot>0 then return slot end
end

function H.isNativeSlotBinding(command)
    return slotRoutes[command]~=nil
end

function H.slotRoute(command)
    local route=slotRoutes[command]
    if not route then return end
    local button=routeButton(route)
    return route,button,buttonSlot(button)
end

local slotActions={}
function H.displayCellAction(record,layer,stance)
    local action=H.cellAction(record,layer,stance)
    if action then return action end
    local _,_,slot=H.slotRoute(H.cellBinding(record,layer,stance))
    if slot then
        local occupied=C_ActionBar.HasAction(slot)
        if H.public(occupied) and occupied then
            if not slotActions[slot] then slotActions[slot]={kind="native",id=slot} end
            return slotActions[slot]
        end
    end
end

local owners={}
local special="[vehicleui][overridebar][possessbar][shapeshift][bonusbar:5] special; "
local numberKeys={["0"]=10,["-"]=11,["="]=12}
for n=1,9 do numberKeys[tostring(n)]=n end

function H.specialIndex(chord,choice)
    if choice~=nil then return choice or nil end
    -- A mapped ability still has its original main-bar binding underneath.
    -- Older releases removed it and kept just the vehicle slot number.
    if not chord then return end
    local token,layer=H.splitChord(chord)
    local command=H.nativeBindings[token] and H.nativeBindings[token][layer]
    local route=slotRoutes[command]
    if route and route.main then return route.index end
    local saved=not command and H.char.temporaryKeys and H.char.temporaryKeys[GetCurrentBindingSet()]
    return (saved and saved[chord]) or numberKeys[chord]
end

function H.isTemporaryPage()
    return SecureCmdOptionParse and SecureCmdOptionParse(special.."normal")=="special"
end

-- The wardrobe picks up outfit 0, but the cursor and action slots can
-- expose the spell used for its icon and tooltip instead.
function H.clearOutfitSpellID()
    local data=Constants and Constants.TransmogOutfitDataConsts
    local id=data and data.CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID
    if C_TransmogOutfitInfo and type(id)=="number" and id>0 then return id end
end

-- Index only present, fixed-page Blizzard buttons. Reuse an exact spell match
-- first. Only empty slots can become backing storage for a held spell.
local slots,bySpell={},{}
local heldSpells,linkedSlots={},{}
function H.nativeSpellID(slot)
    local kind,id,subtype=GetActionInfo(slot)
    if not H.public(kind) or kind~="spell" then return end
    if H.public(subtype) and subtype=="assistedcombat" then
        return C_AssistedCombat and C_AssistedCombat.GetActionSpell()
    end
    if H.public(id) then return id end
end
local function exact(slot,id)
    local spell=H.nativeSpellID(slot)
    return spell==id
end
local function collectSlots()
    wipe(slots); wipe(bySpell)
    for bar=#bars,1,-1 do
        local frame=_G[bars[bar]]
        for n=12,1,-1 do
            local b=frame and frame.actionButtons and frame.actionButtons[n]
            local slot=b and b.action
            if slot and slot>0 then
                local entry={slot=slot,command="MULTIACTIONBAR"..bar.."BUTTON"..n}
                slots[#slots+1]=entry
                local id=H.nativeSpellID(slot)
                if id then bySpell[id]=entry end
            end
        end
    end
end
local function collectHeld(action)
    if action and action.kind=="slot" then linkedSlots[action.id]=true; return end
    if not action or action.kind~="spell" then return end
    local id=action.id
    if not H.isAssistantSpell(id) and not GetCVarBool("ActionButtonUseKeyHeldSpell") and
        not (C_Spell.IsPressHoldReleaseSpell and C_Spell.IsPressHoldReleaseSpell(C_Spell.GetOverrideSpell(id) or id)) then return end
    if H.spellDispatch(id)=="spell" then heldSpells[id]=true end
end

local function removeOwnedSlot(slot)
    -- An empty cursor and a verified slot are prerequisites at every call site.
    -- Clients may put either a spell payload or an action payload on the cursor.
    H.managingSlots=true
    local ok=pcall(PickupAction,slot)
    H.managingSlots=false
    local kind=GetCursorInfo()
    if ok and kind and not C_ActionBar.HasAction(slot) then
        ClearCursor()
        return true
    end
    if ok and kind and C_ActionBar.HasAction(slot) then ClearCursor() end
end

function H.heldSlotOwnership()
    H.char.holdSlots=H.char.holdSlots or {}
    local scopes=H.char.holdSlots
    local scope=H.nativeSlotScope()
    scopes[scope]=scopes[scope] or {}
    return scopes[scope]
end

function H.prepareNativeSlots(plan,layout,records)
    wipe(heldSpells); wipe(linkedSlots)
    for _,b in ipairs(plan) do
        collectHeld(b.action)
        for _,action in pairs(b.stances or {}) do collectHeld(action) end
    end
    -- Click-only keys still need native execution for the single-button assistant.
    for _,key in ipairs(layout and layout.keys or {}) do
        local r=records[key.id]
        if r then
            for n=1,#H.layers do
                collectHeld(r[n])
                for _,a in pairs(H.stanceActions(r,n) or {}) do collectHeld(a) end
            end
        end
    end
    local owned=H.heldSlotOwnership()
    wipe(bySpell)
    H.awaitingCursor=false
    -- False reserves a slot a player emptied in a cross-bar move. Release
    -- that reservation when the player puts something there again.
    local needsSlots=next(heldSpells)
    for slot,id in pairs(owned) do
        if id then needsSlots=true
        elseif C_ActionBar.HasAction(slot) then owned[slot]=nil end
    end
    if not needsSlots then return end
    H.forEachSavedAction(function(action)
        if action.kind=="slot" then linkedSlots[action.id]=true end
    end)
    collectSlots()
    if GetCursorInfo() then H.awaitingCursor=true; return end
    for slot,id in pairs(owned) do
        if id then
            if linkedSlots[slot] or not exact(slot,id) then owned[slot]=nil
            elseif not heldSpells[id] and PickupAction then
                if removeOwnedSlot(slot) then owned[slot]=nil end
                if GetCursorInfo() then return end
            end
        end
    end
    for id in pairs(heldSpells) do
        if not bySpell[id] and C_Spell.PickupSpell and PlaceAction then
            for _,entry in ipairs(slots) do
                local click="CLICK "..slotRoutes[entry.command].name..":LeftButton"
                if not linkedSlots[entry.slot] and owned[entry.slot]~=false and not C_ActionBar.HasAction(entry.slot) and not GetBindingKey(entry.command) and not GetBindingKey(click) then
                    local picked=pcall(C_Spell.PickupSpell,id)
                    local kind,_,_,cursorID=GetCursorInfo()
                    if picked and kind=="spell" and (not cursorID or cursorID==id) and not C_ActionBar.HasAction(entry.slot) then
                        local placed=pcall(PlaceAction,entry.slot)
                        if placed and exact(entry.slot,id) then
                            owned[entry.slot]=id
                            bySpell[id]=entry
                        elseif placed and not GetCursorInfo() and C_ActionBar.HasAction(entry.slot) then
                            -- The pickup resolved to a different action. Undo only our
                            -- just-completed placement before another slot can be touched.
                            removeOwnedSlot(entry.slot)
                        end
                    end
                    if GetCursorInfo()=="spell" then ClearCursor() end
                    break
                end
            end
        end
    end
end
function H.heldSlotChanged(slot)
    if not next(heldSpells) then return false end
    for id in pairs(heldSpells) do
        local entry=bySpell[id]
        if not entry or ((not slot or slot==0 or slot==entry.slot) and not exact(entry.slot,id)) then return true end
    end
    return false
end
function H.nativeSpellSlot(id)
    local entry=heldSpells[id] and bySpell[id]
    return entry and entry.slot
end
function H.heldUnavailable(id)
    return heldSpells[id] and not bySpell[id]
end
local function heldCommand(a)
    local entry=a and a.kind=="spell" and heldSpells[a.id] and bySpell[a.id]
    return entry and entry.command
end

local change=[[
    self:ClearBindings()
    if not newstate then return end
    local command=self:GetAttribute("route-"..newstate)
    if command then self:SetBinding(true,self:GetAttribute("key"),command) end
]]
function H.clearNativeRoutes()
    for _,owner in pairs(owners) do
        if owner.used then
            UnregisterStateDriver(owner,"route")
            ClearOverrideBindings(owner)
            owner:SetAttribute("state-route",nil)
            owner.used=false
        end
    end
end
function H.routeKey(index,b)
    local temp=(b.action or b.stances) and H.specialIndex(b.temporaryKey or b.key,b.temporarySlot)
    local base=heldCommand(b.action) or b.baseCommand
    local forms={}
    for slot,id in pairs(H.stanceBySlot) do
        local variant=b.stances and b.stances[id]
        if variant~=nil then
            local command=variant and variant.kind=="binding" and variant.id or heldCommand(variant)
            forms[#forms+1]={slot=slot,command=command}
        end
    end
    if not RegisterStateDriver or (not temp and not base and #forms==0) then return end
    local owner=owners[index]
    if not owner then
        owner=CreateFrame("Frame",nil,UIParent,"SecureHandlerStateTemplate")
        owner:SetAttribute("_onstate-route",change)
        owners[index]=owner
    end
    owner.used=true
    owner:SetAttribute("key",b.key)
    owner:SetAttribute("route-special",temp and "ACTIONBUTTON"..temp)
    owner:SetAttribute("route-base",base)
    local rules={}
    if temp then rules[#rules+1]=special end
    for _,form in ipairs(forms) do
        owner:SetAttribute("route-form"..form.slot,form.command)
        rules[#rules+1]="[form:"..form.slot.."] form"..form.slot.."; "
    end
    RegisterStateDriver(owner,"route",table.concat(rules).."base")
end

function H.prepareBarReferences(header)
    if not header.SetFrameRef then return end
    if OverrideActionBar then header:SetFrameRef("overridebar",OverrideActionBar) end
    for n=1,12 do
        for _,prefix in ipairs({"ActionButton","OverrideActionBarButton"}) do
            local button=_G[prefix..n]
            if button then header:SetFrameRef(prefix..n,button) end
        end
    end
end
