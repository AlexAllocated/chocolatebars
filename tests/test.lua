local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("HandCaster.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("HandCaster",H) end
end
local count=0
local function check(value,why) count=count+1; assert(value,why or "check "..count) end
local function eq(a,b) check(a==b,tostring(a).." != "..tostring(b)) end
local function countKeys(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end

for id,expected in pairs({ansi=104,tartarus=32,left=35,right=70}) do
    local layout=H.layouts[id]
    eq(#layout.keys,expected); eq(countKeys(layout.byID),expected)
    for i,k in ipairs(layout.keys) do
        check(k.w>0 and k.h>0 and k.x>=0 and k.y>=0 and k.x+k.w<=layout.width and k.y+k.h<=layout.height)
        for j=i+1,#layout.keys do
            local o=layout.keys[j]
            check(k.x+k.w<=o.x or o.x+o.w<=k.x or k.y+k.h<=o.y or o.y+o.h<=k.y,id..": "..k.id.." overlaps "..o.id)
        end
    end
end
for id in pairs(H.layouts.ansi.byID) do check(H.layouts.left.byID[id] or H.layouts.right.byID[id]) end
check(H.layouts.left.byID.SPACE and H.layouts.right.byID.SPACE)
for _,diag in ipairs({"PADNW","PADNE","PADSE","PADSW"}) do
    local k=H.layouts.tartarus.byID[diag]
    for _,cardinal in ipairs(k.pair) do check(H.layouts.tartarus.byID[cardinal]) end
end
local unknown={version=2}
check(not H.openDB(unknown,{})); eq(unknown.version,2)
SLASH_OTHER1="/hc"
env.event("ADDON_LOADED","HandCaster"); env.event("PLAYER_LOGIN")
check(SlashCmdList.HANDCASTER); eq(SLASH_HANDCASTER2,nil); eq(H.boundCount,0)
check(H.macro("Buff")); eq(H.macro("Buff").index,139)
local a,b={kind="spell",id=42},{kind="spell",id=99}
local item,macro={kind="item",id=44},{kind="macro",id="Buff"}
for _,layoutID in ipairs(H.layoutOrder) do
    H.db.layout=layoutID
    local layout=H.current()
    local id=layout.keys[1].id
    check(H.map(id,"F7")); check(H.put(id,1,a)); check(H.put(id,2,b))
    for n=1,8 do env.mods=n-1; eq(H.layerNow(),n) end
    H.changed()
    for n,l in ipairs(H.layers) do
        local binding=assert(env.overrides[l.prefix:upper().."F7"])
        eq(binding.target.attrs["*type1"],n<=2 and "spell" or "")
        eq(binding.target.attrs["*spell1"],n==1 and 42 or n==2 and 99 or nil)
    end
    local moveID=layout.keys[2].id
    check(H.map(moveID,"G")); check(H.setMovement(moveID,"MOVEFORWARD"))
    check(not H.put(moveID,1,a)); check(not H.map(layout.keys[3].id,"G"))
    H.changed()
    for _,l in ipairs(H.layers) do eq(env.overrides[l.prefix:upper().."G"].move,"MOVEFORWARD") end
    check(H.setMovement(moveID,nil)); check(H.map(moveID,nil))
    check(H.put(id,1,nil)); check(H.put(id,2,nil)); H.changed()
    eq(H.boundCount,0); check(H.map(id,nil))
end
H.db.layout="ansi"
check(H.map("SPACE","SPACE")); check(H.put("SPACE",1,a)); check(H.put("SPACE",2,b))
check(H.put("SPACE",4,item)); check(H.put("SPACE",8,macro))
check(H.transfer("SPACE",1,"N",1,"copy"))
check(H.transfer("N",1,"M",1,"move"))
eq(H.record("N")[1],nil)
check(H.transfer("SPACE",2,"M",1,"swap"))
eq(H.record("M")[1],b); eq(H.record("SPACE")[2],a)
check(not H.transfer("SPACE",1,"M",1,"copy"))
H.db.layout="right"; eq(H.record("SPACE")[4],item)
H.db.layout="left"; eq(H.record("SPACE")[8],macro)
check(H.map("LSHIFT","LSHIFT")); check(not H.put("LSHIFT",1,item))
H.db.mode="fixed"; local p=H.viewSettings("left"); for n=1,8 do p.shown[n]=true end
H.apply()
eq(H.boundCount,8)
local fixed={}
for _,f in ipairs(env.frames) do
    if f.protected and f.key and f.key.id=="SPACE" and f:IsShown() and f.parent.parent:IsShown() then fixed[f.displayLayer]=f end
end
eq(countKeys(fixed),8)
eq(fixed[1].attrs["alt-ctrl-shift-spell1"],42); eq(fixed[8].attrs["spell1"],nil); eq(fixed[8].attrs["macro1"],"Buff")
H.db.mode="dynamic"; H.apply()
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
for n=1,8 do env.mods=n-1; env.event("MODIFIER_STATE_CHANGED"); env.event("SPELL_UPDATE_COOLDOWN") end
env.timers[1]()
check(H.put("SPACE",1,b)); H.changed(); check(H.pending)
eq(H.live.records.SPACE[1],a); eq(env.overrides.SPACE.target.attrs["*spell1"],42)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
eq(H.live.records.SPACE[1],b); eq(env.overrides.SPACE.target.attrs["*spell1"],99)
env.duplicateMacro=true; env.event("UPDATE_MACROS"); eq(H.macro("Buff"),nil); eq(env.overrides["ALT-CTRL-SHIFT-SPACE"].target.attrs["*type1"],"")
H.openEditor("SPACE",2)
check(H.editor.frame:IsShown())
env.cursor={"spell",12,0,123}; H.editor.drop.scripts.OnReceiveDrag()
eq(H.record("SPACE")[2].id,123); eq(env.cursor,nil)
env.cursor={"item",55}; H.editor.drop.scripts.OnReceiveDrag(); eq(H.record("SPACE")[2].id,55)
env.cursor={"action",5}; H.editor.drop.scripts.OnReceiveDrag(); check(env.cursor); eq(H.record("SPACE")[2].id,55)
env.cursor=nil
H.editor.mapping.scripts.OnClick(); check(H.editor.capture.keyboard)
H.editor.capture.scripts.OnMouseWheel(nil,1); eq(H.editor.proposal,"MOUSEWHEELUP"); check(not H.editor.capture.keyboard)
H.editor.confirmInput.scripts.OnClick(); eq(H.db.inputs.keyboard.SPACE,"MOUSEWHEELUP")
H.editor.mapping.scripts.OnClick(); env.combat=true; env.event("PLAYER_REGEN_DISABLED"); check(not H.editor.capture.keyboard)
env.combat=false; H.db.enabled=false; H.changed(); eq(countKeys(env.overrides),0)
H.db.layout="left"
check(H.put("A",6,a))
H.db.layout="right"
check(H.transfer("A",6,"P",7,"move"))
eq(H.record("A")[6],nil); eq(H.record("P")[7],a)
local settings=H.viewSettings("right")
settings.dynamic.scale=1.3; settings.dynamic.x=0.14; settings.shown[6]=true
H.resetPositions()
eq(settings.dynamic.x,0.5); eq(settings.dynamic.scale,1.3); eq(settings.shown[6],true)
H.db.layout="tartarus"; check(H.map("WU","MOUSEWHEELUP"))
check(not H.setMovement("WU","MOVEFORWARD")); check(H.setMovement("WU","TOGGLEAUTORUN"))
check(H.setMovement("PADN","MOVEFORWARD")); check(not H.map("PADN","MOUSEWHEELDOWN"))
H.db.layout="left"
local account,character=HandCasterDB,HandCasterCharacterDB
check(H.openDB(account,{})); eq(H.db.inputs.keyboard.SPACE,"MOUSEWHEELUP"); eq(H.record("SPACE")[1],nil)
check(H.openDB(account,character)); eq(H.record("SPACE")[2].id,55)
print(("Passed %d offline assertions, including geometry, bindings, editor, lifecycle and combat simulation."):format(count))
