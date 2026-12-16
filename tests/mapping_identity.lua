local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local macros={[1]="Burst",[139]="Burst"}
function GetMacroInfo(i) return macros[i],1000+i end
function EditMacro(i,name)
    macros[i]=name
    env.hooks.EditMacro(i,name)
    env.event("UPDATE_MACROS")
end
function PickupMacro(index) env.cursor={"macro",index} end
C_ActionBar.GetActionTexture=function(slot) return slot+100 end
C_ActionBar.GetActionText=function(slot) return env.slots[slot] and env.slots[slot].name end
local confirm
StaticPopupDialogs={}
function StaticPopup_Show(dialog,prompt,_,data)
    assert(prompt:find("61") and prompt:find("G"))
    confirm=function() StaticPopupDialogs[dialog].OnAccept(nil,data) end
    return {}
end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; env.widgetLayout(H,false); assert(H.apply())
local function target(key) return env.overrides[key].target.attrs end
assert(not H.macro("Burst"))
env.cursor={"macro",1}; assert(H.receiveCursor("F",1)); assert(target("F")["*macro1"]==1)
env.cursor={"macro",139}; assert(H.receiveCursor("F",1)); assert(target("F")["*macro1"]==139)
assert(H.displacedAbility(H.cursorPayload()).scope=="account")
assert(H.receiveCursor("K",1) and target("K")["*macro1"]==1)
H.char.scopes={second={keyboard={F={stances={[42]={kind="macro",scope="character",id="Burst"}}}}}}
EditMacro(139,"Heal")
assert(H.record("F")[1].id=="Heal" and target("F")["*macro1"]=="Heal")
assert(H.char.scopes.second.keyboard.F.stances[42].id=="Heal")
assert(H.record("K")[1].id=="Burst" and target("K")["*macro1"]=="Burst")
macros[139]="Unrelated"; env.event("UPDATE_MACROS")
assert(target("F")["*type1"]=="")
env.slots[61]={kind="unknown",id=88}
PickupAction(61)
assert(H.receiveCursor("G",1)); assert(env.slots[61].id==88 and not GetCursorInfo() and not H.record("G")[1])
env.slots[61].id=87; confirm(); assert(not H.record("G")[1])
PickupAction(61); assert(H.receiveCursor("G",1)); confirm()
assert(H.record("G")[1].kind=="slot" and target("G")["*action1"]==61 and env.slots[61].id==87)
local g=H.hudAnchor("G",1)
assert(g.nativeSlot==61 and g.icon.tex==161)
env.slots[61]={kind="spell",id=812}; env.event("ACTIONBAR_SLOT_CHANGED",61)
assert(g.displaySpellID==812 and target("G")["*action1"]==61)
H.startAbilityDrag(g); assert(H.dropAbilityOn(H.hudAnchor("H",1)))
assert(target("H")["*action1"]==61 and env.slots[61].id==812 and not H.record("G")[1])
env.cursor={"action",61}; assert(not H.receiveCursor("G",1)); assert(not H.record("G")[1])
print("Verified scoped macro identity, confirmed rename, substitution safety and opt-in live slot links.")
