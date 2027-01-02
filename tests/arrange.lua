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
    local catcher=next(env.events.GLOBAL_MOUSE_DOWN)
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

-- Switching the global Arrange option while unlocked changes only the
-- layout controls. Ability moves still use the normal cursor and timeout.
do
    H.db.titleBars="hidden"; assert(H.apply())
    H.openEditor()
    local E=H.editor
    press(E.globalTab); press(E.sectionButtons.actions)
    assert(E.arrangeMode:IsVisible() and E.arrangeMode.caption:GetText()=="Bars and abilities")
    assert(H.db.arrangeMode=="both")
    local function setMode(row)
        press(E.arrangeMode); press(E.menuRows[row])
    end
    local bar=view()
    press(bar.arrange)
    assert(bar.titleDraggable and bar.moveSurface:IsVisible())
    local corner=bar.arrangeFrame.grips.TOPLEFT
    assert(corner:IsVisible())
    setMode(2)
    assert(H.db.arrangeMode=="abilities" and E.arrangeMode.caption:GetText()=="Abilities only")
    assert(H.arranging and bar.header:IsVisible() and bar.arrangeFrame:IsVisible())
    assert(not bar.header.scripts.OnDragStart and not bar.moveSurface:IsVisible() and not corner:IsVisible())
    press(corner,"OnDragStart"); press(bar.moveSurface,"OnDragStart")
    assert(not H.editMode.resize and not bar.drag)
    start("F"); release("F","V")
    assert(assigned("V")==flame and not assigned("F"))
    start("V"); release("V","F")
    assert(assigned("F")==flame and not assigned("V"))
    env.advanceTimers(30)
    assert(not H.arranging and not bar.header:IsVisible())
    press(bar.arrange,"OnEnter"); assert(GameTooltip.detail:find("WoW Edit Mode",1,true))
    press(bar.arrange,"OnLeave")
    -- Blizzard Edit Mode remains independently available for placement.
    env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
    press(bar.handle,"OnDragStart"); assert(bar.drag); press(bar.handle,"OnDragStop")
    env.editActive=false; EventRegistry.callbacks["EditMode.Exit"]()
    press(bar.arrange)
    assert(not bar.titleDraggable and not corner:IsVisible())
    setMode(1)
    assert(H.arranging and bar.titleDraggable and bar.moveSurface:IsVisible() and corner:IsVisible())
    press(bar.arrange)
    H.db.titleBars="always"; assert(H.apply())
    E.panel:Hide()
end

-- The padlock counts edit idle time. HUD refreshes, hover changes and
-- modifier presses must not keep mouse casting disabled.
press(view().arrange)
env.advanceTimers(29)
env.event("CURSOR_CHANGED"); held(2); held(1); H.refreshHUD()
assert(H.arranging and key("F").dropTarget:IsShown())
env.advanceTimers(1)
assert(not H.arranging and not key("F").dropTarget:IsShown() and view().arrange.icon.texCoord[1]==0)

SlashCmdList.CHOCOLATEBARS("arrange")
env.advanceTimers(26)
assert(H.assignAbility("V",1,ice))
env.advanceTimers(29)
assert(H.arranging)
start("V"); env.advanceTimers(45)
assert(H.arranging and H.isDraggingAbility() and env.cursor[4]==ice.id)
release("V","F"); env.advanceTimers(40)
assert(H.arranging and H.displacedAbility(H.cursorPayload())==flame)
press(key("V").dropTarget,"OnReceiveDrag"); env.advanceTimers(29)
assert(H.arranging and assigned("V")==flame and assigned("F").id==ice.id)
env.advanceTimers(1)
assert(not H.arranging and not key("V").dropTarget:IsShown())
assert(H.assignAbility("V",1,nil) and H.assignAbility("F",1,flame))

-- An external payload and explicit manual locks follow the same rules.
press(view().arrange); nativeCursor("item",117); env.advanceTimers(40)
assert(H.arranging and env.cursor[2]==117)
press(key("V").dropTarget,"OnReceiveDrag")
assert(not env.cursor and assigned("V").id==117)
env.advanceTimers(30); assert(not H.arranging)
assert(H.assignAbility("V",1,nil))
press(view().arrange); nativeCursor("item",117); ClearCursor(); env.event("CURSOR_CHANGED"); env.advanceTimers(25)
press(view().arrange); press(view().arrange)
env.advanceTimers(5); assert(H.arranging)
env.advanceTimers(25); assert(not H.arranging)

assert(not key("F").dropTarget:IsShown())
-- Drop a fresh spellbook spell with arrangement locked. The destination is
-- committed immediately and the old spell is available for the next click.
local function dropOn(id,script) press(key(id).dropTarget,script) end
assert(H.assignAbility("I",1,ice))
assert(H.assignAbility("P",1,{kind="item",id=117}))
assert(H.assignAbility("U",1,{kind="macro",id="Heal"}))
nativeCursor("spell",1,"spell")
local timer,queued=C_Timer.After,{}
C_Timer.After=function(_,fn) queued[#queued+1]=fn end
dropOn("I","OnReceiveDrag")
assert(assigned("I").id==810 and env.cursor[4]==812 and not H.arranging)
dropOn("I"); assert(assigned("I").id==810 and env.cursor[4]==812)
C_Timer.After=timer; for _,fn in ipairs(queued) do fn() end
dropOn("I"); assert(assigned("I").id==812 and env.cursor[4]==810)
dropOn("I"); assert(assigned("I").id==810 and env.cursor[4]==812)
dropOn("W"); assert(not assigned("W") and env.cursor[4]==812)
local apply=H.apply
H.apply=function() H.apply=apply; return nil,"Rebuild failed." end
dropOn("P"); assert(assigned("P").id==117 and env.cursor[4]==812)
dropOn("P"); assert(assigned("P").id==812 and env.cursor[1]=="item" and env.cursor[2]==117)
dropOn("U"); assert(assigned("U").id==117 and env.cursor[1]=="macro")
dropOn("Y"); assert(assigned("Y").id=="Heal" and not env.cursor and not H.isDraggingAbility())
nativeCursor("spell",0,0,810); dropOn("I")
assert(assigned("I").id==810 and not env.cursor and not H.isDraggingAbility())

-- Empty the moved Blizzard source slot, then carry the outgoing ChocolateBars
-- mapping. Discarding it must leave both bars as they were after the drop.
local source={kind="spell",id=821}
env.slots[9]=source; env.pick(9,{"spell",0,0,821})
dropOn("I","OnReceiveDrag")
assert(not env.slots[9] and assigned("I").id==821 and env.cursor[4]==810)
rightClick(); assert(assigned("I").id==821 and not env.cursor)

-- The picker uses the same handoff. Closing Settings still allows placement
-- on the HUD, including a saved macro the client can't put on its own cursor.
assert(H.assignAbility("O",1,{kind="macro",id="Missing"}))
H.openEditor("O",1); H.openMappingPicker(); press(H.editor.mappingRows[1])
assert(assigned("O").kind=="spell" and H.hasDropPayload() and not env.cursor)
H.editor.panel:Hide(); dropOn("T")
assert(assigned("T").kind=="macro" and assigned("T").id=="Missing" and not H.hasDropPayload())
nativeCursor("spell",0,0,822); dropOn("I"); escape()
assert(assigned("I").id==822 and not env.cursor)

local button=view().arrange
assert(button.icon.tex==H.ui.media.."Arrange" and button.icon.texCoord[1]==0)
press(button,"OnEnter"); assert(GameTooltip:GetText()=="Arrange abilities" and GameTooltip:IsShown())
assert(GameTooltip.detail:find("closed padlock",1,true) and button.icon.tint[2]==H.ui.palette.wrapperInk[2])
press(button); assert(H.arranging and button.icon.texCoord[1]==.5 and button.icon.tint[2]==H.ui.palette.wrapperInk[2])
assert(GameTooltip:GetText()=="Finish arranging" and GameTooltip.detail:find("open padlock",1,true))
press(button,"OnLeave"); assert(not GameTooltip:IsShown())
assert(key("F").dropTarget:IsVisible() and key("G").dropTarget:IsVisible())
assert(key("F").dropTarget.dragButton=="LeftButton" and key("G").dropTarget.dragButton=="LeftButton")
start("F"); assert(env.cursor[1]=="spell" and env.cursor[4]==810 and assigned("F")==flame)
assert(not key("F").displayAction and not key("F").icon.tex and not key("F").cornerLegend)
assert(key("G").dropTarget:IsVisible())
release("F","G"); assert(not env.cursor and key("G").dropTarget:IsVisible())
assert(not assigned("F") and assigned("G")==flame and key("G").displayAction==flame)
assert(not env.overrides.F and env.overrides.G.target.attrs["*spell1"]==810)

-- Pin the source on mouse-down and resolve the release layer independently.
start("G"); held(2); release("G","J")
assert(not assigned("G") and assigned("J",2)==flame and H.displacedAbility(H.cursorPayload())==ice)
assert(key("J").displayAction==flame and key("J").icon.tex)
-- Click a third key, keep the chain through an identical explicit mapping,
-- then finish on an empty key. No placement backfills the original source.
held(1); dropOn("W"); assert(env.cursor[4]==ice.id)
dropOn("P"); assert(assigned("P").id==ice.id and env.cursor[4]==ice.id)
dropOn("U"); assert(assigned("U").id==ice.id and env.cursor[1]=="item")
dropOn("N"); assert(assigned("N").id==117 and not H.isDraggingAbility() and not env.cursor and not assigned("G"))
held(2); start("J"); held(1); release("J","J")
assert(assigned("J")==flame and not assigned("J",2))
start("J"); release("J","W"); assert(assigned("J")==flame and not assigned("W"))
start("J"); release("J",nil); assert(assigned("J")==flame and env.cursor[4]==flame.id)
view().root.mouseOver=true; rightClick(); view().root.mouseOver=false
assert(H.isDraggingAbility() and assigned("J")==flame)
assert(not key("J").displayAction and not key("J").icon.tex)
escape(); assert(not env.cursor and assigned("J")==flame)
assert(key("J").displayAction==flame and key("J").icon.tex)
start("J"); env.mouseFoci={SettingsPanel,key("H").dropTarget}
press(key("J").dropTarget,"OnDragStop"); assert(assigned("J")==flame and not assigned("H")); escape()
start("W"); release("W","H")
assert(env.overrides.H.move=="MOVEFORWARD" and env.overrides.W.target.attrs["*type1"]=="")
assert(H.restoreInherited("W",1) and H.restoreInherited("H",1))

-- Click-to-place after releasing outside, and remove by right-click both
-- during the original drag and after left-button release. The source is
-- pinned even when the modifier key is released before the right-click.
assert(H.assignAbility("V",1,{kind="macro",id="Heal"}))
assert(H.assignAbility("V",2,{kind="item",id=117}))
held(2); start("V"); assert(env.cursor[1]=="item" and env.cursor[2]==117)
release("V",nil)
assert(not key("V").displayAction and not key("V").icon.tex and key("V").count:GetText()=="")
held(1); assert(key("V").displayAction.id=="Heal")
held(2); assert(not key("V").displayAction and not key("V").icon.tex)
held(1); rightClick()
assert(not assigned("V",2) and assigned("V").id=="Heal" and not env.cursor)
start("V"); assert(env.cursor[1]=="macro" and env.cursor[2]==1)
assert(not key("V").displayAction and not key("V").icon.tex and key("V").actionText:GetText()=="")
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
assert(not assigned("J") and assigned("G",2)==ice and not assigned("G"))
assert(view(1).arrange.icon.texCoord[1]==.5 and view(2).arrange.icon.texCoord[1]==.5)
press(view(2).arrange)
assert(view(1).arrange.icon.texCoord[1]==0 and view(2).arrange.icon.texCoord[1]==0)
assert(not key("G",1).dragButton and not key("G",2).dragButton)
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
rightClick(); assert(not assigned("G",2) and not assigned("G") and not env.cursor)
-- The Settings Swap command uses the same cursor handoff and ignores a
-- second receive/click from the same release, including fallback-only macros.
assert(H.assignAbility("G",2,flame) and H.assignAbility("L",2,{kind="macro",id="Missing"}))
H.openEditor("G",2); press(H.editor.more)
for _,row in ipairs(H.editor.menuRows) do
    if row:IsVisible() and row.caption:GetText()=="Swap assignment" then press(row); break end
end
assert(H.editor.transfer and H.editor.transfer.kind=="swap"); press(editorKey("L"))
local queued={}
C_Timer.After=function(_,fn) queued[#queued+1]=fn end
nativeCursor("item",117); press(H.editor.choose)
assert(assigned("G",2)==flame and assigned("L",2).id=="Missing" and env.cursor[2]==117 and H.editor.transfer)
ClearCursor(); env.event("CURSOR_CHANGED"); press(H.editor.choose)
assert(not assigned("G",2) and assigned("L",2)==flame and H.displacedAbility(nil).id=="Missing")
press(editorKey("L"),"OnReceiveDrag"); assert(assigned("L",2)==flame and H.displacedAbility(nil).id=="Missing")
C_Timer.After=timer; for _,fn in ipairs(queued) do fn() end
press(editorKey("B")); assert(assigned("B",2).id=="Missing" and not H.hasDropPayload())

-- A failed commit restores both occupied keys without handing out a copy.
assert(H.assignAbility("G",2,ice)); H.refreshEditor()
press(editorKey("G"),"OnDragStart"); assert(env.cursor[4]==ice.id)
assert(not editorKey("G").displayAction and not editorKey("G").icon.tex)
H.apply=function() H.apply=apply; return nil,"Rebuild failed." end
press(editorKey("L"),"OnReceiveDrag")
assert(assigned("G",2).id==ice.id and assigned("L",2).id==flame.id and not H.isDraggingAbility() and not env.cursor)
assert(editorKey("G").displayAction.id==ice.id and editorKey("G").icon.tex)

-- Both native drop events can fire for one release. The second must leave
-- the replaced spell on the cursor, and Escape discards only that spell.
H.refreshEditor()
press(editorKey("G"),"OnDragStart")
local queued={}
C_Timer.After=function(_,fn) queued[#queued+1]=fn end
press(editorKey("L"),"OnReceiveDrag"); press(editorKey("G"),"OnDragStop"); press(editorKey("L"))
assert(not assigned("G",2) and assigned("L",2).id==ice.id and env.cursor[4]==flame.id)
C_Timer.After=timer; for _,fn in ipairs(queued) do fn() end
escape(); assert(not assigned("G",2) and assigned("L",2).id==ice.id and not env.cursor)

-- A macro that has since disappeared is still removable.
assert(H.assignAbility("L",2,{kind="macro",id="Missing"})); H.refreshEditor()
press(editorKey("L"),"OnDragStart"); assert(not env.cursor and H.isDraggingAbility())
assert(not editorKey("L").displayAction and not editorKey("L").icon.tex)
rightClick(); assert(not assigned("L",2) and not H.isDraggingAbility())
press(view(1).arrange); start("H",1); H.db.layout="tartarus"; assert(H.apply())
assert(not H.arranging and H.char.assignments.keyboard.H[1].id==810 and not H.record("K1")[1])
print("Passed spellbook and picker swaps, chained placements, occupied-drop rollback, native arrange cursors, moves and swaps, off-layer right-click removal, protected drops, Escape and combat interruption.")
