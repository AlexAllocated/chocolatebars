local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local count=0
local function check(value,why) count=count+1; assert(value,why or "check "..count) end
local function eq(a,b) check(a==b,tostring(a).." != "..tostring(b)) end
local function countKeys(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end

eq(H.ui.media,"Interface\\AddOns\\chocolatebars\\Media\\")

for id,expected in pairs({ansi=40,tartarus=32,left=20,right=20}) do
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
local offsets={0,.5,.75,1.25}
for row,letters in ipairs({"1234567890","QWERTYUIOP","ASDFGHJKL;","ZXCVBNM,./"}) do
    for col=1,#letters do
        local id=letters:sub(col,col)
        local whole=assert(H.layouts.ansi.byID[id])
        local hand,other=H.layouts.left,H.layouts.right
        if col>5 then hand,other=other,hand end
        check(hand.byID[id]); eq(other.byID[id],nil)
        eq(whole.label,id); eq(whole.y,hand.byID[id].y)
        check(math.abs(whole.y-(row-1+.2))<.001)
        local leftMargin=.68 -- Key padding plus the half-key wrapper allowance.
        check(math.abs(whole.x-(col-1+offsets[row]+leftMargin))<.001)
        check(math.abs(hand.byID[id].x-((col-1)%5+offsets[row]+leftMargin))<.001)
    end
end
for id in ("-=[]'"):gmatch(".") do
    for _,device in ipairs({"ansi","left","right"}) do eq(H.layouts[device].byID[id],nil) end
end
-- Both hands match the physical mold in every preset, including rows
-- with multibyte legends. Compare actual key IDs rather than UTF-8 bytes.
for _,preset in ipairs({"QWERTY","QWERTZ","AZERTY","Dvorak","Colemak"}) do
    eq(H.useKeyboardLayout(preset),preset)
    local left,right=H.layouts.left,H.layouts.right
    eq(#H.layouts.ansi.keys,40); eq(H.layouts.ansi.dockPitch,10)
    eq(#left.keys,20); eq(#right.keys,20)
    eq(left.artID,right.artID); eq(left.wrapWidth,right.wrapWidth)
    for i=1,20 do
        local a,b=left.keys[i],right.keys[i]
        local row=math.ceil(i/5)
        eq(a.row,row); eq(b.row,row)
        check(math.abs(a.x-b.x)<.00001); eq(a.y,b.y)
        local whole=H.layouts.ansi
        local first=whole.rows[row].first
        check(math.abs(whole.byID[a.id].x-first.x-(i-1)%5)<.00001)
        check(math.abs(whole.byID[b.id].x-whole.byID[a.id].x-5)<.00001)
        eq(left.byID[b.id],nil)
    end
end
H.useKeyboardLayout("QWERTY")
for _,diag in ipairs({"PADNW","PADNE","PADSE","PADSW"}) do
    local k=H.layouts.tartarus.byID[diag]
    for _,cardinal in ipairs(k.pair) do check(H.layouts.tartarus.byID[cardinal]) end
end
local unknown={version=3}
check(not H.openDB(unknown,{})); eq(unknown.version,3)
check(not H.openDB({},{version=2}))
-- Upgrade the active view's old artwork choice without touching placement or opacity.
local legacy={dynamic={background=false,scale=.75},fixed={{background=true,opacity=.6},{background=false}},shown={true,true}}
for _,case in ipairs({{"dynamic",true,false},{"fixed",true,true},{"fixed",false,false}}) do
    local account={version=1,layout="left",mode=case[1],views={left=CopyTable(legacy),tartarus=CopyTable(legacy)}}
    account.views.left.shown[1]=case[2]
    check(H.openDB(account,{})); eq(account.barArtwork,case[3] and "wrapped" or "keycaps")
    check(account.mode==nil); eq(account.version,2); eq(H.char.version,1)
    local widgets=account.views.left.widgets
    for _,w in ipairs(widgets) do eq(w.background,nil) end
    if case[1]=="fixed" then eq(widgets[1].opacity,.6) else eq(widgets[1].scale,.75) end
    account.barArtwork=case[3] and "keycaps" or "wrapped"; account.layout="right"
    check(H.openDB(account,{})); eq(account.barArtwork,case[3] and "keycaps" or "wrapped")
    eq(H.viewSettings("right").widgets[1].background,nil)
end
SLASH_OTHER1="/Cb"
SlashCmdList.OTHER=function() end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
check(H.hasChocolateArtwork()); check(SlashCmdList.CHOCOLATEBARS); eq(SLASH_CHOCOLATEBARS1,"/chocolatebars"); eq(SLASH_CHOCOLATEBARS2,nil); check(SlashCmdList.OTHER~=SlashCmdList.CHOCOLATEBARS); eq(H.boundCount,0)
check(H.macro("Buff")); eq(H.macro("Buff").index,139)
local a,b={kind="spell",id=42},{kind="spell",id=99}
local item,macro={kind="item",id=44},{kind="macro",id="Buff"}
for _,layoutID in ipairs(H.layoutOrder) do
    H.db.layout=layoutID
    local layout=H.current()
    local id=layout.keys[1].id
    local signal=layout.keys[1].profileInput or "F7"
    if layout.family=="keyboard" then check(H.map(id,signal)) end
    check(H.put(id,1,a)); check(H.put(id,2,b))
    for n=1,8 do env.mods=n-1; eq(H.layerNow(),n) end
    H.changed()
    for n,l in ipairs(H.layers) do
        local binding=assert(env.overrides[l.prefix:upper()..signal])
        eq(binding.target.attrs["*type1"],n<=2 and "spell" or "")
        eq(binding.target.attrs["*spell1"],n==1 and 42 or n==2 and 99 or nil)
    end
    local moveID=layout.keys[2].id
    local moveSignal=layout.keys[2].profileInput or "G"
    if layout.family=="keyboard" then check(H.map(moveID,moveSignal)) end
    check(H.setMovement(moveID,"MOVEFORWARD"))
    check(not H.put(moveID,1,a)); check(not H.map(layout.keys[3].id,"G"))
    H.changed()
    eq(env.overrides[moveSignal].move,"MOVEFORWARD")
    for n=2,#H.layers do eq(env.overrides[H.layers[n].prefix:upper()..moveSignal],nil) end
    check(H.setMovement(moveID,nil)); if layout.family=="keyboard" then check(H.map(moveID,nil)) end
    check(H.put(id,1,nil)); check(H.put(id,2,nil)); H.changed()
    eq(H.boundCount,0); if layout.family=="keyboard" then check(H.map(id,nil)) end
end
H.db.layout="ansi"
-- Upgrade from the 104-key board. Retired controls keep their data and release their inputs.
H.db.inputs.keyboard.SPACE="F10"
H.char.assignments.keyboard.SPACE={[1]=item}
H.apply(); eq(env.overrides.F10,nil)
check(not H.map("SPACE","F11")); check(not H.put("SPACE",1,b))
check(H.map("W","F10")); check(H.put("W",1,a)); H.apply()
eq(env.overrides.F10.target.attrs["*spell1"],42)
eq(H.char.assignments.keyboard.SPACE[1],item)
check(H.map("W","W")); check(H.put("W",1,a)); check(H.put("W",2,b))
check(H.put("W",4,item)); check(H.put("W",8,macro))
check(H.transfer("W",1,"N",1,"copy"))
check(H.transfer("N",1,"M",1,"move"))
eq(H.record("N")[1],nil)
check(H.transfer("W",2,"M",1,"swap"))
eq(H.record("M")[1],b); eq(H.record("W")[2],nil)
check(not H.transfer("W",1,"M",1,"copy"))
H.db.layout="right"; H.apply(); eq(H.boundCount,8); eq(env.overrides.W,nil)
eq(env.overrides.M.target.attrs["*spell1"],99); eq(env.overrides.N,nil)
check(not H.map("P","W"))
H.db.layout="left"; eq(H.record("W")[4],item); eq(H.record("W")[8],macro)
check(H.map("T","LSHIFT")); check(not H.put("T",1,item))
env.widgetLayout(H,true,true)
H.apply()
eq(H.boundCount,8)
local fixed={}
for _,f in ipairs(env.frames) do
    if f.protected and f.key and f.key.id=="W" and f:IsShown() and f.parent.parent:IsShown() then fixed[f.displayLayer]=f end
end
eq(countKeys(fixed),8)
eq(fixed[1].attrs["alt-ctrl-shift-spell1"],42); eq(fixed[8].attrs["spell1"],nil); eq(fixed[8].attrs["macro1"],"Buff")
env.widgetLayout(H,false); H.apply()
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
for n=1,8 do env.mods=n-1; env.event("MODIFIER_STATE_CHANGED"); env.event("SPELL_UPDATE_COOLDOWN") end
env.advanceTimers(.36)
check(H.put("W",1,b)); H.changed(); check(H.pending)
eq(H.live.records.W[1],a); eq(env.overrides.W.target.attrs["*spell1"],42)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
eq(H.live.records.W[1],b); eq(env.overrides.W.target.attrs["*spell1"],99)
env.duplicateMacro=true; env.event("UPDATE_MACROS"); eq(H.macro("Buff"),nil); eq(env.overrides["ALT-CTRL-SHIFT-W"].target.attrs["*type1"],"")
H.openEditor("W",2)
check(H.editor.frame:IsShown())
env.cursor={"spell",12,0,123}; H.editor.drop.scripts.OnReceiveDrag()
eq(H.record("W")[2].id,123); eq(env.cursor,nil)
env.cursor={"item",55}; H.editor.drop.scripts.OnReceiveDrag(); eq(H.record("W")[2].id,55)
env.cursor={"action",5}; H.editor.drop.scripts.OnReceiveDrag(); check(env.cursor); eq(H.record("W")[2].id,55)
env.cursor=nil
H.editor.mapping.scripts.OnClick(); check(H.editor.capture.keyboard)
H.editor.capture.scripts.OnMouseWheel(nil,1); eq(H.editor.proposal,"MOUSEWHEELUP"); check(not H.editor.capture.keyboard)
H.editor.confirmInput.scripts.OnClick(); eq(H.db.inputs.keyboard.W,"MOUSEWHEELUP")
H.editor.mapping.scripts.OnClick(); env.combat=true; env.event("PLAYER_REGEN_DISABLED"); check(not H.editor.capture.keyboard)
env.combat=false; H.db.enabled=false; H.changed(); eq(countKeys(env.overrides),0)
H.db.layout="left"
check(H.put("A",6,a))
H.db.layout="right"
check(H.transfer("A",6,"P",7,"move"))
eq(H.record("A")[6],nil); eq(H.record("P")[7],a)
local settings=H.viewSettings("right")
settings.widgets[1].scale=1.3; settings.widgets[1].x=0.14
H.resetPositions()
eq(settings.widgets[1].x,0.5); eq(settings.widgets[1].scale,1.3); check(H.ownsLayer(settings,settings.widgets[1],6))
H.db.layout="tartarus"; check(not H.map("WU","MOUSEWHEELUP"))
check(not H.setMovement("WU","MOVEFORWARD")); check(H.setMovement("WU","TOGGLEAUTORUN"))
check(H.setMovement("PADN","MOVEFORWARD")); check(not H.map("PADN","MOUSEWHEELDOWN"))
H.db.layout="left"
local account,character=ChocolateBarsDB,ChocolateBarsCharacterDB
check(H.openDB(account,{})); eq(H.db.inputs.keyboard.W,"MOUSEWHEELUP"); eq(H.record("W")[1],nil)
check(H.openDB(account,character)); eq(H.record("W")[2].id,55)
print(("Passed %d offline assertions, including geometry, bindings, editor, lifecycle and combat simulation."):format(count))
