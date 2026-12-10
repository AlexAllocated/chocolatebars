local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={MOVEFORWARD={"W"}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; env.widgetLayout(H,false)
local function nativeCursor(...)
    assert(not env.cursor and not env.combat)
    env.cursor={...}
    env.event("CURSOR_CHANGED")
end
C_Spell.PickupSpell=function(id) nativeCursor("spell",0,0,id) end
C_Item.PickupItem=function(id) nativeCursor("item",id) end
function PickupMacro(index) nativeCursor("macro",index) end
local function rightClick() env.event("GLOBAL_MOUSE_DOWN","RightButton") end
local function escape()
    local catcher=env.events.GLOBAL_MOUSE_DOWN
    assert(catcher:IsShown())
    catcher.scripts.OnKeyDown(catcher,"ESCAPE")
    assert(not catcher:IsShown() and not H.isDraggingAbility())
end
local flame={kind="spell",id=810}
local ice={kind="spell",id=812}
local function assigned(id,layer) return H.record(id)[layer or 1] end
assert(H.put("F",1,flame) and H.put("J",2,ice) and H.apply())
local function view(layer)
    for v in pairs(H.editMode.handles) do if env.legacyWidgetID(v)==layer and v.root:IsShown() then return v end end
    error("Missing view")
end
local function key(id,layer)
    for _,b in ipairs(view(layer).tiles) do if b.key.id==id then return b end end
    error("Missing key")
end
local function press(b,event) b.scripts[event or "OnClick"](b) end
local function start(id,layer) press(key(id,layer).dropTarget,"OnDragStart") end
local function release(from,to,srcLayer,destLayer)
    env.mouseFoci=to and {key(to,destLayer).dropTarget} or {}
    press(key(from,srcLayer).dropTarget,"OnDragStop")
end
local function held(n) env.mods=n-1; env.event("MODIFIER_STATE_CHANGED") end

assert(not key("F").dropTarget:IsShown())
local button=view().arrange
assert(button.icon.tex==H.ui.media.."Arrange" and button.icon.texCoord[1]==0)
press(button,"OnEnter"); assert(GameTooltip:GetText()=="Arrange abilities" and GameTooltip:IsShown())
assert(GameTooltip.detail:find("closed padlock",1,true) and button.icon.tint[2]==H.ui.palette.hudInk[2])
press(button); assert(H.arranging and button.icon.texCoord[1]==.5 and button.icon.tint[2]==H.ui.palette.hudAccent[2])
assert(GameTooltip:GetText()=="Finish arranging" and GameTooltip.detail:find("open padlock",1,true))
press(button,"OnLeave"); assert(not GameTooltip:IsShown())
assert(key("F").dropTarget:IsVisible() and key("G").dropTarget:IsVisible())
press(key("F").dropTarget); assert(assigned("F")==flame)
start("F"); assert(env.cursor[1]=="spell" and env.cursor[4]==810 and assigned("F")==flame)
release("F","G"); assert(not env.cursor)
assert(not assigned("F") and assigned("G")==flame and key("G").displayAction==flame)
assert(not env.overrides.F and env.overrides.G.target.attrs["*spell1"]==810)

-- Pin the source on mouse-down and resolve the release layer independently.
start("G"); held(2); release("G","J")
assert(assigned("G")==ice and assigned("J",2)==flame and not assigned("G",2))
start("J"); held(1); release("J","J")
assert(assigned("J")==flame and not assigned("J",2))
start("J"); release("J","W"); assert(assigned("J")==flame and not assigned("W"))
start("J"); release("J",nil); assert(assigned("J")==flame and env.cursor[4]==flame.id)
view().root.mouseOver=true; rightClick(); view().root.mouseOver=false
assert(H.isDraggingAbility() and assigned("J")==flame)
escape(); assert(not env.cursor and assigned("J")==flame)
start("J"); env.mouseFoci={SettingsPanel,key("H").dropTarget}
press(key("J").dropTarget,"OnDragStop"); assert(assigned("J")==flame and not assigned("H")); escape()
start("W"); release("W","H"); assert(not assigned("H"))

-- Click-to-place after releasing outside, and remove by right-click both
-- during the original drag and after left-button release. The source is
-- pinned even when the modifier key is released before the right-click.
assert(H.assignAbility("V",1,{kind="macro",id="Heal"}))
assert(H.assignAbility("V",2,{kind="item",id=117}))
held(2); start("V"); assert(env.cursor[1]=="item" and env.cursor[2]==117)
release("V",nil); held(1); rightClick()
assert(not assigned("V",2) and assigned("V").id=="Heal" and not env.cursor)
start("V"); assert(env.cursor[1]=="macro" and env.cursor[2]==1)
release("V",nil); press(key("X").dropTarget)
assert(not assigned("V") and assigned("X").id=="Heal" and not env.cursor)
start("X"); rightClick(); release("X","H"); rightClick()
assert(not assigned("X") and not env.overrides.X and not assigned("H") and not env.cursor)
-- Even if the client clears its cursor first, the click wins within the
-- same frame. A clear by itself or an unrelated cursor never deletes.
assert(H.assignAbility("X",1,flame)); start("X")
local timer,queued=C_Timer.After,{}
C_Timer.After=function(_,fn) queued[#queued+1]=fn end
ClearCursor(); env.event("CURSOR_CHANGED"); rightClick()
C_Timer.After=timer; for _,fn in ipairs(queued) do fn() end
assert(not assigned("X") and not H.isDraggingAbility())
start("J"); ClearCursor(); env.event("CURSOR_CHANGED"); rightClick()
assert(assigned("J")==flame and not H.isDraggingAbility())

-- Native receive and drag-stop notifications in either order may only move once.
start("J"); press(key("K").dropTarget,"OnReceiveDrag"); release("J","K")
assert(assigned("K")==flame and not assigned("J"))
start("K"); release("K","J"); press(key("J").dropTarget,"OnReceiveDrag")
assert(assigned("J")==flame and not assigned("K"))
start("J"); assert(H.put("J",1,ice)); release("J","H")
assert(assigned("J")==ice and not assigned("H"))
assert(H.apply())
start("J"); env.cursor={"spell",0,0,810}; env.event("CURSOR_CHANGED"); release("J","H")
assert(assigned("J")==ice and env.cursor and not assigned("H"))
press(key("H").dropTarget,"OnReceiveDrag"); assert(assigned("H").id==810 and not env.cursor)

start("J"); press(view().arrange); release("J","K")
assert(not H.arranging and not key("J").dropTarget:IsShown() and assigned("J")==ice)
press(view().arrange); start("J"); env.combat=true; env.event("PLAYER_REGEN_DISABLED")
release("J","K"); assert(not H.arranging and not assigned("K") and not key("J").dropTarget:IsShown())
press(view().arrange); assert(not H.arranging)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
press(view().arrange); start("J"); EventRegistry.callbacks["EditMode.Enter"]()
release("J","K"); assert(not H.arranging and not assigned("K")); EventRegistry.callbacks["EditMode.Exit"]()

-- Each fixed HUD has its own destination layer, independent of physical modifiers.
env.widgetLayout(H,true); assert(H.apply()); press(view(1).arrange)
start("J",1); release("J","G",1,2)
assert(not assigned("J") and assigned("G",2)==ice and assigned("G")==ice)
assert(view(1).arrange.icon.texCoord[1]==.5 and view(2).arrange.icon.texCoord[1]==.5)
press(view(2).arrange)
assert(view(1).arrange.icon.texCoord[1]==0 and view(2).arrange.icon.texCoord[1]==0)
H.openEditor("G",2)
local function editorKey(id)
    for _,b in ipairs(H.editor.keys) do if b:IsVisible() and b.key.id==id then return b end end
end
press(editorKey("G"),"OnDragStart"); env.mouseFoci={editorKey("L")}
press(editorKey("G"),"OnDragStop"); assert(assigned("L",2)==ice and not assigned("G",2))
press(editorKey("L"),"OnDragStart"); env.mouseFoci={}; press(editorKey("L"),"OnDragStop")
press(H.editor.drop); assert(assigned("G",2)==ice and not assigned("L",2))
press(editorKey("G"),"OnDragStart"); H.editor.canvas.mouseOver=true; rightClick()
H.editor.canvas.mouseOver=false; assert(assigned("G",2)==ice and H.isDraggingAbility())
rightClick(); assert(not assigned("G",2) and assigned("G")==ice and not env.cursor)
-- A macro that has since disappeared is still removable.
assert(H.assignAbility("L",2,{kind="macro",id="Missing"})); H.refreshEditor()
press(editorKey("L"),"OnDragStart"); assert(not env.cursor and H.isDraggingAbility())
rightClick(); assert(not assigned("L",2) and not H.isDraggingAbility())
press(view(1).arrange); start("H",1); H.db.layout="tartarus"; assert(H.apply())
assert(not H.arranging and H.char.assignments.keyboard.H[1].id==810 and not H.record("K1")[1])
print("Passed native arrange cursors, moves and swaps, off-layer right-click removal, protected drops, Escape and combat interruption.")
