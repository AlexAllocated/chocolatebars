-- Exercise the saved switches through the settings UI and the actual secure
-- binding plan. Both devices share a keyboard bank but have independent art.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local expected={
    QWERTY={"-=","[]","'"}, AZERTY={")=","^$","Ù"}, QWERTZ={"ß´","Ü+","Ä"},
    Dvorak={"[]","/=","-"}, Colemak={"-=","[]","'"},
}
for preset,rows in pairs(expected) do
    for _,full in ipairs({false,true}) do
        for _,right in ipairs({false,true}) do
            H.useKeyboardLayout(preset,{ansi={extendedKeys=full},right={extendedKeys=right}})
            local d=H.layouts
            assert(#d.ansi.keys==(full and 45 or 40) and #d.right.keys==(right and 25 or 20))
            assert(#d.left.keys==20 and not H.outerKeyLabel("left"))
            assert(#H.familyLayouts.keyboard.keys==((full or right) and 45 or 40))
            for row,extras in ipairs(rows) do
                local i=0
                for key in extras:gmatch("[^\128-\191][\128-\191]*") do
                    assert(H.keyboardKeyIDs[key],preset.." must remember "..key.." even while hidden")
                    for _,id in ipairs({"ansi","right"}) do
                        local layout=d[id]
                        local k=layout.byID[key]
                        assert((k~=nil)==(layout.extended==true))
                        if k then
                            assert(k.row==row and not k.extra and k.x+k.w<=layout.width)
                            assert(math.abs(k.x-layout.rows[row].first.x-layout.dockPitch+2-i)<.001)
                        end
                    end
                    i=i+1
                end
            end
        end
    end
end
UIParent:SetSize(3600,1600)
ChocolateBarsDB={layout="ansi",wrapperAnimations=false,inputs={keyboard={["-"]="-"}}}
local stance=3411
GetNumShapeshiftForms=function() return 1 end
GetShapeshiftFormInfo=function() return stance,false,true,stance end
env.movementBindings.ACTIONBUTTON11={"-"}
env.movementBindings.ACTIONBUTTON12={"="}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local prior={assignments={keyboard={["-"]={{kind="spell",id=810}}}}}
assert(H.openDB(ChocolateBarsDB,prior) and H.apply())
assert(not H.db.views.ansi.extendedKeys and not H.db.views.right.extendedKeys)
assert(not H.live.records["-"] and not env.overrides["-"])
H.openEditor()
local E=H.editor
local s=E.studio
local function device(id)
    H.focusDevice(id)
    s.go("device")
    if id=="left" then
        assert(not s.buttons.extendedKeys:IsShown() and not s.labels.extendedWarning:IsShown())
        return
    end
    assert(s.buttons.extendedKeys:IsShown() and s.labels.extendedWarning:IsShown())
    assert(s.labels.extendedCaption.text=="Extra keys  -  =  [  ]  '")
    assert(s.labels.extendedWarning.text:find("Limited support"))
end
local function toggle()
    local b=s.buttons.extendedKeys
    b.scripts.OnClick(b)
    assert(s.frames[1].layout==H.current())
end
device("ansi")
toggle()
assert(H.live.layout.extended and env.overrides["-"].target.attrs["*spell1"]==810)
assert(not env.overrides["="] and GetBindingAction("=",false)=="ACTIONBUTTON12")
-- Hiding a control releases the live override but keeps its explicit remap.
assert(H.map("=","F1") and H.put("=",1,{kind="spell",id=812}) and H.apply())
toggle()
assert(not env.overrides.F1)
local accepted,why=H.map("R","F1")
assert(not accepted and why:find("already mapped to =",1,true))
toggle()
assert(env.overrides.F1.target.attrs["*spell1"]==812 and not H.live.conflicts.F1)
assert(H.put("=",1,nil) and H.map("=","=") and H.apply())
assert(H.changeDevice("right","add") and H.apply())
device("right")
assert(not H.live.layout.extended and H.live.devices.ansi.layout.extended)
toggle()
assert(H.live.layout.extended and H.live.devices.ansi.layout.extended)
device("ansi")
toggle()
assert(not H.live.layout.extended and env.overrides["-"])
device("right")
for key in ("-=[]'"):gmatch(".") do
    for layer,info in ipairs(H.layers) do
        local spell={kind="spell",id=810+layer}
        assert(H.put(key,layer,spell))
        local token,page=H.splitChord(info.prefix:upper()..key)
        assert(token==key and page==layer)
    end
end
assert(H.apply())
for key in ("-=[]'"):gmatch(".") do
    for layer,info in ipairs(H.layers) do
        local entry=assert(env.overrides[info.prefix:upper()..key])
        assert(entry.target.attrs["*spell1"]==810+layer)
    end
end
assert(H.put("'",2,nil))
assert(H.put("[",1,{kind="spell",id=900},stance))
assert(H.transfer("]",1,"'",2,"move"))
assert(H.record("'")[2].id==811 and not H.record("]")[1])
H.openEditor("'",2)
assert(E.id=="'")
device("right")
toggle()
assert(not env.overrides["-"] and not env.overrides["SHIFT-="] and not H.live.records["'"])
assert(E.id~="'" and H.record("'")[2].id==811)
toggle()
assert(env.overrides["SHIFT-'"].target.attrs["*spell1"]==811)
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
assert(H.live.devices.right.layout.extended and not H.live.devices.ansi.layout.extended)
assert(H.cellAction(H.live.devices.right.records["["],1,stance).id==900)
env.combat=true
env.event("PLAYER_REGEN_DISABLED")
H.db.views.right.extendedKeys=false
H.useKeyboardLayout(H.db.keyboardLayout)
H.changed()
assert(H.pending and H.live.devices.right.layout.extended and env.overrides["SHIFT-'"])
env.combat=false
env.event("PLAYER_REGEN_ENABLED")
assert(not H.live.devices.right.layout.extended and not env.overrides["SHIFT-'"])
assert(H.changeDevice("left","add") and H.apply())
device("left")
-- Naga 11/12 are separate controls. A player using number-row signals
-- can bind them even when those keys have dormant keyboard assignments.
assert(H.changeDevice("mouse12","add") and H.apply())
assert(H.live.inputs.M11=="NUMPADMINUS" and H.live.inputs.M12=="NUMPADPLUS")
for n,key in ipairs({"-","="}) do
    local id="M"..(n+10)
    assert(H.map(id,key))
    assert(H.put(id,1,{kind="spell",id=819+n}) and H.apply())
    assert(env.overrides[key].target.attrs["*spell1"]==819+n)
end
assert(not env.overrides.NUMPADMINUS and not env.overrides.NUMPADPLUS)
print("Verified optional keyboard widths, settings, shared mappings, modifiers, combat deferral and reload.")
