local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={MOVEFORWARD={"W","UP"}}
ChocolateBarsDB={layout="ansi"}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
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
    assert(math.abs(y*b.face:GetScale()+(b.depressed and b.keyTravel or 0)-(b.sector and b.sector.y*b.units or 0))<.00001)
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
assert(f.pressedCap.tex==H.ui.media.."ChocolatePieces.blp")
local uv=f.pressedCap.texCoord
assert(uv[1]>0 and uv[2]<.125 and uv[3]>.5 and uv[4]<.625)

-- The artwork under a pressed key must survive even with the deck baked in.
-- Change flavor during a hold to catch stale masks on the pooled button.
env.downKeys.F=true; tick()
for _,p in ipairs(H.ui.themeOrder) do
    H.selectTheme(p.id)
    assert(lit("F",1) and not f.cap.mask)
    assert(not f.pressedCap.mask and f.pressedCap.tex==H.ui.media..p.artwork.."Pieces.blp")
    assert(f.iconShape==H.castFaces[p.artwork] and f.pressedCap.texCoord[3]>.5)
end
H.selectTheme("chocolate")
env.downKeys.F=nil; tick()

-- S'mores pushes out on a fresh press, never on a repaint or a theme swap.
H.selectTheme("smores")
assert(not f.squeeze)
env.downKeys.F=true; tick()
local squeeze=assert(f.squeeze)
local push,settle=unpack(squeeze.animations)
assert(squeeze==f.pressedCap.animationGroup and squeeze:IsPlaying() and not f.face.animationGroup)
assert(push.scaleFrom[1]<1 and push.scaleTo[1]>1 and push.scaleTo[2]==1)
assert(push.order<settle.order and math.abs(push.scaleTo[1]*settle.scaleTo[1]-1)<.00001)
assert(push.duration+settle.duration<.2 and f.point==anchor and f:GetWidth()==width)
squeeze:Stop()
H.setKeyDepressed(f,true)
assert(not squeeze:IsPlaying())
env.downKeys.F=nil; tick()
env.downKeys.F=true; tick()
assert(squeeze:IsPlaying() and f.squeeze==squeeze)
H.selectTheme("chocolate")
assert(not squeeze:IsPlaying() and lit("F",1))
H.selectTheme("smores")
assert(not squeeze:IsPlaying())
env.downKeys.F=nil; tick()
env.combat=true
env.downKeys.F=true; tick()
assert(squeeze:IsPlaying())
env.downKeys.F=nil; tick()
assert(not squeeze:IsPlaying())
env.combat=false
local preview=H.makeTile(UIParent,false)
for _,k in ipairs(H.layouts.tartarusV2Pro.keys) do
    if k.cut then
        H.placeTile(preview,UIParent,k,56,nil,"unwrapped")
        H.setKeyDepressed(preview,true)
        assert(preview.squeeze:IsPlaying() and preview.iconShape==H.castFaces.Chocolate)
        assert(math.abs(preview.keyTravel/preview.keyExtent-.03)<.00001)
        H.setKeyDepressed(preview,false)
    end
end
H.selectTheme("icecream")
env.downKeys.F=true; tick()
assert(squeeze:IsPlaying() and f.iconShape==H.castFaces.IceCream)
assert(f.pressedCap.tex==H.ui.media.."IceCreamPieces.blp")
env.downKeys.F=nil; tick()
assert(not squeeze:IsPlaying() and f.point==anchor)
H.selectTheme("chocolate")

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
-- The four added controls depress exactly their own cap on the shared mold.
for id in (";,./"):gmatch(".") do
    local b=tile(id,1)
    assert(b.piece==0 and b.pressedCap.allPoints==b.artSlot and b.pressedCap.texCoord[3]==b.cap.texCoord[3]+.5)
    env.downKeys[id]=true; tick()
    for _,other in ipairs(H.live.layout.keys) do assert(lit(other.id,1)==(id==other.id)) end
    env.downKeys[id]=nil; tick(); assert(not lit(id,1))
end
device("ansi"); env.widgetLayout(H,true); assert(H.apply())
env.downKeys.F=true; tick(); assert(lit("F",1) and not lit("F",2))
modifiers(1); assert(not lit("F",1) and lit("F",2))
modifiers(2); tick(); assert(lit("F",3) and not lit("F",2)) -- unassigned Ctrl appears on the Base widget
modifiers(0)
local old=tile("F",1)
H.db.enabled=false; assert(H.apply()); tick()
assert(not old.pressedCap:IsShown() and old.face:GetScale()==1 and not next(env.overrides))
wipe(env.downKeys); H.db.enabled=true; env.widgetLayout(H,false); device("tartarus")
assert(H.put("WU",1,flame) and H.apply())
env.downKeys["1"]=true; env.downKeys.F7=true; env.downKeys["5"]=true
env.downKeys.UP=true; tick()
assert(lit("K1",1) and lit("WC",1) and lit("PADN",1) and lit("K5",1) and not lit("K2",1))
env.downKeys.RIGHT=true; tick(); assert(lit("PADNE",1) and not env.overrides["UP-RIGHT"])
env.downKeys.UP=nil; tick(); assert(not lit("PADNE",1))
modifiers(1); env.downKeys.B=true; tick(); assert(lit("THUMB",1))
wipe(env.downKeys); modifiers(0); tick(); assert(not lit("K1",1) and not lit("THUMB",1))
-- Wheel ticks arrive as short function-key taps. Preserve feedback on both layers.
local wheel=env.overrides.F6.target
wheel.scripts.OnClick(wheel,"LeftButton",true); assert(lit("WU",1))
tick(.08); assert(lit("WU",1))
tick(.06); assert(not lit("WU",1))
modifiers(1); local emptyWheel=env.overrides["SHIFT-F6"].target
assert(emptyWheel.attrs["*type1"]=="")
emptyWheel.scripts.OnClick(emptyWheel,"LeftButton",false); assert(lit("WU",2))
modifiers(0); assert(not lit("WU",1))
env.downKeys.F6=true; tick(); assert(lit("WU",1))
-- Rebuilding during a press transfers the visual to the correct artwork and shape.
H.db.barArtwork="keycaps"; assert(H.apply())
env.downKeys["1"]=true; env.downKeys.UP=true; tick()
for id,cell in pairs({K1=0,PADN=16,WU=0}) do
    local b=tile(id,1)
    assert(lit(id,1) and b.pressedCap.tex==H.ui.media.."ChocolatePieces.blp" and b.piece==cell)
    assert(b.pressedCap.texCoord[3]==b.cap.texCoord[3]+.5)
    if b.sector then assert(b.pressedCap:GetWidth()==b.stickSize) else assert(b.pressedCap.allPoints==b.artSlot) end
end
wipe(env.downKeys); tick()
assert(not lit("K1",1) and not lit("WU",1) and not lit("PADN",1))
H.db.barArtwork="wrapped"
for _,layout in ipairs(H.layoutOrder) do
    device(layout)
    local b=tile(H.live.layout.keys[1].id,1)
    assert(b.pressedCap.tex==H.ui.media.."ChocolatePieces.blp" and b.pressedCap.allPoints==b.artSlot)
    assert(not lit(b.key.id,1))
end
-- A V2 Pro diagonal is two inputs but depresses one molded wedge. The
-- center switch can click independently, even while leaning the stick.
device("tartarusV2Pro")
local directions={"PADN","PADNE","PADE","PADSE","PADS","PADSW","PADW","PADNW"}
for i,id in ipairs(directions) do
    wipe(env.downKeys)
    for axis in id:sub(4):gmatch(".") do env.downKeys[H.live.inputs["PAD"..axis]]=true end
    tick()
    for _,other in ipairs(directions) do
        local b=tile(other,1)
        assert(b.depressed==(id==other) and b.pressedCap:IsShown()==b.depressed,other)
    end
    local b=tile(id,1)
    local cap=b.pressedCap
    assert(not cap.mask and cap.tex==H.ui.media.."ChocolateSamplerV2ProStickDown.blp")
    assert(cap:GetWidth()==1.25*b.units and cap:GetHeight()==cap:GetWidth())
    assert(cap.texCoord[1]==(i-1)%4/4 and cap.texCoord[3]==math.floor((i-1)/4)/2)
    assert(math.abs(b.face.point[4]*b.face:GetScale()-cap.point[4])<.00001)
    assert(math.abs(b.face.point[5]*b.face:GetScale()+b.keyTravel-cap.point[5])<.00001)
    assert(not lit("K31",1))
end
env.downKeys[H.live.inputs.K31]=true; tick()
assert(lit("K31",1) and tile("PADNW",1).depressed)
H.selectTheme("smores"); tick()
assert(tile("PADNW",1).pressedCap.tex==H.ui.media.."SmoresSamplerV2ProStickDown.blp")
assert(H.setThumbMode("detached")); tick()
assert(tile("PADNW",1).depressed and lit("K31",1))
H.db.barArtwork="keycaps"; assert(H.apply()); tick()
assert(tile("PADNW",1).sector and tile("PADNW",1).piece==23 and tile("PADNW",1).pressedCap.tex==H.ui.media.."SmoresPieces.blp")
H.db.barArtwork="unwrapped"; assert(H.apply()); tick()
assert(tile("PADNW",1).depressed and tile("PADNW",1).sector and not tile("PADNW",1).pressedCap.mask)
H.db.barArtwork="wrapped"
wipe(env.downKeys); tick()
assert(not tile("PADNW",1).depressed and not lit("K31",1))
assert(H.setThumbMode("attached")); H.selectTheme("chocolate")

local function mouse(surface,button,down)
    env.downKeys[button]=down
    local script=down and "OnMouseDown" or "OnMouseUp"
    surface.scripts[script](surface,button)
end

-- Direct clicks belong to their target. Modifier changes, keyboard focus
-- and physical presses on other keys do not move or cancel a mouse hold.
device("ansi")
env.widgetLayout(H,true); assert(H.apply())
local base,shift=tile("F",1),tile("F",2)
mouse(shift,"LeftButton",true)
assert(lit("F",2) and not lit("F",1))
assert(shift.pressedCap.alpha==H.live.inactive and shift.face.alpha==H.live.inactive and not shift.widget.foilTab:IsShown())
assert(base.face.alpha==1 and base.widget.foilTab:IsShown())
-- A quick tap depresses the key without any layer change.
mouse(shift,"LeftButton",false)
assert(not lit("F",2) and base.widget.activeCaption and not shift.widget.activeCaption)
mouse(shift,"LeftButton",true); mouse(shift,"LeftButton",false)
assert(base.widget.activeCaption and H.layerNow()==1)
-- A held click stays depressed across HUD repaints while the modifier owns focus.
mouse(shift,"LeftButton",true); tick(.40); H.refreshHUD(true)
assert(lit("F",2) and base.widget.activeCaption and not shift.widget.activeCaption)
env.keyboardFocus={}; tick(); assert(lit("F",2))
env.keyboardFocus=nil
env.downKeys.F=true; tick(); assert(lit("F",1) and lit("F",2))
env.combat=true; modifiers(1)
mouse(shift,"LeftButton",false); assert(lit("F",2) and not lit("F",1))
env.downKeys.F=false; tick(); assert(not lit("F",2))
mouse(shift,"LeftButton",true); env.downKeys.F=true; tick()
env.downKeys.F=false; tick(); assert(lit("F",2))
mouse(shift,"RightButton",true); mouse(shift,"LeftButton",false); assert(lit("F",2))
-- The matching mouse-up can go elsewhere after the pointer leaves the key.
env.downKeys.RightButton=false; tick(); assert(not lit("F",2))
env.combat=false; modifiers(0)

-- A new keyboard chord takes focus immediately, including during combat.
env.combat=true
mouse(shift,"LeftButton",true); assert(base.widget.activeCaption and not shift.widget.activeCaption)
modifiers(2); assert(base.widget.activeCaption and not shift.widget.activeCaption and H.layerNow()==3)
env.downKeys.LeftButton=false; tick(.4); assert(not lit("F",2))
env.combat=false; modifiers(0)
-- Clicks used for editing or placing something from the cursor keep keyboard focus.
mouse(shift,"RightButton",true); assert(base.widget.activeCaption)
mouse(shift,"RightButton",false)
env.cursor={"spell",0,0,810}; env.event("CURSOR_CHANGED")
mouse(shift.dropTarget,"LeftButton",true); assert(base.widget.activeCaption)
mouse(shift.dropTarget,"LeftButton",false); ClearCursor(); env.event("CURSOR_CHANGED")

-- Editing never simulates a cast. Keyboard feedback remains independent.
local empty=tile("G",1)
H.db.barArtwork="keycaps"; assert(H.apply())
mouse(empty,"LeftButton",true); assert(lit("G",1) and not empty.cap:IsShown())
mouse(empty,"LeftButton",false); assert(not lit("G",1) and empty.cap:IsShown())
for _,mode in ipairs({"both","abilities"}) do
    H.db.arrangeMode=mode
    mouse(empty,"LeftButton",true)
    H.setArranging(true); tick()
    assert(empty.dropTarget:IsShown() and not lit("G",1))
    mouse(empty,"LeftButton",false)
    for _,target in ipairs({empty,empty.dropTarget,shift.dropTarget}) do
        for _,button in ipairs({"LeftButton","RightButton"}) do
            mouse(target,button,true)
            assert(not lit("G",1) and not lit("F",2))
            tick()
            assert(not lit("G",1) and not lit("F",2))
            mouse(target,button,false)
        end
    end
    env.cursor={"spell",0,0,810}; env.event("CURSOR_CHANGED")
    mouse(empty.dropTarget,"LeftButton",true)
    ClearCursor(); env.event("CURSOR_CHANGED"); tick()
    assert(not lit("G",1))
    env.downKeys.G=true; tick(); assert(lit("G",1))
    mouse(empty.dropTarget,"LeftButton",false); tick(); assert(lit("G",1))
    env.downKeys.G=nil; tick(); assert(not lit("G",1))
    H.setArranging(false); assert(not empty.dropTarget:IsShown())
end
H.db.arrangeMode="both"

-- Actions only keeps casting and feedback while the resting grid disappears.
H.openEditor("G",1)
local editor=H.editor
local function click(button) button.scripts.OnClick(button) end
click(editor.globalTab); click(editor.bg); click(editor.menuRows[7])
assert(editor.bg.caption:GetText()=="Actions only" and H.db.barArtwork=="actions")
assert(not empty.widget.shell:IsShown() and not empty.cap:IsShown() and not empty.legend:IsShown())
local filled=tile("F",2)
assert(filled.icon.tex and filled.legend:IsShown() and not filled.cap:IsShown())
assert(tile("W",1).arrow:IsShown() and env.overrides["SHIFT-F"].target)
mouse(filled,"LeftButton",true)
assert(filled.depressed and not filled.pressedCap:IsShown() and filled.icon:IsVisible())
mouse(filled,"LeftButton",false)
H.setArranging(true); assert(empty.cap:IsShown() and empty.legend:IsShown() and empty.dropTarget:IsShown())
H.setArranging(false); assert(not empty.cap:IsShown() and not empty.legend:IsShown())
env.cursor={"spell",0,0,810}; env.event("CURSOR_CHANGED"); assert(empty.cap:IsShown() and empty.legend:IsShown())
ClearCursor(); env.event("CURSOR_CHANGED"); assert(not empty.cap:IsShown() and not empty.legend:IsShown())
click(editor.controlTab)
for _,b in ipairs(editor.keys) do
    if b.key.id=="G" then assert(b.cap:IsShown() and b.legend:IsShown()) end
end
click(editor.widgetTab); click(editor.globalTab)
assert(not editor.previewArt.shell:IsShown() and not editor.previewKeys[1].cap:IsShown())
assert(H.openDB(H.db,H.char) and H.apply() and not empty.cap:IsShown())
click(editor.globalTab); click(editor.bg); click(editor.menuRows[6])
assert(editor.bg.caption:GetText()=="Outlined slots" and H.db.barArtwork=="outlined")
assert(empty.slotRim:IsShown() and empty.legend:IsShown() and empty.legend:GetText()=="G")
assert(empty.legend.point[1]=="TOPRIGHT" and not empty.cap:IsShown())
assert(filled.slotRim:IsShown() and filled.legend:GetText()=="S-F" and filled.icon.tex)
local function checkSlot(b,flavor)
    local mold=H.pieceMasks[flavor][b.piece]
    local mask=H.ui.media..mold..(b.depressed and "Down.blp" or ".blp")
    assert(b.slotRim.tex==H.ui.media..mold.."Rims.blp" and b.slotRim:IsShown())
    assert(b.slotRim.texCoord[1]==.5 and b.slotRim.texCoord[3]==(b.depressed and .5 or 0))
    assert(b.actionMask.tex==mask and b.icon.mask==b.actionMask and b.arrow.mask==b.actionMask)
    assert(b.cd.swipeTexture==mask and b.lockout.swipeTexture==mask)
    assert(b.icon:GetWidth()==b:GetWidth() and b.icon:GetHeight()==b:GetHeight())
end
checkSlot(empty,"Chocolate"); checkSlot(filled,"Chocolate")
for _,p in ipairs(H.ui.themeOrder) do
    H.selectTheme(p.id)
    checkSlot(empty,p.artwork); checkSlot(editor.previewKeys[1],p.artwork)
end
H.selectTheme("chocolate"); H.selectLayerTheme(2,"cherry")
checkSlot(filled,"ChocolateCherry")
click(editor.controlTab); checkSlot(editor.keys[1],"Chocolate")
click(editor.globalTab)
assert(filled.icon:GetWidth()>.9*filled:GetWidth() and filled.cd.allPoints==filled.icon)
H.setArranging(true); assert(empty.dropTarget:IsShown() and empty.slotRim:IsShown() and not empty.cap:IsShown())
H.setArranging(false); mouse(empty,"LeftButton",true)
assert(empty.depressed and not empty.pressedCap:IsShown() and empty.legend:IsShown())
checkSlot(empty,"Chocolate")
mouse(empty,"LeftButton",false)
checkSlot(empty,"Chocolate")
device("tartarus"); assert(tile("K7",1).legend:GetText()=="W" and tile("WC",1).legend:GetText()=="F7")
local thumb=tile("THUMB",1)
checkSlot(thumb,"Chocolate")
assert(thumb.icon:GetWidth()>thumb.icon:GetHeight() and thumb.icon.texCoord[3]>.07)
device("ansi"); assert(H.openDB(H.db,H.char) and H.apply() and empty.slotRim:IsShown())
click(editor.bg); click(editor.menuRows[5])
assert(not empty.slotRim:IsShown() and filled.actionMask.tex==H.ui.media..H.actionFaces.ChocolateCherry.texture)
local function checkCap(b,flavor)
    assert(not b.cap.mask and not b.pressedCap.mask)
    assert(b.cap.tex==H.ui.media..flavor.."Pieces.blp" and b.cap.tex==b.pressedCap.tex)
    assert(b.cap.texCoord[3]+.5==b.pressedCap.texCoord[3] and b.iconShape==H.castFaces[flavor])
end
checkCap(filled,"ChocolateCherry")
for _,p in ipairs(H.ui.themeOrder) do
    H.selectTheme(p.id)
    checkCap(empty,p.artwork); checkCap(editor.previewKeys[1],p.artwork)
end
H.selectTheme("chocolate"); H.selectLayerTheme(2,nil)
click(editor.controlTab); checkCap(editor.keys[1],"Chocolate")
click(editor.globalTab)
assert(empty.cap:IsShown() and empty.legend:IsShown() and H.db.barArtwork=="keycaps")

-- Reusing a button for another device must not carry the old click with it.
local first=tile("1",1); mouse(first,"LeftButton",true); device("tartarus")
assert(tile("K1",1)==first and not lit("K1",1))
env.downKeys.LeftButton=false

-- Settings is independently clickable even when all HUD views are disabled.
H.db.enabled=false; H.db.barArtwork="wrapped"; assert(H.apply())
H.openEditor("K1",1)
local e=H.editor.keys[1]
mouse(e,"LeftButton",true); H.refreshEditor(); tick()
assert(e.depressed and e.pressedCap:IsShown() and e.face:GetScale()==.92)
assert(e.pressedCap.tex==H.ui.media.."ChocolatePieces.blp")
assert(not e.cap.mask and not e.pressedCap.mask and e.pressedCap.texCoord[3]>.5)
env.downKeys.LeftButton=false; tick()
assert(not e.depressed and not e.pressedCap:IsShown() and e.face:GetScale()==1)
print("Passed physical and mouse press feedback, concurrent holds, inactive layers, off-key releases, combat, arrange targets, artwork, editor selection and device reuse.")
