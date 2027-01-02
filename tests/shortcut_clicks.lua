local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={
    QUESTTOGETHER_PARTY_LOG={"G"},TOGGLEBACKPACK={"B"},TOGGLEQUESTLOG={"SHIFT-B"},TOGGLEUI={"ALT-Z"},TOGGLEAUTORUN={"R"},
    MOVEFORWARD={"W","UP"},TOGGLESHEATH={"Z"},TARGETSELF={"F"},TARGETNEARESTENEMY={"SHIFT-F"},
    ASSISTTARGET={"CTRL-F"},RAIDTARGET2={"ALT-F"},FOCUSTARGET={"T"},SITORSTAND={"SHIFT-S"},
    UNKNOWN_ADDON_BINDING={"X"},CAMERAZOOMIN={"Q"},TOGGLEWORLDMAP={"M"},
    TOGGLEBAG1={"Y"},TOGGLECHARACTER0={"C"},TOGGLESPELLBOOK={"P"},OPENCHATSLASH={"U"},
    TOGGLECOLLECTIONSTOYBOX={"O"},TOGGLEGAMEMENU={"A"},
}
local calls={}
-- Forbidden even when its target is harmless. A pcall would swallow a
-- normal Lua error, so also count attempts to use the protected API.
local forbidden=0
function RunBinding() forbidden=forbidden+1; error("ADDON_ACTION_FORBIDDEN") end
function ToggleSheath()
    if env.failed then error("unavailable") end
    calls[#calls+1]="TOGGLESHEATH"
end
function ToggleBackpack() calls[#calls+1]="TOGGLEBACKPACK"; return false end
function ToggleQuestLog() calls[#calls+1]="TOGGLEQUESTLOG" end
function ToggleWorldMap() calls[#calls+1]="TOGGLEWORLDMAP" end
function ToggleBag(i) calls[#calls+1]="bag"..i end
function SetUIVisibility(visible) assert(visible==false); calls[#calls+1]="hide" end
function ToggleCharacter(tab) calls[#calls+1]=tab end
CharacterFrame={ToggleTokenFrame=function(self) assert(self==CharacterFrame); calls[#calls+1]="TOGGLECURRENCY" end}
function ToggleAutoRun() calls[#calls+1]="auto" end
function CameraZoomIn(step) assert(step==1); calls[#calls+1]="zoom" end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; env.widgetLayout(H,true); assert(H.apply())
local function key(id,n) return (assert(H.hudAnchor(id,n or 1),id)) end
local function click(b,expected)
    local before=#calls
    b.scripts.OnClick(b,"LeftButton",true)
    b.scripts.OnClick(b,"LeftButton",false)
    if expected then assert(#calls==before+1 and calls[#calls]==expected,b.key.id)
    else assert(#calls==before,b.key.id) end
end
local function hover(b)
    GameTooltip.detail=nil
    b.scripts.OnEnter(b)
    local text=GameTooltip.detail
    b.scripts.OnLeave(b)
    return text
end
local function feedback(text)
    assert(H.editor.toastText and H.editor.toastText:GetText()==text,text)
end
click(key("B"),"TOGGLEBACKPACK")
click(key("B",2),"TOGGLEQUESTLOG")
click(key("R"),"auto"); click(key("Q"),"zoom")
click(key("Z"),"TOGGLESHEATH")
env.mods=4; env.event("MODIFIER_STATE_CHANGED"); click(key("Z",5),"hide")
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
click(key("Y"),"bag4"); click(key("C"),"PaperDollFrame")
ChatFrameUtil={OpenChat=function(s) calls[#calls+1]=s end}
click(key("U"),"/")
COLLECTIONS_JOURNAL_TAB_INDEX_TOYS=3
function ToggleCollectionsJournal(tab) calls[#calls+1]="collection"..tab end
click(key("O"),"collection3")
assert(hover(key("B"))=="Left-click to use this shortcut.")
local function unsupported(b,t)
    local text="Keyboard only. Press "..t.."."
    assert(hover(b)==text,GameTooltip.detail)
    click(b); feedback(text)
end
unsupported(key("G"),"G")
QuestTogether={HandleKeybinding=function(self,action)
    assert(self==QuestTogether)
    calls[#calls+1]=action
end}
assert(hover(key("G"))=="Left-click to use this shortcut.")
click(key("G"),"party_log")
assert(H.assignNative("V",1,"QUESTTOGETHER_PARTY_LOG"))
click(key("V"),"party_log")
assert(env.overrides.V.move=="QUESTTOGETHER_PARTY_LOG" and not env.nativeWrites)
assert(H.restoreInherited("V",1) and not env.overrides.V)
unsupported(key("W"),"W")
unsupported(key("S",2),"Shift+S")
unsupported(key("X"),"X")
unsupported(key("A"),"A")
unsupported(key("P"),"P")
PlayerSpellsUtil={ToggleSpellBookFrame=function() calls[#calls+1]="book" end}
click(key("P"),"book")
local sheath=ToggleSheath; ToggleSheath=nil
unsupported(key("Z"),"Z"); ToggleSheath=sheath
env.failed=true; click(key("Z")); feedback("Keyboard only. Press Z."); env.failed=nil
-- Arrange and carrying a payload must not trigger UI actions.
H.setArranging(true); click(key("B"))
assert(key("B").dropTarget:IsVisible())
H.setArranging(false); env.cursor={"item",117}; click(key("B")); env.cursor=nil
-- Secure targets are installed for every physical modifier, including
-- inactive bars that have a fixed displayed layer. No extra Lua call.
local f=key("F")
assert(f.attrs.type1=="target" and f.attrs.unit1=="player")
local shift=key("F",2)
assert(shift.attrs.type1=="macro" and shift.attrs.macrotext1=="/targetenemy")
click(f); click(shift)
assert(hover(f)=="Left-click to use this shortcut." and hover(shift)=="Left-click to use this shortcut.")
assert(not H.secureShortcut("CLICK ChocolateBarsInput1:LeftButton"))
_G.SomeNumber=7
assert(not H.secureShortcut("CLICK SomeNumber:LeftButton"))
assert(H.secureShortcut("UNKNOWN_ADDON_BINDING")==nil)
assert(H.secureShortcut("CLICK NoSuchButton:LeftButton")==nil)
assert(H.secureShortcut("MACRO Buff")=="macro" and H.secureShortcut("SPELL Heal")=="spell")
local t=key("T"); assert(t.attrs.type1=="focus" and t.attrs.unit1=="target")
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
click(key("B"),"TOGGLEBACKPACK")
click(key("G")); feedback("In combat, use G.")
click(key("M")); feedback("In combat, use M.")
assert(hover(key("M"))=="In combat, use M.")
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
-- Remapping cannot leave stale click actions, targets or macro text behind.
assert(H.assignAbility("F",1,{kind="spell",id=810}))
assert(f.attrs.type1=="spell" and not f.attrs.unit1)
assert(H.assignNative("F",2,"TOGGLECURRENCY"))
assert(shift.attrs.type1=="" and not shift.attrs.macrotext1)
click(shift,"TOGGLECURRENCY")
assert(H.assignAbility("B",1,{kind="item",id=117})); click(key("B"))
assert(forbidden==0,"Shortcuts must never call RunBinding")
print("Verified click routes, key-only hints, independent modifier bars, combat, cursor safety and secure attribute cleanup.")
