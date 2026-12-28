local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end

local spec,config,shared=101,200,false
PlayerUtil={GetCurrentSpecID=function() return spec end}
C_ClassTalents={GetLastSelectedSavedConfigID=function() return config end}
C_Traits={GetConfigInfo=function() return {usesSharedActionBars=shared} end}
local castingHeld=false
local originalCVar=GetCVarBool
function GetCVarBool(name)
    if name=="ActionButtonUseKeyHeldSpell" then return castingHeld end
    if name=="assistedCombatHighlight" then return true end
    return originalCVar(name)
end
local frames=getmetatable(UIParent).__index
local methods={}
local frameMeta=getmetatable(UIParent)
frameMeta.__index=function(f,k) return methods[k] or frames(f,k) end
function methods:SetFrameRef(k,v) self.refs=self.refs or {}; self.refs[k]=v end
function methods:GetFrameRef(k) return self.refs and self.refs[k] end
function methods:Execute(code) assert(code=="openPanel=nil"); self.testOpen=nil end
Enum.StatusBarInterpolation={Immediate=0}
Enum.StatusBarTimerDirection={RemainingTime=1,ElapsedTime=0}
local channelDuration={}
UnitChannelDuration=function() return channelDuration end
function methods:SetTimerDuration(duration,_,direction)
    assert(type(duration)=="table"); self.timer=duration; self.direction=direction
end
local routes={}
function RegisterStateDriver(owner,state,rule)
    if state=="route" then routes[owner]={rule=rule,run=assert(loadstring("return function(self,newstate) "..owner.attrs["_onstate-route"].." end"))()} end
end
function UnregisterStateDriver(owner,state) if state=="route" then routes[owner]=nil end end
local function route(key,state,expect)
    for owner,r in pairs(routes) do
        if owner.attrs.key==key then
            local command
            local handle={GetAttribute=function(_,k) return owner.attrs[k] end,ClearBindings=function() command=nil end,
                SetBinding=function(_,priority,chord,action) assert(priority and chord==key); command=action end}
            r.run(handle,state)
            assert(command==expect,tostring(command).." != "..tostring(expect))
            return r.rule
        end
    end
    error("Missing route for "..key)
end
local native=CreateFrame("Frame","MultiBar7",UIParent)
native.actionButtons={}
for n=1,2 do
    local b=CreateFrame("Button",nil,native); b.action=168+n; native.actionButtons[n]=b
end
local sentinel={kind="item",id=123}
env.slots[169]=sentinel
C_Spell.PickupSpell=function(id) assert(not env.combat and not env.cursor); env.cursor={"spell",1,0,id} end
function PlaceAction(slot)
    assert(not env.combat and not env.slots[slot]); env.slots[slot]={kind="spell",id=env.cursor[4]}; ClearCursor()
end
function PickupAction(slot)
    assert(not env.combat and not env.cursor)
    env.cursor={"spell",1,0,env.slots[slot].id}; env.slots[slot]=nil
end
C_Spell.IsPressHoldReleaseSpell=function(id) return id==42 end
C_Spell.GetSpellLossOfControlCooldownInfo=function(id) return {isActive=id==42,shouldReplaceNormalCooldown=id==42} end
local lock={}
C_Spell.GetSpellLossOfControlCooldownDuration=function() return lock end
C_SpellActivationOverlay={IsSpellOverlayed=function(id) return id==42 end}
C_AssistedCombat={GetActionSpell=function() return 777 end,GetNextCastSpell=function() return 42 end}
C_Spell.IsAutoAttackSpell=function() return false end
C_Spell.IsAutoRepeatSpell=function(id) return id==42 end
C_Spell.IsCurrentSpell=function() return false end
local far=false
C_Spell.IsSpellUsable=function() return false,true end
C_Spell.IsSpellInRange=function() return not far end

env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="left"; H.db.blizzardBarMode="show"
env.movementBindings.ACTIONBUTTON3={"F"}; env.event("UPDATE_BINDINGS")
assert(H.assignAbility("F",1,{kind="spell",id=42}))
assert(env.slots[169]==sentinel and env.slots[170].id==42)
assert(H.nativeSpellSlot(42)==170)
assert(route("F","base","MULTIACTIONBAR7BUTTON2"):find("vehicleui",1,true))
assert(route("F","special","ACTIONBUTTON3"):find("canexitvehicle",1,true)==nil)
assert(select(2,H.nativeShortcut("F",1))=="ACTIONBUTTON3")
H.record("F").temporarySlots={[1]=5}; assert(H.apply()); route("F","special","ACTIONBUTTON5")
H.record("F").temporarySlots[1]=false; assert(H.apply()); assert(not route("F","special",nil):find("vehicleui",1,true))
H.record("F").temporarySlots=nil; assert(H.apply())
-- State drivers route held spells and commands by exact chord and form.
-- Neither a scoped shortcut nor an explicit empty may leak to plain F.
do
    local cat,bear=3411,3412
    local count,info=GetNumShapeshiftForms,GetShapeshiftFormInfo
    function GetNumShapeshiftForms() return 2 end
    function GetShapeshiftFormInfo(n) return n,false,true,n==1 and cat or bear end
    env.event("UPDATE_SHAPESHIFT_FORMS")
    assert(H.assignNative("F",2,"TOGGLEBACKPACK",0))
    assert(H.assignNative("F",2,"TOGGLEWORLDMAP",cat))
    assert(H.assignAbility("F",2,{kind="spell",id=42},bear))
    assert(H.assignAbility("F",3,{kind="spell",id=42},0))
    assert(H.assignAbility("F",3,false,bear))
    env.combat=true
    assert(route("SHIFT-F","base","TOGGLEBACKPACK"):find("[form:1] form1",1,true))
    route("SHIFT-F","form1","TOGGLEWORLDMAP")
    route("SHIFT-F","form2","MULTIACTIONBAR7BUTTON2")
    route("CTRL-F","base","MULTIACTIONBAR7BUTTON2")
    route("CTRL-F","form2",nil)
    route("F","base","MULTIACTIONBAR7BUTTON2")
    env.combat=false
    for n=2,3 do
        assert(H.put("F",n,nil,cat) and H.put("F",n,nil,bear))
        H.resetLayer(H.record("F"),n)
    end
    GetNumShapeshiftForms,GetShapeshiftFormInfo=count,info
    env.event("UPDATE_SHAPESHIFT_FORMS")
end
local function tile(id)
    local view=next(H.editMode.handles)
    for _,b in ipairs(view.tiles) do if b.key.id==id then return b end end
end
local f=tile("F")
assert(f.attrs["action1"]==170 and f.attrs["typerelease1"]=="actionrelease" and f.attrs["hc-empower1"])
assert(f.proc.activeValue and f.assisted:IsShown() and not f.currentSpellBorder.activeValue)
assert(f.lockout.duration==lock and f.cd.activeValue and f.recharge.activeValue and f.lockoutMark.activeValue)
assert(f.icon.tint[2]==H.ui.paletteFor(f).lowTint[2])
assert(f.lowMark.alpha==1 and f.unusableMark.alpha==1 and f.farMark.alpha==0)
far=true; H.refreshRange(); assert(f.icon.tint[2]==H.ui.paletteFor(f).farTint[2] and f.farMark.alpha==1)
far=false; H.refreshRange(); assert(f.icon.tint[2]==H.ui.paletteFor(f).lowTint[2] and f.farMark.alpha==0)
env.combat=true
route("F","special","ACTIONBUTTON3")
env.event("START_AUTOREPEAT_SPELL"); assert(f.repeatFlash.activeValue)
env.event("STOP_AUTOREPEAT_SPELL"); assert(not f.repeatFlash.activeValue)
env.event("UNIT_SPELLCAST_CHANNEL_START","player","guid1",42); assert(f.castLabel.text=="Ch" and f.castBar.timer==channelDuration and f.castBar.direction==1)
H.selectLayerTheme(1,"espresso")
assert(f.castBar.timer==channelDuration and f.castBar.barColor[2]==H.ui.themes.espresso.queueInk[2])
assert(f.lowMark.tint[1]==H.ui.themes.espresso.resourceInk[1] and f.proc.activeValue)
env.event("UNIT_SPELLCAST_CHANNEL_STOP","player","old",42); assert(f.castLabel.text=="Ch")
env.event("UNIT_SPELLCAST_CHANNEL_STOP","player","guid1",42); assert(f.castLabel.text=="")
local after=C_Timer.After
local clear
C_Timer.After=function(_,fn) clear=fn end
env.event("UNIT_SPELLCAST_INTERRUPTED","player","guid1",42)
assert(f.castLabel.text=="X" and f.castPlate:IsShown() and not f.castBar:IsShown())
clear(); C_Timer.After=after; assert(f.castLabel.text=="" and not f.castPlate:IsShown())
env.event("UNIT_SPELLCAST_RETICLE_TARGET","player","guid2",42); assert(f.castLabel.text=="+")
env.event("UNIT_SPELLCAST_RETICLE_CLEAR","player","guid2",42); assert(f.castLabel.text=="")
route("F","base","MULTIACTIONBAR7BUTTON2")
route("F",nil,nil)
-- Empty recycled tiles must lose restriction marks as well as their icon tint.
H.paintAction(f,nil)
for _,m in ipairs({f.unusableMark,f.lowMark,f.farMark,f.lockoutMark}) do assert(m.alpha==0) end
env.combat=false
castingHeld=true
assert(H.assignAbility("G",1,{kind="spell",id=88}))
assert(H.heldUnavailable(88) and env.slots[169]==sentinel and env.slots[170].id==42)
-- A linked slot is intentionally available to its owner even when empty.
assert(H.assignAbility("J",1,{kind="slot",id=169}))
env.slots[169]=nil; env.event("ACTIONBAR_SLOT_CHANGED",169)
assert(not env.slots[169] and H.heldUnavailable(88))
env.cursor={"item",99}
assert(H.put("J",1,nil)); assert(H.apply())
env.event("ACTIONBAR_SLOT_CHANGED",169)
assert(env.cursor[2]==99 and env.slots[169]==nil and H.awaitingCursor)
ClearCursor(); env.event("CURSOR_CHANGED")
assert(env.slots[169].id==88 and H.nativeSpellSlot(88)==169)

-- Replacement in an owned slot is the player's property.
env.slots[169]=sentinel
castingHeld=false; assert(H.apply()); assert(env.slots[169]==sentinel)
assert(H.assignNative("V",1,"TOGGLEBACKPACK"))
H.char.mappingScope="loadout"; assert(H.apply())
assert(env.overrides.V.move=="TOGGLEBACKPACK")
assert(H.clearShortcut("V",1,H.shortcutAt("V",1)) and env.overrides.V.target)
assert(H.record("F")[1].id==42)
assert(H.put("G",1,{kind="item",id=321})); assert(H.apply())
H.openEditor("G",1); H.openMappingPicker()
config=201; env.event("TRAIT_CONFIG_UPDATED")
assert(not H.editor.picker:IsShown() and H.record("G")[1].id==88)
assert(env.overrides.V.move=="TOGGLEBACKPACK")
assert(H.put("G",1,{kind="item",id=654}))
config=200; env.event("TRAIT_CONFIG_UPDATED"); assert(H.record("G")[1].id==321)
assert(env.overrides.V.target and H.record("V").shortcuts[1]==false)
spec=102; env.event("PLAYER_SPECIALIZATION_CHANGED","player"); assert(H.record("G")[1].id==88)
H.char.mappingScope="blizzard"; shared=true; H.apply()
assert(H.scopeKey=="spec:102")
spec=101; shared=false; H.char.mappingScope="shared"; H.apply(); assert(H.record("G")[1].id==88)
H.db.enabled=false; H.apply(); assert(not next(routes))
assert(env.slots[169]==sentinel and env.slots[170]==nil)
print("Passed held-slot ownership, secure temporary routes, full bars and cursor deferral, lockout, procs, assist, range, cast and repeat feedback, spec/loadout isolation and disable.")
