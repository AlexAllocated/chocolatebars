local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("HandCaster.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("HandCaster",H) end
end
env.movementBindings={MOVEFORWARD={"W","UP"}}
HandCasterDB={layout="ansi"}
env.event("ADDON_LOADED","HandCaster"); env.event("PLAYER_LOGIN")
local function tick(dt)
    dt=dt or 1/30
    env.now=(env.now or 0)+dt
    for _,frame in ipairs(env.frames) do
        if frame.scripts.OnUpdate and frame:IsVisible() then frame.scripts.OnUpdate(frame,dt) end
    end
end
local function tile(id,layer)
    for v in pairs(H.editMode.handles) do
        if v.root:IsVisible() then
            for _,b in ipairs(v.tiles) do
                if b.key.id==id and b.displayLayer==layer and b:IsVisible() then return b end
            end
        end
    end
    error("Missing HUD tile "..id)
end
local function lit(id,layer)
    local b=tile(id,layer)
    assert(b.pressedCap:IsShown()==b.depressed)
    assert(b.face:GetScale()==(b.depressed and .92 or 1))
    local y=b.face.point[5]
    assert(math.abs(y*b.face:GetScale()+(b.depressed and b.keyTravel or 0))<.00001)
    assert(b.cap:IsShown()==(not b.depressed and not b.baked))
    return b.depressed
end
local function modifiers(mask)
    env.mods=mask; env.event("MODIFIER_STATE_CHANGED")
end
local function device(id)
    H.db.layout=id; assert(H.apply()); tick()
end
local flame={kind="spell",id=810}
assert(not next(env.overrides))
local f=tile("F",1)
local anchor,width,height=f.point,f:GetWidth(),f:GetHeight()
assert(f.pressedCap.tex==H.ui.media.."TypingKeysFullDown")
local uv,k=f.pressedCap.texCoord,f.key
assert(uv[1]==k.x/H.live.layout.width and uv[4]==(k.y+k.h)/H.live.layout.height)

-- Every printed key, including unassigned F and native movement W, can light
-- independently without creating assignments or claiming any keys.
for _,key in ipairs(H.layouts.ansi.keys) do env.downKeys[key.id]=true end
tick()
for _,key in ipairs(H.layouts.ansi.keys) do assert(lit(key.id,1)) end
assert(not next(env.overrides) and not next(H.char.assignments.keyboard))
wipe(env.downKeys); env.downKeys.F=true; env.downKeys.W=true; tick()
assert(lit("F",1) and lit("W",1) and not lit("D",1))
assert(f.point==anchor and f:GetWidth()==width and f:GetHeight()==height and f.dropTarget.allPoints==f)
assert(f.icon.parent==f.face and f.arrow.parent==f.face and f.legend.parent.parent==f.face)
assert(f.cd.allPoints==f.icon and f.cd:GetEffectiveScale()==f.face:GetEffectiveScale())
env.downKeys.W=false; tick(); assert(lit("F",1) and not lit("W",1))
env.keyboardFocus={}; tick(); assert(not lit("F",1))
env.downKeys.F=false; env.keyboardFocus=nil; tick(); assert(not lit("F",1))
assert(H.put("F",2,flame) and H.apply())
local original=env.overrides["SHIFT-F"].target
env.downKeys.F=true; env.combat=true; modifiers(1); tick()
assert(lit("F",2) and tile("F",2).displayAction==flame and env.overrides["SHIFT-F"].target==original)
modifiers(7); tick(); assert(lit("F",8) and not tile("F",8).displayAction)
env.downKeys.F=false; tick(); assert(not lit("F",8))
env.combat=false; modifiers(0)
-- A custom capture displaces the printed fallback, even when its owner is
-- on the other keyboard half. A mouse-only key can still show its physical press.
assert(H.map("P","Q") and H.map("T",nil) and H.apply())
env.downKeys.Q=true; env.downKeys.T=true; tick()
assert(lit("P",1) and not lit("Q",1) and lit("T",1) and not env.overrides.T)
device("left"); assert(not lit("Q",1) and lit("T",1))
device("right"); assert(lit("P",1))
wipe(env.downKeys); tick(); assert(not lit("P",1))
device("ansi"); H.db.mode="fixed"; assert(H.apply())
env.downKeys.F=true; tick(); assert(lit("F",1) and not lit("F",2))
modifiers(1); assert(not lit("F",1) and lit("F",2))
modifiers(2); tick(); assert(not lit("F",1) and not lit("F",2)) -- no visible Ctrl view
modifiers(0)
local old=tile("F",1)
H.db.enabled=false; assert(H.apply()); tick()
assert(not old.pressedCap:IsShown() and old.face:GetScale()==1 and not next(env.overrides))
wipe(env.downKeys); H.db.enabled=true; H.db.mode="dynamic"; device("tartarus")
assert(H.map("K1","F10") and H.map("WC","BUTTON3") and H.map("PADN","UP") and H.map("K5","BUTTON4"))
assert(H.map("THUMB","SHIFT") and H.map("WU","MOUSEWHEELUP") and H.put("WU",1,flame) and H.apply())
env.downKeys.F10=true; env.downKeys.MiddleButton=true; env.downKeys.Button4=true
env.downKeys.UP=true; tick()
assert(lit("K1",1) and lit("WC",1) and lit("PADN",1) and lit("K5",1) and not lit("K2",1))
modifiers(1); tick(); assert(lit("THUMB",2))
wipe(env.downKeys); modifiers(0); tick(); assert(not lit("K1",1) and not lit("THUMB",1))
-- Dispatched wheel clicks pulse on both the assigned and reserved empty layer.
local wheel=env.overrides.MOUSEWHEELUP.target
wheel.scripts.OnClick(wheel,"LeftButton",true); assert(lit("WU",1))
tick(.08); assert(lit("WU",1))
tick(.06); assert(not lit("WU",1))
modifiers(1); local emptyWheel=env.overrides["SHIFT-MOUSEWHEELUP"].target
assert(emptyWheel.attrs["*type1"]=="")
emptyWheel.scripts.OnClick(emptyWheel,"LeftButton",false); assert(lit("WU",2))
modifiers(0); assert(not lit("WU",1))
assert(H.map("WU","F8") and H.apply())
local reused=env.overrides.F8.target
reused.scripts.OnClick(reused,"LeftButton",true); assert(not lit("WU",1))
env.downKeys.F8=true; tick(); assert(lit("WU",1))
-- Rebuilding during a press transfers the visual to the correct artwork and shape.
H.viewSettings("tartarus").dynamic.background=false; assert(H.apply())
env.downKeys.F10=true; env.downKeys.UP=true; tick()
for id,asset in pairs({K1="KeycapDown",PADN="PadKeyDown",WU="RollerDown"}) do
    local b=tile(id,1)
    assert(lit(id,1) and b.pressedCap.tex==H.ui.media..asset and b.pressedCap.allPoints==b)
    assert(b.pressedCap.texCoord[1]==0 and b.pressedCap.texCoord[4]==1)
end
wipe(env.downKeys); tick()
assert(not lit("K1",1) and not lit("WU",1) and not lit("PADN",1))
for _,layout in ipairs(H.layoutOrder) do
    H.viewSettings(layout).dynamic.background=true; device(layout)
    local b=tile(H.live.layout.keys[1].id,1)
    local art={ansi="TypingKeysFull",left="TypingKeysLeft",right="TypingKeysRight",tartarus="TartarusV2"}
    assert(b.pressedCap.tex==H.ui.media..art[layout].."Down")
    assert(not lit(b.key.id,1))
end
print("Passed physical key feedback for all printed keys, empty F, simultaneous movement, captures, layers, combat, chat focus, mouse buttons and wheel pulses.")
