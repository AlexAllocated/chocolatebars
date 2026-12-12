local env=dofile("tests/runtime.lua")
local H={}
for f in io.lines("chocolatebars.toc") do if f:match("%.lua$") then assert(loadfile(f))("chocolatebars",H) end end

local parent=CreateFrame("Frame",nil,UIParent)
local names={"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight","MultiBarRight","MultiBarLeft","MultiBar5","MultiBar6","MultiBar7"}
for _,name in ipairs(names) do CreateFrame("Frame",name,parent,"SecureActionButtonTemplate") end
function MainActionBar:DetachFromFrame() end
local exit=CreateFrame("Button","MainMenuBarVehicleLeaveButton",MainActionBar)
exit:SetPoint("BOTTOM",UIParent,"BOTTOM",35,80)
local exitPoint=exit.point
exit:Hide()
local extras={}
for _,name in ipairs({"OverrideActionBar","PossessActionBar","PetActionBar","StanceBar","ExtraAbilityContainer","MicroMenu"}) do
    extras[name]=CreateFrame("Frame",name,UIParent)
end
MultiBar7:Hide()
env.slots[1]={kind="spell",id=810}
local driver
local conditions={}
local function updateDriver()
    -- This rule is a list of alternative bracket groups followed by a fallback.
    local showWhen=assert(driver.rule:match("^(.+) show; hide$"))
    for condition in showWhen:gmatch("%[([^%]]+)%]") do
        if conditions[condition] then driver.frame:Show(); return end
    end
    driver.frame:Hide()
end
local function setBarState(active)
    conditions=active
    exit:SetShown(active.canexitvehicle or false)
    if driver then updateDriver() end
end
function RegisterStateDriver(holder,state,rule)
    assert(not env.combat and state=="visibility")
    driver={frame=holder,rule=rule}
    updateDriver()
end
function UnregisterStateDriver(holder,state)
    assert(not env.combat and driver.frame==holder and state=="visibility")
    driver=nil
end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.db.blizzardBarMode=="all" and env.slots[1].id==810)
for _,name in ipairs(names) do assert(not _G[name]:IsVisible(),name) end
for name,frame in pairs(extras) do assert(frame:IsVisible() and frame:GetParent()==UIParent,name) end
MultiBarBottomLeft:Show(); assert(not MultiBarBottomLeft:IsVisible())
-- Taxis provide a landing button while the main bar still contains player spells.
setBarState({canexitvehicle=true})
assert(not MainActionBar:IsVisible(),"boarding a flight path revealed Action Bar 1")
assert(exit:IsVisible() and exit.point==exitPoint,"native landing control must keep its Edit Mode anchor")
setBarState({})
assert(not MainActionBar:IsVisible() and not exit:IsVisible(),"landing should hide the exit button")

-- Actual replacement pages can appear and disappear during combat.
env.combat=true
for _,condition in ipairs({"vehicleui","overridebar","possessbar","shapeshift","bonusbar:5"}) do
    setBarState({[condition]=true,canexitvehicle=true})
    assert(MainActionBar:IsVisible() and exit:IsVisible(),condition)
    assert(not MultiBarBottomLeft:IsVisible())
    setBarState({canexitvehicle=true})
    assert(not MainActionBar:IsVisible() and exit:IsVisible(),condition.." ended")
end
H.db.enabled=false; H.changed(); assert(H.pending and driver)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not driver and not MultiBar7:IsVisible())
assert(exit:GetParent()==MainActionBar and exit:IsVisible() and exit.point==exitPoint)
for _,name in ipairs(names) do assert(_G[name]:GetParent()==parent,name) end

-- The General setting can restore the bars without disabling assigned keys.
H.db.enabled=true; H.db.layout="ansi"; assert(H.put("F",1,{kind="spell",id=810})); assert(H.apply())
local binding=env.overrides.F.target
H.openEditor("F",1); H.editor.globalTab.scripts.OnClick(); H.editor.sectionButtons.actions.scripts.OnClick()
assert(H.editor.nativeBars:IsVisible())
local function choose(mode)
    local editor=H.editor
    editor.nativeBars.scripts.OnClick(editor.nativeBars)
    for _,row in ipairs(editor.menuRows) do
        if row:IsVisible() and row.caption:GetText()==mode then
            row.scripts.OnClick(row)
            assert(editor.nativeBars.caption:GetText()==mode)
            return
        end
    end
    error("Missing Blizzard bar mode "..mode)
end
choose("Hide main bar")
assert(not MainActionBar:IsVisible() and driver and exit:IsVisible())
for i=2,#names-1 do assert(_G[names[i]]:IsVisible() and _G[names[i]]:GetParent()==parent) end
assert(not MultiBar7:IsVisible() and MultiBar7:GetParent()==parent)
setBarState({vehicleui=true}); assert(MainActionBar:IsVisible())
setBarState({canexitvehicle=true}); assert(not MainActionBar:IsVisible() and exit:IsVisible())
choose("Show all bars")
assert(MainActionBar:IsVisible() and not MultiBar7:IsVisible() and not driver and env.overrides.F.target==binding)
assert(exit:GetParent()==MainActionBar and exit:IsVisible())
choose("Hide all bars"); assert(not MainActionBar:IsVisible() and exit:IsVisible() and driver)
setBarState({})

-- A Blizzard attachment controls the bar until it detaches. Later-loaded bars
-- inherit the current policy. Disabling restores their own current shown state.
MainActionBar:SetParent(parent); MainActionBar.attachedFrame=parent; assert(H.apply())
assert(MainActionBar:IsVisible())
MainActionBar.attachedFrame=nil; env.hooks.DetachFromFrame(); assert(not MainActionBar:IsVisible())
MultiBar7=CreateFrame("Frame","MultiBar7",parent)
env.event("ADDON_LOADED","Blizzard_ActionBar"); assert(not MultiBar7:IsVisible())
H.db.enabled=false; assert(H.apply()); assert(MultiBar7:IsVisible() and not driver)
for _,old in ipairs({true,false}) do
    local migrated=assert(H.openDB({hideBlizzardBars=old},{}))
    assert(migrated.blizzardBarMode==(old and "all" or "show") and migrated.hideBlizzardBars==nil)
end
assert(H.openDB({blizzardBarMode="main"},{}).blizzardBarMode=="main")
print("Passed flight path and vehicle transitions, exit button restoration, default bar replacement, late load and combat deferral.")
