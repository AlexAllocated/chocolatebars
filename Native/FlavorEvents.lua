-- Optional client capabilities. Only observe the player's own transitions.
local _,H=...
local public=H.LibChev.CanAccess
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...)
    if ok and public(value) then return value end
end

-- Some clients return nil for a false flag. An unavailable or restricted
-- query is unknown and cannot produce a transition.
local function flag(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...)
    if ok and public(value) then return not not value end
end

local function instance()
    if type(IsInInstance)~="function" then return end
    local ok,inside,kind=pcall(IsInInstance)
    if not ok or not public(inside) or not public(kind) then return end
    if not inside or kind~="party" and kind~="raid" then return false end
    if type(GetInstanceInfo)=="function" then
        local success,_,_,_,_,_,_,_,id=pcall(GetInstanceInfo)
        if success and public(id) and type(id)=="number" then return id end
    end
    return kind
end

H.flavorInputs={
    instance=instance,
    rest=function() return flag(IsResting) end,
    afk=function() return flag(UnitIsAFK,"player") end,
    flight=function() return flag(UnitOnTaxi,"player") end,
    spec=function() return read(H.currentSpecialization) end,
}

-- Successful casts only. Cosmetic stones have distinct localized names.
local hearth={}
for _,id in ipairs({8690,39937,94719,171253,222695,278244,278559,285362,285424,286331,
    298068,308742,326064,340200,342122,345393,363799,366945,367013,391042,401802,420418,
    422284,450410,463481,1220729,1240219,1261979}) do hearth[id]=true end

local function spellName(id)
    return read(C_Spell and C_Spell.GetSpellName or GetSpellInfo,id)
end
-- Different food ranks share these localized names. Exclude drinks and
-- the Well Fed buff, which appears later during the same meal.
local food,meal,refreshment
local function eating(id,name)
    if id==433 or id==192002 or id==167152 then return true end
    if not name then return false end
    food=food or spellName(433)
    meal=meal or spellName(192002)
    refreshment=refreshment or spellName(167152)
    return name==food or name==meal or name==refreshment
end
function H.flavorCast(id,options)
    if not public(id) or type(id)~="number" then return end
    if options.hearth and hearth[id] then return "hearth" end
    if options.food and not InCombatLockdown() and eating(id,spellName(id)) then return "food" end
end
local function readable(t)
    return public(t) and type(t)=="table" and (not canaccesstable or canaccesstable(t))
end
function H.newFoodAura(update)
    if InCombatLockdown() or not readable(update) then return end
    local added=update.addedAuras
    if not readable(added) then return end
    for _,aura in ipairs(added) do
        if readable(aura) and public(aura.name) and public(aura.spellId)
            and eating(aura.spellId,aura.name) then return true end
    end
end

function H.watchFlavorEvents(frame,options)
    frame:UnregisterAllEvents()
    if not options then return end
    local function watch(event,player)
        if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event) then return end
        if player and frame.RegisterUnitEvent then frame:RegisterUnitEvent(event,"player")
        else frame:RegisterEvent(event) end
    end
    watch("PLAYER_ENTERING_WORLD")
    watch("PLAYER_LEAVING_WORLD")
    watch("LOADING_SCREEN_ENABLED")
    watch("LOADING_SCREEN_DISABLED")
    watch("PLAYER_REGEN_ENABLED")
    if options.rest then watch("PLAYER_UPDATE_RESTING") end
    if options.afk then watch("PLAYER_FLAGS_CHANGED") end
    if options.level then watch("PLAYER_LEVEL_UP") end
    if options.flight then
        watch("PLAYER_CONTROL_LOST")
        watch("PLAYER_CONTROL_GAINED")
        watch("UNIT_FLAGS",true)
    end
    if options.spec then
        watch("PLAYER_SPECIALIZATION_CHANGED")
        watch("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
        watch("ACTIVE_TALENT_GROUP_CHANGED")
    end
    if options.hearth or options.food then watch("UNIT_SPELLCAST_SUCCEEDED",true) end
    if options.food then watch("UNIT_AURA",true) end
end
