-- Simulate a burst using the actual input handlers and frame pool.
local env=dofile("tests/runtime.lua")
local H={}
for path in io.lines("chocolatebars.toc") do
    if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
end
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
env.widgetLayout(H,false)
assert(H.apply())
local hud=H.runtime.features.HUD
assert(not hud:Pending("range"))
assert(H.put("F",1,{kind="spell",id=821}))
assert(H.apply() and hud:Pending("range"))
local updates,full,tasks={},0,{}
local action=H.refreshActionState
function H.refreshActionState(topic) updates[topic]=(updates[topic] or 0)+1; action(topic) end
local refresh=H.refreshHUD
function H.refreshHUD(...) full=full+1; return refresh(...) end
local after=C_Timer.After
function C_Timer.After(_,cb) tasks[#tasks+1]=cb end
for _=1,50 do
    env.event("SPELL_UPDATE_USABLE")
    env.event("SPELL_UPDATE_COOLDOWN")
end
assert(#tasks==1 and not next(updates))
tasks[1]()
assert(updates.cooldown==1 and updates.usability==1 and full==0)
assert(tonumber(H.performanceFacts()["HUD.merged"])>=98)
C_Timer.After=after
env.combat=true
H.setPreference("enabled",false)
H.changed()
assert(H.pending and H.activeEnabled() and H.live.enabled)
env.combat=false
env.event("PLAYER_REGEN_ENABLED")
assert(not H.activeEnabled() and not hud:Pending("range") and not next(env.overrides))
H.defer("Editor","late",1,function() error("stale callback") end)
env.event("PLAYER_LOGOUT")
assert(not H.runtime and not H.started)
env.advanceTimers(2)
assert(not next(hud.jobs))
print("Reactive HUD updates coalesce, respect combat and release range work and overrides.")
