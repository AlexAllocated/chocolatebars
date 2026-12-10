local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("HandCaster.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("HandCaster",H) end
end
env.movementBindings={
    MOVEFORWARD={"W","UP"}, MOVEBACKWARD={"S","DOWN"},
    TURNLEFT={"A"}, STRAFERIGHT={"D"}, STRAFELEFT={"SHIFT-D"},
    JUMP={"SHIFT-CTRL-R"}, PITCHDOWN={"P"},
}
env.event("ADDON_LOADED","HandCaster"); env.event("PLAYER_LOGIN")
local function layout(id) H.db.layout=id; assert(H.apply()); H.refreshEditor() end
local function tile(id,layer)
    for _,b in ipairs(env.frames) do
        if b.protected and b.key and b.key.id==id and b.dropTarget and b:IsVisible() and b.displayLayer==layer then return b end
    end
    error("Missing HUD tile "..id.." on layer "..layer)
end
local function press(b,event) b.scripts[event or "OnClick"](b) end
local function held(layer) env.mods=layer-1; env.event("MODIFIER_STATE_CHANGED") end
local function arrow(b,command)
    local move=H.moves[command]
    assert(b.displayMove==move and not b.displayAction and b.arrow:IsShown() and b.legend:IsShown())
    local col,row=move.direction%4,math.floor(move.direction/4)
    assert(b.arrow.tex==H.ui.media.."Directions")
    assert(table.concat(b.arrow.texCoord,",")==table.concat({col/4,(col+1)/4,row/2,(row+1)/2},","))
end
local function normalKey(b)
    assert(not b.displayMove and not b.displayAction and not b.arrow:IsShown() and b.legend:IsShown())
    assert(b.legend:GetText()==b.keyLabel)
end
local function editorKey(id)
    for _,b in ipairs(H.editor.keys) do if b.key.id==id and b:IsShown() then return b end end
    error("Missing editor key "..id)
end
local first={kind="spell",id=810}
local second={kind="spell",id=812}
local E=H.editor
assert(not next(env.overrides)) -- uncaptured Tartarus
local account,character=H.db,H.char
for _,old in ipairs({false,true}) do
    local migrated=H.openDB({allowModifiedMovement=old},{})
    assert(migrated.allowModifiedMovement==nil and H.protectsMovement(1))
    for n=2,#H.layers do assert(H.protectsMovement(n)==not old) end
    migrated.movementLayers[5]=not migrated.movementLayers[5]
    H.openDB(CopyTable(migrated),{})
    for n=2,#H.layers do assert(H.protectsMovement(n)==migrated.movementLayers[n]) end
end
H.openDB(account,character)
layout("ansi")
for layer,l in ipairs(H.layers) do
    held(layer)
    for key,command in pairs({W="MOVEFORWARD",S="MOVEBACKWARD",A="TURNLEFT",D=layer==2 and "STRAFELEFT" or "STRAFERIGHT"}) do
        local b=tile(key,layer)
        arrow(b,command)
        assert(b.attrs[l.prefix.."type1"]=="")
        local override=env.overrides[l.prefix:upper()..key]
        if layer==1 or (key=="D" and layer==2) then assert(override==nil)
        else assert(override and override.move==command) end
        assert(not H.put(key,layer,first))
    end
end
assert(not H.db.inputs.keyboard.W and not H.char.assignments.keyboard.W)
held(4); arrow(tile("R",4),"JUMP"); assert(not H.put("R",4,first))
held(1); assert(not tile("R",1).displayMove and H.put("R",1,first))
assert(H.apply() and env.overrides.R.target and not env.overrides["CTRL-SHIFT-R"])

-- Rejected pickups stay on the cursor for a second drop onto a legal destination.
env.slots[12]=second; env.pick(12,{"action",12})
press(tile("W",1).dropTarget,"OnReceiveDrag")
assert(env.cursor and not env.slots[12] and not H.record("W")[1])
H.openEditor("W",1); arrow(editorKey("W"),"MOVEFORWARD")
assert(not E.drop.enabled and not E.choose.enabled and E.dropHint:GetText()=="Movement protected")
press(editorKey("W"),"OnReceiveDrag"); press(E.drop,"OnReceiveDrag")
assert(env.cursor and not H.record("W")[1])
press(tile("F",1).dropTarget)
assert(not env.cursor and env.slots[12]==second and H.record("F")[1].id==812)
assert(not H.transfer("F",1,"W",1,"move") and H.record("F")[1].id==812)
assert(not H.transfer("F",1,"W",2,"copy"))
H.openEditor("W",1); press(E.appearanceTab)
assert(not E.modifiedMovement:IsShown() and E.movementHint:GetText():match("Base"))
press(E.layerChoice); press(E.menuRows[2])
assert(E.modifiedMovement:IsShown() and E.modifiedMovement.switch.tex==H.ui.media.."ToggleOn")
press(E.modifiedMovement); assert(not H.protectsMovement(2) and H.protectsMovement(3))
assert(E.modifiedMovement.switch.tex==H.ui.media.."ToggleOff" and E.movementHint:GetText():match("Shift"))
press(E.controlTab); assert(E.choose.enabled and E.drop.enabled and E.dropName:GetText()=="Drop an ability")
assert(E.role.caption:GetText()=="Ability key"); normalKey(editorKey("W"))
held(2); normalKey(tile("W",2)); normalKey(tile("D",2))
assert(not env.overrides["SHIFT-W"] and not env.overrides["SHIFT-D"])
held(3); arrow(tile("W",3),"MOVEFORWARD")
held(4); arrow(tile("W",4),"MOVEFORWARD")
held(2)
env.cursor={"spell",0,0,810}; env.event("CURSOR_CHANGED"); press(tile("W",2).dropTarget)
assert(H.record("W")[2].id==810 and not env.cursor and not tile("W",2).arrow:IsShown())
assert(tile("W",2).attrs["shift-spell1"]==810 and env.overrides["SHIFT-W"].target.attrs["*spell1"]==810)
assert(env.overrides["CTRL-W"].move=="MOVEFORWARD" and not env.overrides.W and not H.put("W",1,first))
H.openEditor("W",2); assert(E.dropIcon.texCoord[2]==1 and E.dropIcon.texCoord[4]==1)
press(E.appearanceTab); press(E.modifiedMovement); press(E.controlTab)
arrow(tile("W",2),"MOVEFORWARD"); arrow(editorKey("W"),"MOVEFORWARD")
assert(not E.choose.enabled and H.record("W")[2].id==810 and not tile("W",2).attrs["shift-spell1"])
press(editorKey("W"),"OnDragStart"); assert(not H.dropAbilityOn(editorKey("F")))
press(E.appearanceTab); press(E.modifiedMovement); press(E.controlTab)
assert(tile("W",2).displayAction.id==810)
assert(not H.transfer("F",1,"W",3,"copy"))
H.openEditor("W",3); press(E.appearanceTab); press(E.modifiedMovement); press(E.controlTab)
assert(H.transfer("F",1,"W",3,"copy") and H.apply())
assert(env.overrides["CTRL-W"].target.attrs["*spell1"]==812)
press(E.appearanceTab); press(E.modifiedMovement); press(E.controlTab)
H.openEditor("W",2); press(E.appearanceTab); press(E.modifiedMovement); press(E.controlTab)

-- Changing WoW's Forward binding masks a previously saved cast and restores the old key.
local snapshot=H.live
env.event("UPDATE_BINDINGS"); assert(H.live==snapshot)
env.movementBindings.MOVEFORWARD={"F","UP"}; env.event("UPDATE_BINDINGS")
held(1); arrow(tile("F",1),"MOVEFORWARD"); assert(not env.overrides.F and tile("F",1).attrs.type1=="")
assert(H.record("F")[1].id==812 and env.overrides["SHIFT-W"].target.attrs["*spell1"]==810)
H.openEditor("F",1); assert(not E.drop.enabled)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
env.movementBindings.MOVEFORWARD={"W","UP"}; env.event("UPDATE_BINDINGS")
assert(H.pending and tile("F",1).displayMove and not env.overrides.F)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not H.pending and env.overrides.F.target.attrs["*spell1"]==812 and E.drop.enabled)
arrow(tile("W",1),"MOVEFORWARD")

layout("left"); assert(env.overrides["SHIFT-W"] and not env.overrides["SHIFT-P"])
layout("right"); assert(not env.overrides["SHIFT-W"] and env.overrides["SHIFT-P"].move=="PITCHDOWN")
arrow(tile("P",1),"PITCHDOWN")
layout("ansi")
assert(H.map("G","A")); assert(H.apply()); arrow(tile("G",1),"TURNLEFT")
assert(not tile("A",1).displayMove and not H.put("G",1,first))
assert(H.map("G",nil)); assert(H.apply()); arrow(tile("A",1),"TURNLEFT")
assert(H.put("G",1,first) and H.apply() and not env.overrides.G)

layout("tartarus")
assert(H.map("K1","UP") and H.apply()); arrow(tile("K1",1),"MOVEFORWARD")
assert(not H.put("K1",1,first) and env.overrides["ALT-CTRL-SHIFT-UP"].move=="MOVEFORWARD")
assert(H.map("PADW","F10") and H.setMovement("PADW","STRAFELEFT") and H.apply())
arrow(tile("PADW",1),"STRAFELEFT"); assert(env.overrides["SHIFT-F10"].move=="STRAFELEFT")
H.db.mode="fixed"; H.changed()
arrow(tile("K1",2),"MOVEFORWARD")
H.openEditor("K1",2); press(E.appearanceTab); press(E.modifiedMovement)
normalKey(tile("K1",2)); normalKey(tile("PADW",2))
press(E.controlTab); normalKey(editorKey("PADW"))
assert(tile("PADN",2).arrow:IsShown()) -- unmapped physical direction keeps its device artwork
env.cursor={"spell",0,0,812}; env.event("CURSOR_CHANGED"); press(tile("K1",2).dropTarget)
assert(H.record("K1")[2].id==812 and tile("K1",2).attrs.type1=="spell")
arrow(tile("K1",1),"MOVEFORWARD"); assert(not env.overrides.UP)
assert(not H.put("PADW",3,second))
assert(H.put("PADW",2,second) and H.apply() and env.overrides["SHIFT-F10"].target)
assert(H.setMovement("PADW","TURNLEFT")); assert(H.apply())
assert(tile("PADW",2).displayAction==second and env.overrides["CTRL-F10"].move=="TURNLEFT")
H.openEditor("K1",2); press(E.appearanceTab)
env.combat=true; env.event("PLAYER_REGEN_DISABLED"); press(E.modifiedMovement)
assert(H.pending and H.protectsMovement(2) and tile("K1",2).displayAction.id==812)
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); arrow(tile("K1",2),"MOVEFORWARD")
assert(H.record("K1")[2].id==812)
-- Each exact modifier combination owns its switch, including modifier-only WoW bindings.
layout("ansi"); H.db.mode="dynamic"; assert(H.apply())
H.openEditor("W",2); press(E.appearanceTab)
for n=2,#H.layers do
    press(E.layerChoice); press(E.menuRows[n]); press(E.modifiedMovement); held(n)
    if n==2 or n==3 then assert(tile("W",n).displayAction) else normalKey(tile("W",n)) end
    if n==4 then
        normalKey(tile("R",n))
        env.cursor={"spell",0,0,812}; env.event("CURSOR_CHANGED"); press(tile("R",n).dropTarget)
        assert(env.overrides["CTRL-SHIFT-R"].target.attrs["*spell1"]==812)
    end
    for other=1,#H.layers do assert(H.protectsMovement(other)==(other~=n)) end
    press(E.modifiedMovement); arrow(tile("W",n),"MOVEFORWARD")
end
H.db.enabled=false; assert(H.apply() and not next(env.overrides))
print("Passed native movement recognition, arrows, protected drops, independent modifier-layer switches, migration, rebinds, combat deferral and device switching.")
