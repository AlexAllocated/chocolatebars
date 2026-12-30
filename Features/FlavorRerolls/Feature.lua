local _,H=...
local L=H.L
-- Only the login choice is evaluated while loading saved variables. All
-- other triggers share a single cooldown, including both random pools.
H.rerollChoices={
    {"login",L("Login or reload"),true},
    {"rest",L("Enter a rested area"),true},
    {"enter",L("Enter a dungeon or raid"),true},
    {"leave",L("Leave a dungeon or raid")},
    {"level",L("Level up"),true},
    {"afk",L("Return from AFK"),true},
    {"hearth",L("Use a Hearthstone")},
    {"flight",L("Finish a flight path")},
    {"spec",L("Change specialization")},
    {"food",L("Eat food")},
    {"halfHour",L("Every 30 minutes"),false,"hour"},
    {"hour",L("Every 60 minutes"),false,"halfHour"},
}
function H.loadRerollSettings(account)
    local saved=type(account.rerollTriggers)=="table" and account.rerollTriggers or {}
    local triggers={}
    for _,choice in ipairs(H.rerollChoices) do
        local key=choice[1]
        triggers[key]=saved[key]==true or type(saved[key])~="boolean" and choice[3]==true
    end
    if triggers.hour then triggers.halfHour=false end
    account.rerollTriggers=triggers
    local minutes=account.rerollMinutes
    if type(minutes)~="number" or minutes~=minutes then minutes=15 end
    account.rerollMinutes=math.max(0,math.min(60,math.floor(minutes+.5)))
end

function H.hasSessionTriggers()
    for key,value in pairs(H.db.rerollTriggers) do
        if value and key~="login" then return true end
    end
    return false
end

-- Include hidden modifier layers but ignore unused device templates.
function H.randomFlavorPools()
    local shared=H.sharedFlavor()
    local all,marked=shared=="random",shared=="randomFavorite"
    local function check(owner)
        all=all or owner.theme=="random"
        marked=marked or owner.theme=="randomFavorite"
        if owner.flavors then
            for _,id in pairs(owner.flavors) do
                all=all or id=="random"
                marked=marked or id=="randomFavorite"
            end
        end
    end
    for _,id in ipairs(H.activeDevices()) do
        local group=H.db.views[id]
        if not group.disabled then
            check(group)
            for _,bar in ipairs(group.widgets) do check(bar) end
            if group.thumb then check(group.thumb) end
        end
    end
    return all,marked
end

local samples={rest="rest",afk="afk",flight="flight",spec="spec",instance="enter"}
local events={
    PLAYER_UPDATE_RESTING="rest",PLAYER_FLAGS_CHANGED="afk",
    PLAYER_CONTROL_LOST="flight",PLAYER_CONTROL_GAINED="flight",UNIT_FLAGS="flight",
    PLAYER_SPECIALIZATION_CHANGED="spec",ACTIVE_PLAYER_SPECIALIZATION_CHANGED="spec",ACTIVE_TALENT_GROUP_CHANGED="spec",
}

H.registerFeature({
    name = "FlavorRerolls", depends = { "Devices" },
    start = function(f)
        local frame=CreateFrame("Frame")
        local db,options,watching,world,loading
        local observed,pending={},{}
        local last,timerStart,period
        local function ready()
            return db==H.db and db.enabled and H.activeEnabled() and not db.appearanceWelcomePending
        end
        local function clear()
            wipe(pending)
            f:Cancel("roll")
        end
        local function rolled()
            clear()
            last=GetTime()
            timerStart=last
        end
        local schedule
        local function flush()
            if not watching or not ready() then clear(); return end
            if not world or loading or InCombatLockdown() then return end
            local due=next(pending)
            clear()
            if due and (not last or GetTime()>=last+db.rerollMinutes*60) then
                if H.rollSessionFlavors(H.randomFlavorPools()) then rolled() end
            end
            schedule()
        end
        local function wake(delay)
            if next(pending) and world and not loading and not InCombatLockdown() then
                f:At("roll",GetTime()+delay,flush)
            end
        end
        -- Only one delayed roll may be outstanding. Keep the reasons so
        -- disabling a trigger during combat also cancels its pending roll.
        local function request(key)
            if not key or not options[key] or not ready() then return end
            if last and GetTime()<last+db.rerollMinutes*60 then return end
            pending[key]=true
            -- Merge the zone, rest and cast events for a single arrival.
            wake(key=="hearth" and 1 or .2)
        end
        local function periodic()
            request(options.hour and "hour" or "halfHour")
        end
        schedule=function()
            local minutes=options.hour and 60 or options.halfHour and 30
            if not watching or not minutes then
                period=nil
                f:Cancel("timer")
                return
            end
            if period~=minutes then period,timerStart=minutes,GetTime() end
            local due=timerStart+minutes*60
            if last then due=math.max(due,last+db.rerollMinutes*60) end
            f:At("timer",due,periodic,true)
        end
        local function sample(key,baseline)
            local value=H.flavorInputs[key]()
            if value==nil then return end
            local old=observed[key]
            observed[key]=value
            if baseline or old==nil or old==value then return end
            if key=="instance" then
                if old then request("leave") end
                if value then request("enter") end
            elseif key=="spec" or key=="rest" and value or (key=="flight" or key=="afk") and not value then
                request(key)
            end
        end
        local function snapshot(baseline)
            for key,trigger in pairs(samples) do
                if options[trigger] or key=="instance" and options.leave then sample(key,baseline) end
            end
        end
        local function onEvent(_,event,unit,info,id)
            if event=="PLAYER_ENTERING_WORLD" then
                world=true
                snapshot(false)
                wake(.2)
            elseif event=="PLAYER_LEAVING_WORLD" then world=false
            elseif event=="LOADING_SCREEN_ENABLED" then loading=true
            elseif event=="LOADING_SCREEN_DISABLED" then loading=false; wake(.2)
            elseif event=="PLAYER_REGEN_ENABLED" then wake(.2)
            elseif world and not loading then
                if not H.LibChev.CanAccess(unit) then return end
                if event=="PLAYER_LEVEL_UP" then request("level")
                elseif event=="UNIT_SPELLCAST_SUCCEEDED" then
                    if unit=="player" then request(H.flavorCast(id,options)) end
                elseif event=="UNIT_AURA" then
                    if unit=="player" and H.newFoodAura(info) then request("food") end
                elseif events[event] then
                    if (event=="PLAYER_FLAGS_CHANGED" or event=="UNIT_FLAGS" or event=="PLAYER_SPECIALIZATION_CHANGED")
                        and unit~="player" then return end
                    sample(events[event])
                end
            end
        end
        local function sync()
            local changed=db~=H.db or options~=H.db.rerollTriggers
            if db~=H.db then
                clear()
                db=H.db
                period=nil
                last=db.rerollTriggers.login and GetTime() or nil
            end
            options=db.rerollTriggers
            local all,marked=H.randomFlavorPools()
            local active=ready() and (all or marked and H.ui.canRerollFavorite()) and H.hasSessionTriggers()
            if not changed and watching==active then return end
            watching=active
            for key in pairs(pending) do
                if not options[key] then pending[key]=nil end
            end
            if not active or not next(pending) then clear() end
            wipe(observed)
            world=H.hasLoggedIn
            loading=false
            if active and world then snapshot(true) end
            H.watchFlavorEvents(frame,active and options)
            schedule()
        end
        H.flavorRerolls={
            sync=sync,
            manual=function() rolled(); schedule() end,
            toggle=function(choice)
                local updated=CopyTable(H.db.rerollTriggers)
                local key=choice[1]
                updated[key]=not updated[key]
                if choice[4] and updated[key] then updated[choice[4]]=false end
                H.setPreference("rerollTriggers",updated)
            end,
        }
        frame:SetScript("OnEvent",onEvent)
        f:On("Devices","rerollTriggers",sync)
        f:On("Devices","rerollMinutes",schedule)
        f:On("Devices","appearanceWelcomePending",sync)
        f:Own(function()
            H.watchFlavorEvents(frame,nil)
            frame:SetScript("OnEvent",nil)
            H.flavorRerolls=nil
        end)
    end,
})
