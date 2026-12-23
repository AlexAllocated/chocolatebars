local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={
    MOVEFORWARD={"W","UP"}, MOVEBACKWARD={"S","DOWN"},
    TURNLEFT={"A"}, STRAFERIGHT={"D"}, STRAFELEFT={"SHIFT-D"},
    JUMP={"SHIFT-CTRL-R"}, PITCHDOWN={"P"},
}
HandCasterDB={layout="tartarus"}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function layout(id) H.db.layout=id; assert(H.apply()); H.refreshEditor() end
local function tile(id,layer)
    for _,b in ipairs(env.frames) do
        if b.protected and b.key and b.key.id==id and b.dropTarget and b:IsVisible() and b.displayLayer==layer then return b end
    end
    error("Missing HUD tile "..id.." on layer "..layer)
end
local function press(b,event) b.scripts[event or "OnClick"](b) end
local function held(layer) env.mods=layer-1; env.event("MODIFIER_STATE_CHANGED") end
local function arrow(b,command,isShortcut)
    local move=H.moves[command]
    if isShortcut then
        assert(b.displayBinding==command and not b.displayMove, "Missing editable shortcut "..command)
    else
        assert(b.displayMove==move and not b.displayBinding)
    end
    assert(not b.displayAction and b.arrow:IsShown())
    assert(b.legend:IsShown()==(H.layouts[b.cellDevice].family~="tartarus"))
    assert(b.legend.point[1]=="TOPRIGHT" and not b.legendPlate)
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
assert(not env.overrides.W and env.overrides["SHIFT-UP"].move=="MOVEFORWARD") -- independent stock thumb bar
local account,character=H.db,H.char
-- Previously hidden modifier abilities become available without rewriting the assignments.
for _,settings in ipairs({{allowModifiedMovement=false},{allowModifiedMovement=true},
    {movementLayers={[2]=true,[3]=false,[8]=true}}}) do
    settings.layout="ansi"
    local saved={assignments={keyboard={W={[1]=first,[2]=second}}}}
    assert(H.openDB(settings,saved) and H.apply())
    assert(not settings.movementLayers and settings.allowModifiedMovement==nil)
    held(1); arrow(tile("W",1),"MOVEFORWARD")
    held(2); assert(tile("W",2).displayAction==second and not env.overrides.W)
    assert(env.overrides["SHIFT-W"].target.attrs["*spell1"]==812 and not env.overrides["CTRL-W"])
    assert(H.record("W")[1]==first and H.record("W")[2]==second)
end
H.openDB(account,character)
layout("ansi")
for layer,l in ipairs(H.layers) do
    held(layer)
    for key,command in pairs({W="MOVEFORWARD",S="MOVEBACKWARD",A="TURNLEFT",D="STRAFERIGHT"}) do
        local b=tile(key,layer)
        if layer==1 then
            arrow(b,command); assert(not H.put(key,1,first))
        elseif layer==2 and key=="D" then
            arrow(b,"STRAFELEFT",true)
        else
            normalKey(b)
        end
        assert(b.attrs[l.prefix.."type1"]=="")
        assert(not env.overrides[l.prefix:upper()..key])
    end
end
assert(not H.db.inputs.keyboard.W and not H.char.assignments.keyboard.W)
-- An exact movement shortcut appears on the Shift bar as soon as WoW saves the binding.
held(2); normalKey(tile("S",2))
env.bindingLabels={SITORSTAND="Sit/Move Down"}
SetBinding("SHIFT-S","SITORSTAND"); env.event("UPDATE_BINDINGS")
arrow(tile("S",2),"SITORSTAND",true)
press(tile("S",2),"OnEnter"); assert(GameTooltip:GetText()=="Sit/Move Down")
H.openEditor("S",2); arrow(editorKey("S"),"SITORSTAND",true)
assert(E.dropName:GetText()=="Sit/Move Down" and E.drop.enabled and E.choose.enabled)
assert(not env.overrides["SHIFT-S"])
env.cursor={"spell",0,0,812}; env.event("CURSOR_CHANGED"); press(tile("S",2).dropTarget,"OnReceiveDrag")
assert(not env.cursor and tile("S",2).displayAction.id==812 and not tile("S",2).arrow:IsShown())
assert(GetBindingKey("SITORSTAND")=="SHIFT-S" and GetBindingKey("MOVEBACKWARD")=="S")
assert(H.assignAbility("S",2,nil)); arrow(tile("S",2),"SITORSTAND",true)
held(1); arrow(tile("S",1),"MOVEBACKWARD")
-- A native movement chord with no Base movement can be replaced independently.
held(4); arrow(tile("R",4),"JUMP",true); held(1); normalKey(tile("R",1))
assert(H.put("R",1,first) and H.apply())
assert(env.overrides.R.target and not env.overrides["CTRL-SHIFT-R"])
H.openEditor("R",4)
env.cursor={"spell",0,0,812}; press(editorKey("R"),"OnReceiveDrag")
assert(not env.cursor and env.overrides["CTRL-SHIFT-R"].target.attrs["*spell1"]==812)
assert(H.assignAbility("R",4,nil))
assert(GetBindingKey("JUMP") and not env.overrides["CTRL-SHIFT-R"])

-- Rejected pickups stay on the cursor for a second drop onto a legal destination.
env.slots[12]=second; env.pick(12,{"action",12})
press(tile("W",1).dropTarget,"OnReceiveDrag")
assert(env.cursor and not env.slots[12] and not H.record("W")[1])
H.openEditor("W",1); arrow(editorKey("W"),"MOVEFORWARD")
assert(E.drop.enabled and not E.choose.enabled and E.dropHint:GetText()=="Drag to remap movement")
press(editorKey("W"),"OnReceiveDrag"); press(E.drop,"OnReceiveDrag")
assert(env.cursor and not H.record("W")[1])
press(tile("F",1).dropTarget)
assert(not env.cursor and not env.slots[12] and H.record("F")[1].id==812)
assert(not H.transfer("F",1,"W",1,"move") and H.record("F")[1].id==812)
press(E.layerChoice); press(E.menuRows[2])
assert(E.choose.enabled and E.drop.enabled and E.dropName:GetText()=="Drop an ability")
assert(E.choose.caption:GetText()=="Choose Mapping" and not E.role); normalKey(editorKey("W"))
held(2); normalKey(tile("W",2)); arrow(tile("D",2),"STRAFELEFT",true)
env.cursor={"spell",0,0,810}; env.event("CURSOR_CHANGED"); press(tile("W",2).dropTarget)
assert(H.record("W")[2].id==810 and not env.cursor and not tile("W",2).arrow:IsShown())
assert(tile("W",2).attrs["shift-spell1"]==810 and env.overrides["SHIFT-W"].target.attrs["*spell1"]==810)
assert(not env.overrides["CTRL-W"] and not env.overrides.W and not H.put("W",1,first))
H.openEditor("W",2); assert(E.dropIcon.texCoord[2]==1 and E.dropIcon.texCoord[4]==1)
assert(H.transfer("F",1,"W",3,"copy") and H.apply())
assert(env.overrides["CTRL-W"].target.attrs["*spell1"]==812)
-- An exact modified movement binding on a Base movement key stays native until assigned.
assert(H.put("D",3,first) and H.apply() and not env.overrides["SHIFT-D"])
H.openEditor("D",2); press(E.choose); press(E.mappingRows[1])
assert(env.overrides["SHIFT-D"].target.attrs["*spell1"]==E.mappingRows[1].option.id and not env.overrides.D)
assert(H.put("D",2,nil) and H.apply() and not env.overrides["SHIFT-D"] and env.overrides["CTRL-D"])
assert(GetBindingKey("STRAFELEFT")=="SHIFT-D")

-- Changing WoW's Forward binding masks a previously saved cast and restores the old key.
local snapshot=H.live
env.event("UPDATE_BINDINGS"); assert(H.live==snapshot)
env.movementBindings.MOVEFORWARD={"F","UP"}; env.event("UPDATE_BINDINGS")
held(1); arrow(tile("F",1),"MOVEFORWARD"); assert(not env.overrides.F and tile("F",1).attrs.type1=="")
assert(H.record("F")[1].id==812 and env.overrides["SHIFT-W"].target.attrs["*spell1"]==810)
H.openEditor("F",1); assert(E.drop.enabled and not E.choose.enabled)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
env.movementBindings.MOVEFORWARD={"W","UP"}; env.event("UPDATE_BINDINGS")
assert(H.pending and tile("F",1).displayMove and not env.overrides.F)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(not H.pending and env.overrides.F.target.attrs["*spell1"]==812 and E.drop.enabled)
arrow(tile("W",1),"MOVEFORWARD")

layout("left"); assert(env.overrides["SHIFT-W"] and not env.overrides["SHIFT-P"])
layout("right"); assert(not env.overrides["SHIFT-W"] and not env.overrides["SHIFT-P"])
arrow(tile("P",1),"PITCHDOWN")
layout("ansi")
assert(H.map("G","A")); assert(H.apply()); arrow(tile("G",1),"TURNLEFT")
assert(not tile("A",1).displayMove and not H.put("G",1,first))
assert(H.map("G",nil)); assert(H.apply()); arrow(tile("A",1),"TURNLEFT")
assert(H.put("G",1,first) and H.apply() and not env.overrides.G)

layout("tartarus")
assert(not H.map("K7","UP")); arrow(tile("K7",1),"MOVEFORWARD")
assert(H.canAssign(H.live.layout,H.db.inputs.tartarus,H.char.assignments.tartarus,"K7",1) and env.overrides["ALT-CTRL-SHIFT-UP"].move=="MOVEFORWARD")
assert(not H.map("PADW","F10") and H.put("PADW",3,first))
assert(H.record("PADW")[1]==first and H.record("PADW")[3]==nil)
assert(H.put("PADW",1,nil) and H.setMovement("PADW","STRAFELEFT") and H.apply())
arrow(tile("PADW",1),"STRAFELEFT"); assert(env.overrides.LEFT.move=="STRAFELEFT" and env.overrides["SHIFT-LEFT"].move=="STRAFELEFT")
assert(env.overrides["CTRL-LEFT"].move=="STRAFELEFT")
env.widgetLayout(H,true); H.changed()
normalKey(tile("K7",2)); arrow(tile("PADW",1),"STRAFELEFT")
H.openEditor("K7",2); arrow(editorKey("PADW"),"STRAFELEFT")
assert(tile("PADN",1).arrow:IsShown())
env.cursor={"spell",0,0,812}; env.event("CURSOR_CHANGED"); press(tile("K7",2).dropTarget)
assert(H.record("K7")[2].id==812 and tile("K7",2).attrs.type1=="spell")
arrow(tile("K7",1),"MOVEFORWARD"); assert(not env.overrides.UP)
assert(not H.put("PADW",2,second))
assert(H.setMovement("PADW","TURNLEFT") and H.apply())
assert(not tile("PADW",1).displayAction and env.overrides["SHIFT-LEFT"].move=="TURNLEFT")
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(H.put("K7",2,first)); H.changed()
assert(H.pending and tile("K7",2).displayAction.id==812 and env.overrides["SHIFT-W"].target.attrs["*spell1"]==812)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(tile("K7",2).displayAction.id==810 and env.overrides["SHIFT-W"].target.attrs["*spell1"]==810)
arrow(tile("K7",1),"MOVEFORWARD")

-- Each modifier layer takes an independent action and releases its own override when cleared.
layout("ansi"); env.widgetLayout(H,false); assert(H.apply())
for n=2,#H.layers do
    held(n)
    if n==2 or n==3 then assert(tile("W",n).displayAction) else normalKey(tile("W",n)) end
    local id=810+n
    env.cursor={"spell",0,0,id}; env.event("CURSOR_CHANGED"); press(tile("W",n).dropTarget,"OnReceiveDrag")
    assert(not env.cursor and tile("W",n).displayAction.id==id)
    for j=2,n do assert(env.overrides[H.layers[j].prefix:upper().."W"].target.attrs["*spell1"]==810+j) end
    assert(not env.overrides.W)
end
for n=2,#H.layers do
    held(n)
    assert(H.put("W",n,nil) and H.apply()); normalKey(tile("W",n))
    assert(not env.overrides[H.layers[n].prefix:upper().."W"])
end
held(1); arrow(tile("W",1),"MOVEFORWARD")
H.db.enabled=false; assert(H.apply() and not next(env.overrides))
print("Passed Base movement protection, seven independent ability layers, saved assignments, native chord fallback, combat deferral and device switching.")
