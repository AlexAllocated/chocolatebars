local env=dofile("tests/runtime.lua")
local H={}
for f in io.lines("HandCaster.toc") do if f:match("%.lua$") then assert(loadfile(f))("HandCaster",H) end end

local parent=CreateFrame("Frame",nil,UIParent)
local names={"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight","MultiBarRight","MultiBarLeft","MultiBar5","MultiBar6","MultiBar7"}
for _,name in ipairs(names) do CreateFrame("Frame",name,parent,"SecureActionButtonTemplate") end
function MainActionBar:DetachFromFrame() end
local exit=CreateFrame("Button",nil,MainActionBar)
local extras={}
for _,name in ipairs({"OverrideActionBar","PossessActionBar","PetActionBar","StanceBar","ExtraAbilityContainer","MicroMenu"}) do
    extras[name]=CreateFrame("Frame",name,UIParent)
end
MultiBar7:Hide()
env.slots[1]={kind="spell",id=810}
local driver
function RegisterStateDriver(holder,state,rule)
    assert(not env.combat and state=="visibility")
    driver={frame=holder,rule=rule}
    holder:Hide()
end
function UnregisterStateDriver(holder,state)
    assert(not env.combat and driver.frame==holder and state=="visibility")
    driver=nil
end
env.event("ADDON_LOADED","HandCaster"); env.event("PLAYER_LOGIN")
assert(H.db.hideBlizzardBars and env.slots[1].id==810)
for _,name in ipairs(names) do assert(not _G[name]:IsVisible(),name) end
for name,frame in pairs(extras) do assert(frame:IsVisible() and frame:GetParent()==UIParent,name) end
MultiBarBottomLeft:Show(); assert(not MultiBarBottomLeft:IsVisible())
for _,condition in ipairs({"vehicleui","canexitvehicle","overridebar","possessbar","shapeshift","bonusbar:5"}) do
    assert(driver.rule:find("["..condition.."]",1,true))
end
-- The client's secure visibility driver may show the main bar in combat.
env.combat=true; driver.frame:Show(); assert(MainActionBar:IsVisible() and exit:IsVisible())
assert(not MultiBarBottomLeft:IsVisible())
H.db.enabled=false; H.changed(); assert(H.pending and driver)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not driver and not MultiBar7:IsVisible())
for _,name in ipairs(names) do assert(_G[name]:GetParent()==parent,name) end

-- The Appearance button can restore the bars without disabling assigned keys.
H.db.enabled=true; H.db.layout="ansi"; assert(H.put("F",1,{kind="spell",id=810})); assert(H.apply())
local binding=env.overrides.F.target
H.openEditor("F",1); H.editor.appearanceTab.scripts.OnClick()
H.editor.nativeBars.scripts.OnClick()
assert(MainActionBar:IsVisible() and not MultiBar7:IsVisible() and not driver and env.overrides.F.target==binding)
assert(H.editor.nativeBars.caption:GetText()=="Hide Blizzard bars")
H.editor.nativeBars.scripts.OnClick(); assert(not MainActionBar:IsVisible() and driver)

-- A Blizzard attachment controls the bar until it detaches. Later-loaded bars
-- inherit the current policy. Disabling restores their own current shown state.
MainActionBar:SetParent(parent); MainActionBar.attachedFrame=parent; assert(H.apply())
assert(MainActionBar:IsVisible())
MainActionBar.attachedFrame=nil; env.hooks.DetachFromFrame(); assert(not MainActionBar:IsVisible())
MultiBar7=CreateFrame("Frame","MultiBar7",parent)
env.event("ADDON_LOADED","Blizzard_ActionBar"); assert(not MultiBar7:IsVisible())
H.db.enabled=false; assert(H.apply()); assert(MultiBar7:IsVisible() and not driver)
print("Passed default bar replacement, native state restoration, special actions, late load and combat deferral.")
