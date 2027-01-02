-- Exercise the actual settings, saved picks, native event adapter and peel clock.
local env=dofile("tests/runtime.lua")
local H={}
local rest,away,taxi,spec,area=false,false,false,1,false
function IsResting() return rest end
function UnitIsAFK() return away end
function UnitOnTaxi() return taxi end
function IsInInstance() return area~=false,area or "none" end
PlayerUtil={GetCurrentSpecID=function() return spec end}
GetLocale=function() return arg[1] or "enUS" end
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local ui,event,advance=H.ui,env.event,env.advanceTimers
ChocolateBarsDB={layout="left",theme="random",favoriteFlavors={mint=true,ruby=true}}
event("ADDON_LOADED","chocolatebars")
event("PLAYER_LOGIN")
local db,g=H.db,H.viewSettings("left")
local second=H.addWidget("left")
H.toggleWidgetLayer(g,second,2)
assert(H.apply())
local function view(w)
    for v in pairs(H.editMode.handles) do if v.root:IsShown() and v.settings==w then return v end end
end
local base,shift=view(g.widgets[1]),view(second)
local pos=H.viewPosition(shift)
pos.dockTo,pos.dockSide=base.settings.id,1
H.positionBars()
local first=ui.palette
event("PLAYER_ENTERING_WORLD",true,false)
H.finishWrapperPeels()
H.openGlobalSettings()
local E=H.editor
local panel=E.rerolls
local function click(b)
    assert(b:IsVisible() and b:IsEnabled())
    b.scripts.OnClick(b,"LeftButton")
end
local function toggle(key)
    if not E.popup or not E.popup:IsVisible() then click(panel.triggers) end
    for i,c in ipairs(H.rerollChoices) do
        if c[1]==key then
            local row=E.menuRows[i]
            assert(row.caption:GetText()==c[2] and row.selected==db.rerollTriggers[key])
            click(row)
            assert(E.popup:IsVisible() and row.selected==db.rerollTriggers[key])
            return
        end
    end
    error(key)
end
local function minutes(n)
    panel.minutes.scripts.OnValueChanged(panel.minutes,n)
    assert(db.rerollMinutes==n)
end
local scope=H.runtime.features.FlavorRerolls
assert(panel:IsVisible() and panel.triggers.caption:GetText()==H.F("{1} selected",5))
assert(db.rerollMinutes==15 and not scope:Pending("timer"))
for _,c in ipairs(H.rerollChoices) do assert(db.rerollTriggers[c[1]]==(c[3]==true)) end
advance(899)
event("PLAYER_LEVEL_UP",20)
advance(1)
assert(ui.palette==first and not scope:Pending("roll"))
local live=H.live
for i=1,100 do event("PLAYER_LEVEL_UP",21) end
assert(scope:Pending("roll"))
advance(.3)
assert(ui.palette~=first and H.live==live and not H.pending)
assert(base.peeling and base.peeling.run==shift.peeling.run and base.peeling.run==E.previewArt.peeling.run)
assert(E.flavorRow.choice.caption:GetText()==ui.flavorName("random"))
assert(ui.paletteFor(shift.deck)==ui.palette and ui.paletteFor(base.deck)==ui.palette)
H.finishWrapperPeels()
local function check(change,seconds)
    local old=first
    advance(seconds or .5)
    first=ui.palette
    assert((first~=old)==change,"unexpected roll at "..GetTime())
    H.finishWrapperPeels()
end
first=ui.palette
H.rerollFlavor("random")
check(true)
event("PLAYER_LEVEL_UP",22)
check(false)
minutes(0)
-- A canceled checkmark retires a queued roll even when another reason remains enabled.
event("PLAYER_LEVEL_UP",23)
toggle("level"); assert(not scope:Pending("roll"))
toggle("level");click(E.popup);check(false)
rest=true;event("PLAYER_UPDATE_RESTING");check(true)
event("PLAYER_UPDATE_RESTING");check(false)
rest=false;event("PLAYER_UPDATE_RESTING");check(false)
away=true;event("PLAYER_FLAGS_CHANGED","player");check(false)
away=false;event("PLAYER_FLAGS_CHANGED","target");check(false)
event("PLAYER_FLAGS_CHANGED","player");check(true)
area="party";event("PLAYER_ENTERING_WORLD");check(true)
event("PLAYER_ENTERING_WORLD");check(false)
area=false;event("PLAYER_ENTERING_WORLD");check(false)
toggle("leave")
area="raid";event("PLAYER_ENTERING_WORLD");check(true)
area=false;event("PLAYER_ENTERING_WORLD");check(true)
area="arena";event("PLAYER_ENTERING_WORLD");check(false)
toggle("flight")
assert(H.flavorCast(345393,db.rerollTriggers)==nil)
event("PLAYER_CONTROL_LOST");event("PLAYER_CONTROL_GAINED");check(false)
taxi=true;event("PLAYER_CONTROL_LOST");check(false)
taxi=false;event("PLAYER_CONTROL_GAINED");check(true)
toggle("spec")
event("PLAYER_SPECIALIZATION_CHANGED","player");check(false)
spec=2;event("ACTIVE_PLAYER_SPECIALIZATION_CHANGED");event("PLAYER_SPECIALIZATION_CHANGED","player");check(true)
toggle("hearth")
assert(H.flavorCast(345393,db.rerollTriggers)=="hearth")
event("UNIT_SPELLCAST_SUCCEEDED","player","cast",8690)
event("LOADING_SCREEN_ENABLED");event("PLAYER_LEAVING_WORLD");check(false,3)
event("PLAYER_ENTERING_WORLD");check(false)
event("LOADING_SCREEN_DISABLED");check(true)
toggle("food")
local secret=C_Item.GetItemCount(0)
event("UNIT_AURA","player",{addedAuras={{name=secret,spellId=secret}}})
event("UNIT_AURA","player",{addedAuras={{name="Well Fed",spellId=104280}}})
event("UNIT_AURA","target",{addedAuras={{name="Food",spellId=433}}})
assert(not H.flavorCast(secret,db.rerollTriggers))
check(false)
event("UNIT_AURA","player",{addedAuras={{name=C_Spell.GetSpellName(433),spellId=104934}}})
event("UNIT_SPELLCAST_SUCCEEDED","player","cast",433);check(true)
-- A pending change cannot slip through lockdown or overwrite a manual roll.
event("PLAYER_LEVEL_UP",23)
env.combat=true;event("PLAYER_REGEN_DISABLED");check(false)
event("PLAYER_LEVEL_UP",24);check(false)
env.combat=false;event("PLAYER_REGEN_ENABLED");check(true)
env.combat=true;event("PLAYER_LEVEL_UP",25)
env.combat=false;H.rerollFlavor("random");first=ui.palette
event("PLAYER_REGEN_ENABLED");check(false)
toggle("hour");assert(scope:Pending("timer"))
toggle("halfHour");assert(not db.rerollTriggers.hour and db.rerollTriggers.halfHour)
check(false,1798);check(false,3);check(true)
assert(scope:Pending("timer"))
minutes(45)
check(false,1801);check(false,900);check(true)
toggle("halfHour");assert(not scope:Pending("timer"))
click(E.popup)
-- Independent pools, including layer-only choices, preserve the saved style graph.
minutes(0)
H.setFlavor(second,nil,"randomFavorite")
local favorite=ui.paletteFor(shift.deck)
event("PLAYER_LEVEL_UP",26);check(true)
assert(ui.paletteFor(shift.deck)~=favorite and db.favoriteFlavors[ui.paletteFor(shift.deck).id])
assert(db.theme=="random" and second.theme=="randomFavorite" and not g.theme)
H.selectTheme("dark");first=ui.palette
H.refreshEditor()
assert(panel:IsVisible())
favorite=ui.paletteFor(shift.deck)
event("PLAYER_LEVEL_UP",27);check(false)
assert(ui.paletteFor(shift.deck)~=favorite)
H.setFlavor(second,nil,nil)
H.refreshEditor()
assert(not panel:IsVisible() and not scope:Pending("timer"))
H.selectLayerTheme(3,"random");H.refreshEditor()
assert(panel:IsVisible())
local prev=ui.flavorPalette("random")
event("PLAYER_LEVEL_UP",28);check(false)
assert(prev~=ui.flavorPalette("random") and g.flavors[3]=="random")
H.selectLayerTheme(3,nil)
H.selectTheme("randomFavorite")
first=ui.palette
event("PLAYER_LEVEL_UP",29);check(true)
assert(H.sharedFlavor()=="randomFavorite" and db.theme==first.id and db.lastRandomFavorite==first.id)
H.toggleFlavorFavorite(first.id=="mint" and "ruby" or "mint")
assert(not next(env.events.PLAYER_LEVEL_UP))
H.toggleFlavorFavorite(first.id=="mint" and "ruby" or "mint")
H.refreshEditor()
-- Manual only survives a reload, including both persisted session picks.
for _,choice in ipairs(H.rerollChoices) do
    if db.rerollTriggers[choice[1]] then toggle(choice[1]) end
end
assert(not panel.minutes:IsEnabled() and panel.triggers.caption:GetText()==H.L("Manual only"))
click(E.popup)
local normal=ui.flavorPalette("random")
local invalid={rerollTriggers={login=false,rest=1,hour=true,halfHour=true},rerollMinutes=0/0}
H.loadRerollSettings(invalid)
assert(invalid.rerollMinutes==15 and invalid.rerollTriggers.hour and not invalid.rerollTriggers.halfHour)
assert(not invalid.rerollTriggers.login and invalid.rerollTriggers.rest)
assert(H.openDB(CopyTable(db),CopyTable(H.char)) and H.apply())
assert(first==ui.palette and ui.flavorPalette("random")==normal)
db=H.db
H.refreshEditor()
toggle("hour");toggle("level");click(E.popup)
assert(scope:Pending("timer"))
env.combat=true
advance(3601);check(false)
env.combat=false;event("PLAYER_REGEN_ENABLED");check(true)
event("PLAYER_LEVEL_UP",30)
H.setPreference("enabled",false);H.changed()
assert(not scope:Pending("timer") and not scope:Pending("roll"))
check(false,4000)
H.setPreference("enabled",true);H.changed()
assert(scope:Pending("timer"))
-- A reused controller must not replay a request against a new account snapshot.
event("PLAYER_LEVEL_UP",31)
assert(scope:Pending("roll"))
local replacement=CopyTable(db)
assert(H.openDB(replacement,CopyTable(H.char)) and H.apply())
assert(not scope:Pending("roll") and scope:Pending("timer"))
first=ui.palette
check(false)
-- A second private runtime gets its own pool, event subscriptions and deadline.
local other={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",other) end
end
assert(other.openDB({layout="left",theme="random",rerollMinutes=0},{}))
other.startRuntime()
other.hasLoggedIn=true
other.publishActive(true)
other.flavorRerolls.sync()
local initial=other.ui.palette
rest=true;event("PLAYER_UPDATE_RESTING");check(false)
assert(other.ui.palette~=initial)
rest=false;event("PLAYER_UPDATE_RESTING")
rest=true;event("PLAYER_UPDATE_RESTING")
assert(other.runtime.features.FlavorRerolls:Pending("roll"))
other.stopRuntime()
initial=other.ui.palette
check(false)
assert(other.ui.palette==initial and scope:Pending("timer"))
event("PLAYER_LOGOUT")
assert(not H.flavorRerolls and not next(scope.jobs) and not next(env.events.PLAYER_LEVEL_UP))
check(false,4000)
print("Verified flavor triggers, defaults, event bursts, timers, snapped reveals, cooldown, combat, saved picks and cleanup.")
