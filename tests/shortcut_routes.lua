-- A device edit must agree with what is displayed and what a key will do.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local bear=3411
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo(slot) return bear,env.stanceSlot==slot,true,bear end
local slot=CreateFrame("Button","ActionButton1",UIParent)
slot.action=1
env.slots[1]={kind="spell",id=812}
env.movementBindings={TURNRIGHT={"E","RIGHT"},STRAFERIGHT={"D"},TOGGLEBACKPACK={"B","V"},
    TOGGLEWORLDMAP={"M"},ACTIONBUTTON1={"1"}}
ChocolateBarsDB={layout="ansi",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local spell={kind="spell",id=810}
local function entry(key)
    for _,b in ipairs(H.bindingPlan(H.live.layout,H.live.inputs,H.live.records)) do
        if b.key==key then return b end
    end
end
local function check(name,fn)
    fn()
    assert(not env.nativeWrites and not next(env.savedBindings))
    print(name.." passed")
end
check("passive",function()
    assert(H.changeDevice("tartarusV2Pro","add") and H.apply())
    H.focusDevice("ansi")
    assert(H.live.devices.tartarusV2Pro.inputs.K9=="E")
    assert(H.moveShortcut(H.shortcutAt("E",1),"D",1,0,"E",1))
    H.cancelAbilityDrag()
    assert(env.overrides.D.move=="TURNRIGHT" and env.overrides.E.target)
    H.focusDevice("tartarusV2Pro")
    assert(H.assignAbility("K9",1,spell) and H.assignAbility("K15",1,spell))
    -- A vacated E is a fallback. The explicit D on the earlier keyboard wins.
    assert(env.overrides.E.target.attrs["*spell1"]==810 and env.overrides.D.move=="TURNRIGHT")
    assert(H.assignAbility("K15",2,spell))
    H.focusDevice("ansi")
    assert(H.assignNative("D",2,"TOGGLERUN"))
    assert(env.overrides["SHIFT-D"].move=="TOGGLERUN")
    -- Reversing the list changes precedence, even for movement. Both banks survive.
    H.db.devices={"tartarusV2Pro","ansi"}; assert(H.apply())
    assert(env.overrides.D.target.attrs["*spell1"]==810 and env.overrides["SHIFT-D"].target.attrs["*spell1"]==810)
    assert(H.restoreInherited("D",2))
    assert(H.restoreInherited("E",1) and H.restoreInherited("D",1))
    assert(H.changeDevice("tartarusV2Pro","remove") and H.apply())
end)
check("forms",function()
    for id,cmd in pairs({B="TOGGLEBACKPACK",["1"]="ACTIONBUTTON1"}) do
        assert(H.assignAbility(id,1,spell,bear))
        local r=H.live.records[id]
        assert(H.cellBinding(r,1,0)==cmd and not H.cellBinding(r,1,bear),id)
        assert(entry(id).baseCommand==cmd and entry(id).stances[bear].id==810)
        if id=="1" then assert(H.linkedCell(id,1,0).id==1 and not H.linkedCell(id,1,bear)) end
        assert(H.assignAbility(id,1,false,bear))
        assert(entry(id).baseCommand==cmd and entry(id).stances[bear]==false)
        assert(not H.cellBinding(H.live.records[id],1,bear))
        assert(H.assignAbility(id,1,nil,bear) and not env.overrides[id])
    end
end)
check("link",function()
    assert(H.transferAbility("1",1,"G",1,"swap",bear,bear))
    assert(H.cellAction(H.live.records.G,1,bear).id==812)
    assert(not H.linkedCell("1",1,bear) and H.linkedCell("1",1,0))
    assert(H.assignAbility("1",1,nil,bear) and H.linkedCell("1",1,bear))
    assert(H.unbindLinkedCell("1",1,bear) and H.linkedCell("1",1,0))
    assert(not H.linkedCell("1",1,bear) and H.assignAbility("1",1,nil,bear))
end)
check("rebind",function()
    assert(H.placeAbility("M",1,spell,0))
    local displaced=assert(H.displacedAbility(nil))
    assert(displaced.id=="TOGGLEWORLDMAP")
    assert(H.map("M","F10") and H.apply())
    assert(not H.receiveCursor("T",1,0))
    H.cancelAbilityDrag()
    assert(not H.record("M").shortcuts and not env.overrides.T)
end)
check("alternate",function()
    assert(H.moveShortcut(H.shortcutAt("B",1),"V",1,0,"B",1))
    assert(env.overrides.B and env.overrides.B.target and not env.overrides.V)
    assert(not H.isDraggingAbility() and H.restoreInherited("B",1))
end)
check("masked",function()
    -- An older spell is still saved when WoW binds a movement key over it.
    H.record("E")[1]=spell
    H.record("D")[1]={kind="spell",id=812}
    assert(H.apply() and H.cellMovement(H.live.records.E,1)=="TURNRIGHT")
    assert(H.moveShortcut(H.shortcutAt("E",1),"D",1,0,"E",1))
    assert(H.displacedAbility(nil).id=="STRAFERIGHT")
    H.cancelAbilityDrag()
    assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
    assert(env.overrides.D.move=="TURNRIGHT" and not H.cellAction(H.live.records.E,1,0))
    assert(H.restoreInherited("D",1) and H.restoreInherited("E",1))
    assert(H.record("E")[1].id==810 and H.record("D")[1].id==812)
    env.movementBindings.TURNRIGHT={"RIGHT"}; env.movementBindings.STRAFERIGHT={}
    env.event("UPDATE_BINDINGS")
    assert(env.overrides.E.target.attrs["*spell1"]==810 and env.overrides.D.target.attrs["*spell1"]==812)
end)
