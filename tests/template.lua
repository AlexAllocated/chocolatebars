-- Optional source-level integration with an exported Blizzard SecureTemplates.lua.
local export=assert(arg[1],"Pass the path to the client's exported SecureTemplates.lua")
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local function lookup(f,prefix,name,suffix)
    if not name then return f.attrs[prefix] end
    for _,key in ipairs({prefix..name..suffix,"*"..name..suffix,prefix..name.."*","*"..name.."*",name}) do
        if f.attrs[key]~=nil then return f.attrs[key] end
    end
end
function GetFrameMetatable() return {__index={GetAttribute=lookup}} end
local keydown,modified=false,nil
local getCVar=GetCVarBool
function GetCVarBool(name) return name=="ActionButtonUseKeyDown" and keydown or getCVar(name) end
function IsModifiedClick(name)
    return name==modified or (name=="MOUSEOVERCAST" and GetModifiedClick(name)=="SHIFT" and IsShiftKeyDown())
end
function UnitCanAttack() return false end
function UnitCanAssist() return true end
function SpellCanTargetItem() return false end
function SpellCanTargetItemID() return false end
local results={}
function CastSpellByID(id,unit) results[#results+1]={kind="spell",id=id,unit=unit} end
function securecallfunction(fn,...) return fn(...) end
function RunMacro(name) results[#results+1]={kind="macro",id=name} end
function SecureCmdItemParse(name) return name end
C_Item.IsEquippableItem=function() return false end
function SecureCmdUseItem(name,bag,slot,unit) results[#results+1]={kind="item",id=name,unit=unit} end
dofile(export)
H.reindexMacros()
local b=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
H.initSecureButton(b)
local cases={{kind="spell",id=42},{kind="spell",id=99},{kind="item",id=77},false,{kind="macro",id="Buff"},false,false,false}
for n,l in ipairs(H.layers) do H.setAction(b,l.prefix,cases[n] or nil) end
local count=0
for _,edge in ipairs({true,false}) do
    keydown=edge
    for n=1,8 do
        env.mods=n-1
        local expected=cases[n]
        for _,route in ipairs({"keyboard","mouse"}) do
            local prior=#results
            for _,down in ipairs({true,false}) do
                env.dispatch(b,"LeftButton",down,route=="keyboard",route=="mouse")
            end
            if expected then
                assert(#results==prior+1)
                assert(results[#results].kind==expected.kind)
                assert(results[#results].id==(expected.kind=="item" and "item:77" or expected.id))
            else assert(#results==prior) end
            count=count+1
        end
    end
end
env.mods=1
for _,case in ipairs({{"SELFCAST","player"},{"FOCUSCAST","focus"}}) do
    modified=case[1]; env.dispatch(b,"LeftButton",false,true)
    assert(results[#results].unit==case[2] and results[#results].id==99); count=count+1
end
modified=nil
for n,l in ipairs(H.layers) do H.setAction(b,l.prefix,cases[2]) end
for n=1,8 do
    env.mods=n-1; env.dispatch(b,"LeftButton",false,false,true)
    assert(results[#results].id==99); count=count+1
end
-- Model the pre-existing F -> action-bar slot, dispatching the effective button
-- through the exported template on both edges just as for a keyboard click.
env.mods=0
env.movementBindings.ACTIONBUTTON12={"F","F12"}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; assert(H.apply())
env.slots[12]={kind="spell",id=99}
local function pressF(expected)
    local prior=#results
    local binding=env.overrides.F
    if binding then
        for _,down in ipairs({true,false}) do
            env.dispatch(binding.target,binding.button,down,true,false)
        end
    elseif GetBindingAction("F",false)=="ACTIONBUTTON12" then
        CastSpellByID(env.slots[12].id)
    end
    if expected then assert(#results==prior+1 and results[#results].id==expected)
    else assert(#results==prior) end
    count=count+1
end
pressF(99)
env.cursor={"spell",1,"spell",810}
assert(H.receiveCursor("F",1)); assert(not env.cursor)
for _,edge in ipairs({true,false}) do keydown=edge; pressF(810) end
H.db.enabled=false; assert(H.apply()); pressF(99)
H.db.enabled=true; assert(H.apply()); pressF(810)
assert(H.assignAbility("F",1,nil)); pressF(99)
assert(table.concat({GetBindingKey("ACTIONBUTTON12")}," ")=="F F12")
assert(not env.nativeWrites and not next(env.savedBindings)); env.event("UPDATE_BINDINGS"); pressF(99)
-- A roster with arbitrary spell IDs and a form in slot 2. When supplied, use
-- the client's actual stance click handler; only the game engine is simulated.
local forms={3401,3402}
local activeForm
function GetNumShapeshiftForms() return #forms end
function GetShapeshiftFormInfo(index)
    local id=forms[index]
    if id then return id+100,activeForm==id,true,id end
end
local selections=0
function CastShapeshiftForm(index)
    selections=selections+1
    if activeForm==forms[index] then activeForm=nil else activeForm=forms[index] end
    env.event("UPDATE_SHAPESHIFT_FORM")
end
if arg[2] then
    dofile(arg[2]); StanceBar={Select=StanceBarMixin.Select}
    QuickKeybindButtonTemplateMixin={QuickKeybindButtonOnClick=function() end}
    function KeybindFrames_InQuickKeybindMode() return false end
end
for i=1,2 do
    _G["StanceButton"..i]={
        GetID=function() return i end, GetChecked=function() return false end, SetChecked=function() end,
        HasAccessConstraints=function() return false end, HasAnyForbiddenAspects=function() return false end,
        Click=function(self,button)
            if arg[2] then StanceButtonMixin.StanceButtonMixin_OnClick(self,button,false)
            else CastShapeshiftForm(self:GetID()) end
        end,
    }
end
local normalTexture=C_Spell.GetSpellTexture
C_Spell.GetSpellTexture=function(id)
    if activeForm==id then return id+100,id+100,id+200 end
    return normalTexture(id)
end
env.event("UPDATE_SHAPESHIFT_FORMS")
env.cursor={"spell",1,"spell",3402}; assert(H.receiveCursor("F",1))
local hud
for _,tile in ipairs(env.frames) do
    if tile.protected and tile.key and tile.key.id=="F" and tile:IsShown() and tile.parent.parent:IsShown() then hud=tile; break end
end
assert(hud and hud.attrs.clickbutton1==StanceButton2)
local target=env.overrides.F.target
assert(target.attrs["*clickbutton1"]==StanceButton2 and not target.attrs["*spell1"])
local function click(button,keyboard)
    for _,edge in ipairs({true,false}) do env.dispatch(button,"LeftButton",edge,keyboard,not keyboard) end
end
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
for _,edge in ipairs({true,false}) do
    keydown=edge
    for _,keyboard in ipairs({true,false}) do
        local prior=selections
        click(keyboard and target or hud,keyboard)
        assert(activeForm==3402 and hud.icon.tex==3602 and hud.activeGlow.activeValue==true)
        click(keyboard and target or hud,keyboard)
        assert(not activeForm and hud.icon.tex==3502 and hud.activeGlow.activeValue==false and selections==prior+2)
        count=count+2
    end
end
forms={3402,3401}; env.event("UPDATE_SHAPESHIFT_FORMS")
assert(H.pending and target.attrs["*clickbutton1"]==StanceButton2)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(env.overrides.F.target.attrs["*clickbutton1"]==StanceButton1 and hud.attrs.clickbutton1==StanceButton1)
C_Spell.GetBaseSpell=function(id) return id==6402 and 3402 or id end
assert(H.put("F",1,{kind="spell",id=6402})); assert(H.apply()); assert(hud.attrs.clickbutton1==StanceButton1)
StanceButton1.HasAccessConstraints=function() return true end
assert(H.apply()); assert(hud.attrs.clickbutton1==nil and hud.attrs.spell1==6402)

-- Switching an assigned key to an ordinary spell clears both delegate attributes.
-- A localized, rank-qualified identifier follows a replacement which appears in
-- combat, while a different spell with the same name must retain its numeric ID.
local replacement
C_Spell.GetSpellName=function(id) return id==4501 and "Test spell" or "Ambiguous" end
C_Spell.GetSpellSubtext=function(id) return id==4501 and "Rank 1" or "" end
C_Spell.GetSpellIDForSpellIdentifier=function(name)
    if name=="Test spell(Rank 1)" then return replacement or 4501 end
    return 9999
end
C_Spell.GetOverrideSpell=function(id) return id==4501 and replacement or id end
function CastSpellByName(name,unit) CastSpellByID(C_Spell.GetSpellIDForSpellIdentifier(name),unit) end
assert(H.put("F",1,{kind="spell",id=4501})); assert(H.apply())
assert(not hud.attrs.clickbutton1 and hud.attrs.spell1=="Test spell(Rank 1)")
assert(not env.overrides.F.target.attrs["*clickbutton1"])
env.combat=true; replacement=4502
local secretActive=C_Spell.GetSpellDisplayCount(4502)
C_Spell.IsActiveSpell=function() return secretActive end
env.event("SPELL_UPDATE_ICON"); assert(hud.displaySpellID==4502 and rawequal(hud.activeGlow.activeValue,secretActive))
pressF(4502)
env.combat=false
assert(H.put("F",1,{kind="spell",id=8501})); assert(H.apply())
assert(hud.attrs.spell1==8501); pressF(8501)
-- Run the actual pre-click snippet into Blizzard's action dispatch. The
-- default and two form pages use three distinct protected action types.
assert(H.put("F",2,{kind="spell",id=7001}))
assert(H.put("F",1,{kind="item",id=77},3402))
assert(H.put("F",1,{kind="macro",id="Buff"},3401))
assert(H.put("G",1,{kind="spell",id=7011},3401))
assert(H.put("H",1,{kind="spell",id=8501}))
assert(H.put("H",1,false,3402))
assert(H.apply())
local function tile(id,fixed)
    for v in pairs(H.editMode.handles) do
        if v.root:IsShown() and env.legacyWidgetID(v)==fixed then
            for _,t in ipairs(v.tiles) do if t:IsShown() and t.key.id==id then return t end end
        end
    end
end
local function verify(button,keyboard,kind,id)
    local prior=#results
    click(button,keyboard)
    if kind then
        assert(#results==prior+1 and results[#results].kind==kind and results[#results].id==id)
    else assert(#results==prior) end
    count=count+1
end
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
for _,edge in ipairs({true,false}) do
    keydown=edge
    for slot,expected in pairs({[0]={"spell",8501},{"item","item:77"},{"macro","Buff"}}) do
        env.stanceSlot=slot; env.mods=0; env.event("UPDATE_SHAPESHIFT_FORM")
        assert(hud.displayAction.kind==expected[1])
        verify(env.overrides.F.target,true,expected[1],expected[2])
        verify(hud,false,expected[1],expected[2])
        verify(env.overrides.G.target,true,slot==2 and "spell" or nil,7011)
        verify(tile("H"),false,slot~=1 and "spell" or nil,8501)
        env.mods=1; env.event("MODIFIER_STATE_CHANGED")
        verify(env.overrides["SHIFT-F"].target,true,"spell",7001)
        verify(hud,false,"spell",7001)
    end
end
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
-- The same key has eight defaults, two independent form pages and an
-- explicit empty. Switch forms without rebuilding any protected attributes.
do
    for n=2,#H.layers do
        if n>2 then assert(H.put("F",n,{kind="spell",id=7000+n})) end
        assert(H.put("F",n,{kind="spell",id=7200+n},3402))
    end
    assert(H.put("F",2,false,3401))
    assert(H.apply())
    env.combat=true
    for _,edge in ipairs({true,false}) do
        keydown=edge
        for n=2,#H.layers do
            env.mods=n-1; env.event("MODIFIER_STATE_CHANGED")
            for slot=0,2 do
                env.stanceSlot=slot; env.event("UPDATE_SHAPESHIFT_FORM")
                local expected=slot==1 and 7200+n or n==2 and 7001 or 7000+n
                if slot==2 and n==2 then expected=nil end
                assert((hud.displayAction and hud.displayAction.id)==expected)
                verify(env.overrides[H.layers[n].prefix:upper().."F"].target,true,expected and "spell",expected)
                verify(hud,false,expected and "spell",expected)
            end
        end
    end
    env.combat=false
    for n=2,#H.layers do
        if n>2 then assert(H.put("F",n,nil)) end
        assert(H.put("F",n,nil,3402))
    end
    assert(H.put("F",2,nil,3401))
end
env.stanceSlot=1; env.widgetLayout(H,true); assert(H.apply())
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
verify(tile("F",1),false,"item","item:77")
verify(tile("F",2),false,"spell",7001)
-- Removing the item override stages the restored Base spell in combat and
-- both native click paths pick it up once the secure buttons are rebuilt.
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(H.assignAbility("F",1,nil,3402))
verify(env.overrides.F.target,true,"item","item:77")
verify(tile("F",1),false,"item","item:77")
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
verify(env.overrides.F.target,true,"spell",8501)
verify(tile("F",1),false,"spell",8501)
assert(H.assignAbility("F",1,{kind="item",id=77},3402))
-- Mix Shift and Ctrl on a secondary widget. Mouse clicks use the
-- shown layer even on the dimmed widget, including Base stance actions.
local group=H.viewSettings(H.db.layout)
H.toggleWidgetLayer(group,group.widgets[2],3)
assert(H.put("F",3,{kind="spell",id=7301}))
assert(H.put("F",5,{kind="spell",id=7501}))
assert(H.put("F",2,{kind="item",id=82},3402))
assert(H.put("F",3,{kind="spell",id=8301},3402))
assert(H.apply())
env.combat=true
for n=1,#H.layers do
    env.mods=n-1; env.event("MODIFIER_STATE_CHANGED")
    local primary,side=tile("F",1),tile("F",2)
    local baseShown=(n==2 or n==3) and 1 or n
    local secondaryShown=n==3 and 3 or 2
    assert(primary.displayLayer==baseShown and side.displayLayer==secondaryShown)
    if baseShown==1 then verify(primary,false,"item","item:77")
    elseif baseShown==5 then verify(primary,false,"spell",7501)
    else verify(primary,false,nil) end
    if secondaryShown==3 then verify(side,false,"spell",8301)
    else verify(side,false,"item","item:82") end
end
env.combat=false; env.mods=1
assert(H.put("F",2,nil,3402) and H.put("F",3,nil,3402))
assert(H.put("F",1,{kind="spell",id=3401},3402)); assert(H.apply())
local prior=selections
click(tile("F",1),false)
assert(selections==prior+1 and activeForm==3401)
count=count+1
-- Press a ChocolateBars key while a different party member is under the cursor.
-- Feed the secure wrapper's unit into the client's spell/item dispatch, on
-- both click edges and with changing dispositions during combat.
local hovered="party2"
local selected="party1"
function UnitExists(unit) return unit~="mouseover" or hovered~=nil end
function UnitHasVehicleUI() return false end
function UnitCanAssist(_,unit) return unit~="mouseover" or hovered=="party2" end
function UnitCanAttack(_,unit) return unit=="mouseover" and hovered=="enemy" end
local getName,getRank,resolve=C_Spell.GetSpellName,C_Spell.GetSpellSubtext,C_Spell.GetSpellIDForSpellIdentifier
C_Spell.GetSpellName=function(id) return id==9101 and "Party Blessing" or getName(id) end
C_Spell.GetSpellSubtext=function(id) return id==9101 and "Rank 1" or getRank(id) end
C_Spell.GetSpellIDForSpellIdentifier=function(name) return name=="Party Blessing(Rank 1)" and 9101 or resolve(name) end
C_Spell.IsSpellHelpful=function(value) return value=="Party Blessing(Rank 1)" or value==9103 end
C_Spell.IsSpellHarmful=function(value) return value==9102 or value==9103 end
C_Item.IsHelpfulItem=function(value) return value=="item:77" end
C_Item.IsHarmfulItem=function() return false end
env.stanceSlot=0; env.mods=0; env.widgetLayout(H,false)
for layer,a in ipairs({{kind="spell",id=9101},{kind="spell",id=9102},{kind="item",id=77},{kind="macro",id="Buff"}}) do
    assert(H.put("B",layer,a))
end
assert(H.put("B",1,{kind="spell",id=9103},3401) and H.apply())
local function mouseover(enabled)
    env.mouseoverEnabled=enabled
    CVarCallbackRegistry.callbacks.enableMouseoverCast()
end
local function checkCast(layer,kind,id,unit)
    env.mods=layer-1; env.event("MODIFIER_STATE_CHANGED")
    local target=assert(env.overrides[H.layers[layer].prefix:upper().."B"]).target
    local view=assert(tile("B",type(H.viewSettings(H.db.layout).widgets[1].id)=="number" and layer or nil))
    for _,button in ipairs({target,view}) do
        verify(button,button==target,kind,id)
        local result=results[#results]
        assert(result.unit==unit,("Expected %s, got %s for %s"):format(tostring(unit),tostring(result.unit),tostring(id)))
        assert(button:GetAttribute("unit")==nil,"mouseover unit leaked into a later click")
        if unit=="mouseover" then assert(hovered and hovered~=selected) end
    end
end
mouseover(true)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
for _,edge in ipairs({true,false}) do
    keydown=edge; hovered="party2"
    checkCast(1,"spell",9101,"mouseover")
    checkCast(2,"spell",9102,nil)
    checkCast(3,"item","item:77","mouseover")
    checkCast(4,"macro","Buff",nil)
    hovered="enemy"
    checkCast(1,"spell",9101,nil)
    checkCast(2,"spell",9102,"mouseover")
    hovered=nil; checkCast(1,"spell",9101,nil)
end
-- The stance action determines whether the hover is eligible.
env.stanceSlot=2; env.event("UPDATE_SHAPESHIFT_FORM"); hovered="enemy"
checkCast(1,"spell",9103,"mouseover")
env.stanceSlot=0; env.event("UPDATE_SHAPESHIFT_FORM")
hovered="party2"; modified="SELFCAST"; checkCast(1,"spell",9101,"mouseover")
hovered="enemy"; checkCast(1,"spell",9101,"player")
modified="FOCUSCAST"; checkCast(1,"spell",9101,"focus"); modified=nil
mouseover(false)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
hovered="party2"; checkCast(1,"spell",9101,nil)
-- A configured mouseover modifier applies to the chosen layer's payload.
env.mouseoverModifier="SHIFT"; mouseover(true); env.event("UPDATE_BINDINGS")
checkCast(1,"spell",9101,nil)
hovered="enemy"; checkCast(2,"spell",9102,"mouseover")
env.widgetLayout(H,true); assert(H.apply()); checkCast(2,"spell",9102,"mouseover")
env.mouseoverModifier="NONE"; env.event("UPDATE_BINDINGS")
hovered="party2"; checkCast(1,"spell",9101,"mouseover")
-- While Arrange is unlocked, the editing surface takes both taps and drags.
-- Physical hotkeys continue to dispatch to their independent secure buttons.
H.setArranging(true)
local function arrangeClick(tile)
    if tile.dropTarget:IsVisible() then
        tile.dropTarget.scripts.OnClick(tile.dropTarget,"LeftButton")
    else
        for _,down in ipairs({true,false}) do env.dispatch(tile,"LeftButton",down,false,true) end
    end
end
for _,useKeyDown in ipairs({true,false}) do
    keydown=useKeyDown
    for layer,spell in ipairs({9101,9102}) do
        env.mods=layer-1; env.event("MODIFIER_STATE_CHANGED")
        local tile=H.hudAnchor("B",layer)
        local prior=#results
        assert(tile.dropTarget:IsVisible())
        arrangeClick(tile); assert(#results==prior)
        click(env.overrides[layer==1 and "B" or "SHIFT-B"].target,true)
        assert(#results==prior+1 and results[#results].id==spell)
    end
end
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
local from,to=H.hudAnchor("B",1),H.hudAnchor("L",1)
assert(from.dropTarget.dragButton=="LeftButton" and not to.displayAction)
local prior=#results
from.dropTarget.scripts.OnDragStart(from.dropTarget)
env.mouseFoci={}; from.dropTarget.scripts.OnDragStop(from.dropTarget)
assert(to.dropTarget:IsVisible() and H.isDraggingAbility())
arrangeClick(to)
assert(#results==prior and H.record("L")[1].id==9101 and not H.record("B")[1])
arrangeClick(to); assert(#results==prior)
H.setArranging(false)
assert(not to.dropTarget:IsVisible())
arrangeClick(to); assert(#results==prior+1 and results[#results].id==9101)
print("Verified Arrange blocks HUD casting on Base and Shift, preserves hotkeys and placement, and restores mouse casting on lock.")
print(("Passed %d dispatch scenarios through exported secure template (%s)."):format(count,export))

-- A real native keypress gets isKeyPress=true. The client action handler owns
-- repeat and release, including an empowered press when ordinary casts use key-up.
local native=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
native.GetID=function() return 0 end
native.CalculateAction=SecureActionButtonMixin.CalculateAction
native:SetAttribute("action",170); native:SetAttribute("type","action")
native:SetAttribute("typerelease","actionrelease")
env.slots[170]={kind="spell",id=42}
local bar=CreateFrame("Frame","MultiBar7",UIParent)
native.action=170; bar.actionButtons={[2]=native}
C_Spell.IsPressHoldReleaseSpell=function(id) return id==42 end
local held=false
local getCurrentCVar=GetCVarBool
function GetCVarBool(name) return (name=="ActionButtonUseKeyHeldSpell" and held) or getCurrentCVar(name) end
SaveMacro=function() end
SpellFlyout={Hide=function() end}
local edges={}
function UseAction(slot,unit,button,keyPress) edges[#edges+1]={"down",slot,keyPress,unit} end
function ReleaseAction(slot) edges[#edges+1]={"up",slot} end
local plan={{action={kind="spell",id=42}}}
for _,empowered in ipairs({true,false}) do
    held=not empowered; keydown=not empowered
    H.prepareNativeSlots(plan)
    assert(H.nativeSpellSlot(42)==170)
    native:SetAttribute("pressAndHoldAction",empowered)
    wipe(edges)
    for _,down in ipairs({true,false}) do SecureActionButton_OnClick(native,"LeftButton",down,true,true) end
    assert(#edges==2 and edges[1][1]=="down" and edges[1][2]==170 and edges[1][3]==true)
    assert(edges[2][1]=="up" and edges[2][2]==170)
end
print("Verified held and empowered native keyboard press/release through the exported secure action handler.")


-- Physical HUD clicks resolve the live native page after combat starts.
function UnitIsFriend() return true end
function SpellIsTargeting() return false end
C_ActionBar.IsHelpfulAction=function(slot) return slot==121 end
local main=CreateFrame("Button","ActionButton1",UIParent)
main.GetEffectiveAttribute=function() return nil end
local override=CreateFrame("Frame","OverrideActionBar",UIParent); override:Hide()
local veh=CreateFrame("Button","OverrideActionBarButton1",override)
veh.GetEffectiveAttribute=function() return 16 end
C_ActionBar.GetActionBarPage=function() return 11 end
env.mods=0; env.combat=false; env.temporary=false; held=false; keydown=false
assert(H.put("1",1,{kind="spell",id=99})); assert(H.apply())
local key=H.hudAnchor("1",1)
key.GetID=function() return 0 end; key.CalculateAction=SecureActionButtonMixin.CalculateAction
env.combat=true; env.temporary=true
wipe(edges); env.dispatch(key,"LeftButton",false,false,true)
assert(#edges==1 and edges[1][2]==121 and edges[1][4]=="mouseover")
override:Show(); wipe(edges); env.dispatch(key,"LeftButton",false,false,true)
assert(#edges==1 and edges[1][2]==181)
env.temporary=false; env.dispatch(key,"LeftButton",false,false,true); assert(results[#results].id==99)
print("Verified HUD mouse dispatch on possession and skinned override pages, followed by normal casting.")

-- Fresh native links use Blizzard's secure slot dispatcher for HUD clicks.
-- Leave the physical shortcut entirely native, including its down/up behavior.
env.combat=false; override:Hide(); env.mods=0
assert(H.put("1",1,nil))
SetBinding("1","ACTIONBUTTON1")
SetBinding("SHIFT-1","MULTIACTIONBAR7BUTTON2")
GetActionButtonForID=function(n)
    if override:IsShown() then return _G["OverrideActionBarButton"..n] end
    return _G["ActionButton"..n]
end
local livePage=1
C_ActionBar.GetActionBarPage=function() return livePage end
main.CalculateAction=function() return (livePage-1)*12+1 end
veh.CalculateAction=function() return 181 end
env.slots[1]={kind="spell",id=810}; env.slots[121]={kind="spell",id=812}
env.slots[181]={kind="spell",id=813}
H.refreshNativeBindings(); assert(H.apply())
assert(not env.overrides["1"] and not env.overrides["SHIFT-1"])
local function clickSlot(slot)
    wipe(edges); env.dispatch(key,"LeftButton",false,false,true)
    assert(#edges==1 and edges[1][2]==slot,"wrong mirrored slot "..slot)
end
clickSlot(1)
-- A linked Base slot is a fallback. Form overrides, even intentional
-- blanks, take precedence over it. Vehicles still take precedence over both.
assert(H.put("1",1,{kind="spell",id=7011},3402))
assert(H.put("1",1,false,3401) and H.apply())
env.combat=true
env.stanceSlot=1; env.event("UPDATE_SHAPESHIFT_FORM")
assert(key.displayAction.id==7011)
wipe(edges); verify(key,false,"spell",7011); assert(#edges==0)
verify(env.overrides["1"].target,true,"spell",7011)
env.temporary=true; clickSlot(1); env.temporary=false
env.stanceSlot=2; env.event("UPDATE_SHAPESHIFT_FORM")
wipe(edges); verify(key,false); assert(#edges==0)
env.stanceSlot=0; env.event("UPDATE_SHAPESHIFT_FORM"); clickSlot(1)
env.combat=false
assert(H.put("1",1,nil,3401) and H.put("1",1,nil,3402) and H.apply())
-- Shift+1 has its own native slot. A form can replace that slot or link
-- to a different one without stealing the unmodified key.
assert(H.put("1",2,{kind="spell",id=7011},3402))
assert(H.assignNative("1",2,"ACTIONBUTTON1",3401))
key=H.hudAnchor("1",2)
key.GetID=function() return 0 end; key.CalculateAction=SecureActionButtonMixin.CalculateAction
env.combat=true; env.mods=1; env.stanceSlot=1; env.event("UPDATE_SHAPESHIFT_FORM")
wipe(edges); verify(key,false,"spell",7011); assert(#edges==0)
verify(env.overrides["SHIFT-1"].target,true,"spell",7011)
env.stanceSlot=2; env.event("UPDATE_SHAPESHIFT_FORM")
clickSlot(1)
env.combat=false; env.stanceSlot=0; env.mods=0
assert(H.put("1",2,nil,3401) and H.put("1",2,nil,3402) and H.apply())
assert(not env.overrides["SHIFT-1"])
key=H.hudAnchor("1",1)
print("Verified form-specific spells, shortcuts and empty keys over inherited action slots.")
-- The same physical button can change pages while a player is holding it.
main:SetAttribute("pressAndHoldAction",true)
env.combat=true; wipe(edges)
env.dispatch(key,"LeftButton",true,true,false)
livePage=11; env.event("ACTIONBAR_PAGE_CHANGED")
env.dispatch(key,"LeftButton",false,true,false)
assert(#edges==2 and edges[1][2]==1 and edges[2][1]=="up" and edges[2][2]==1)
env.combat=false; main:SetAttribute("pressAndHoldAction",false)
env.combat=true; livePage=11; env.event("ACTIONBAR_PAGE_CHANGED"); clickSlot(121)
assert(key.nativeSlot==121 and edges[1][4]=="mouseover")
override:Show(); env.event("UPDATE_OVERRIDE_ACTIONBAR"); clickSlot(181); assert(key.nativeSlot==181)
override:Hide(); env.mods=1; env.event("MODIFIER_STATE_CHANGED")
key=H.hudAnchor("1",2)
key.GetID=function() return 0 end; key.CalculateAction=SecureActionButtonMixin.CalculateAction
clickSlot(170)
env.mods=2; env.event("MODIFIER_STATE_CHANGED"); wipe(edges)
key=H.hudAnchor("1",3)
key.GetID=function() return 0 end; key.CalculateAction=SecureActionButtonMixin.CalculateAction
env.dispatch(key,"LeftButton",false,false,true)
assert(#edges==0 and not key.displayAction)
print("Verified native linked HUD clicks, mouseover, page changes in combat, fixed multibar slots and exact modifier isolation.")

-- Feed an existing lower-rank mapping through the client's mouse and keyboard
-- secure dispatch after the trainer replaces the old spellbook slot.
env.combat=false; env.mods=0; env.stanceSlot=0; livePage=1
local oldName,oldText,oldResolve=C_Spell.GetSpellName,C_Spell.GetSpellSubtext,C_Spell.GetSpellIDForSpellIdentifier
local roarName="Demoralizing Roar"
C_Spell.GetSpellName=function(id) return (id==99 or id==1735) and roarName or oldName(id) end
C_Spell.GetSpellSubtext=function(id) return id==99 and "Rank 1" or id==1735 and "Rank 2" or oldText(id) end
C_Spell.GetSpellIDForSpellIdentifier=function(name) return name==roarName.."(Rank 2)" and 1735 or oldResolve(name) end
C_SpellBook.GetSpellBookSkillLineInfo=function() return {name="Druid",itemIndexOffset=0,numSpellBookItems=1} end
C_SpellBook.GetSpellBookItemInfo=function() return {itemType=Enum.SpellBookItemType.Spell,spellID=1735,name=roarName,subName="Rank 2"} end
C_SpellBook.IsSpellKnown=function(id) return id==1735 end
H.db.autoUpgradeRanks=false
assert(H.put("V",1,{kind="spell",id=99}))
env.event("SPELLS_CHANGED")
for _,edge in ipairs({true,false}) do
    keydown=edge
    verify(env.overrides.V.target,true,"spell",1735)
    verify(H.hudAnchor("V",1),false,"spell",1735)
end
print("Verified repaired Demoralizing Roar casts Rank 2 through Blizzard mouse and keyboard dispatch on either click edge.")

-- Right-click uses the exported click delegate. A rank row must dispatch
-- by exact ID even if the client resolves a spell name to a different rank.
do
    C_SpellBook.GetSpellBookSkillLineInfo=function() return {name="Druid",itemIndexOffset=0,numSpellBookItems=2} end
    C_SpellBook.GetSpellBookItemInfo=function(i)
        return {itemType=Enum.SpellBookItemType.Spell,spellID=i==1 and 99 or 1735,name=roarName,subName="Rank "..i}
    end
    C_SpellBook.IsSpellKnown=function(id) return id==99 or id==1735 end
    H.db.autoUpgradeRanks=true
    assert(H.put("V",1,{kind="spell",id=1735},forms[1]))
    assert(H.put("V",1,{kind="item",id=77},forms[2]))
    env.event("SPELLS_CHANGED")
    local tile=H.hudAnchor("V",1)
    local launch=assert(tile.attrs.clickbutton2)
    local formLaunch=assert(tile.attrs["clickbutton-CBForm"..forms[1].."Ranks"])
    for _,delegate in ipairs({launch,formLaunch}) do
        function delegate:HasAccessConstraints() return false end
        function delegate:HasAnyForbiddenAspects() return false end
        function delegate:Click(button) self:flyoutPre(button,false) end
    end
    local panel=launch:GetFrameRef("panel")
    local row=panel.cells[2]
    env.combat=true
    for _,edge in ipairs({true,false}) do
        keydown=edge
        local prior=#results
        for _,down in ipairs({true,false}) do env.dispatch(tile,"MiddleButton",down,false,true) end
        assert(not panel:IsVisible() and #results==prior)
        for _,down in ipairs({true,false}) do env.dispatch(tile,"RightButton",down,false,true) end
        assert(panel:IsVisible() and panel.anchor==tile and #results==prior)
        -- A secure GetPoint can lose the relative frame. Dismissal must
        -- still recognize the same key and leave its assignment untouched.
        local getPoint=panel.GetPoint
        panel.GetPoint=function() return nil end
        for _,down in ipairs({true,false}) do env.dispatch(tile,"RightButton",down,false,true) end
        panel.GetPoint=getPoint
        assert(not panel:IsShown() and not H.openRankPanel() and #results==prior, "second right-click should close ranks")
        for _,down in ipairs({true,false}) do env.dispatch(tile,"RightButton",down,false,true) end
        assert(panel:IsVisible() and panel.source.key=="V" and #results==prior)
        for _,down in ipairs({true,false}) do
            local button,message=row:flyoutPre("LeftButton",down)
            env.dispatch(row,button,down,false,true)
            row:flyoutPost(button,down,message)
        end
        assert(not panel:IsVisible() and #results==prior+1 and results[#results].id==99)
        verify(tile,false,"spell",1735)
        verify(env.overrides.V.target,true,"spell",1735)
    end
    -- A form with an item must never inherit the rank menu from Base.
    for _,slot in ipairs({2,1}) do
        env.stanceSlot=slot; env.event("UPDATE_SHAPESHIFT_FORM")
        local prior=#results
        for _,down in ipairs({true,false}) do env.dispatch(tile,"RightButton",down,false,true) end
        assert(panel:IsVisible()==(slot==1) and #results==prior)
    end
    assert(panel.source.stance==forms[1])
    for _,down in ipairs({true,false}) do env.dispatch(tile,"RightButton",down,false,true) end
    assert(not panel:IsVisible())
    env.stanceSlot=0; env.event("UPDATE_SHAPESHIFT_FORM")
    env.combat=false
    launch:Click("RightButton")
    row.scripts.OnClick(row,"RightButton",false)
    verify(tile,false,"spell",99)
    verify(env.overrides.V.target,true,"spell",99)
    print("Verified secure rank selection, exact one-off casts in combat, pinning and ordinary mouse and keyboard dispatch.")
end

-- A real click runs a preloaded target, focus or fixed macro exactly once,
-- even in combat, and never dispatches through a stale modifier attribute.
do
    local calls={}
    local function remember(kind,id) calls[#calls+1]=kind.." "..id end
    function TargetUnit(unit) remember("target",unit) end
    function FocusUnit(unit) remember("focus",unit) end
    function CursorHasItem() return false end
    C_Macro={RunMacroText=function(text) remember("macro",text) end}
    local button=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
    H.initSecureButton(button)
    H.setAction(button,"",nil,nil,"TARGETSELF")
    H.setAction(button,"shift-",nil,nil,"FOCUSTARGET")
    H.setAction(button,"ctrl-",nil,nil,"TARGETNEARESTENEMY")
    H.setAction(button,"alt-",nil,nil,"MOVEFORWARD")
    env.combat=true
    for _,edge in ipairs({true,false}) do
        keydown=edge; wipe(calls)
        for _,mods in ipairs({0,1,2,4}) do env.mods=mods; click(button,false) end
        assert(table.concat(calls,",")=="target player,focus target,macro /targetenemy",table.concat(calls,","))
    end
    env.combat=false
    print("Verified combat shortcut dispatch through the exported secure action handler.")
end

-- Use the client's own outfit handler and macro dispatch, with a different
-- action on each modifier. Index zero is valid and differs from clearing.
do
    local calls={}
    C_Macro={RunMacroText=function(text) calls[#calls+1]=text end}
    C_PetJournal={}
    Constants={TransmogOutfitDataConsts={CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID=17}}
    C_TransmogOutfitInfo={
        GetOutfitInfo=function(id) return {name="Test",playerFacingOutfitIndex=id==32 and 0 or 4} end,
        ClearOutfit=function() calls[#calls+1]="clear" end,
        ChangeToOutfit=function(index,toggle) assert(toggle); calls[#calls+1]="toggle "..index end,
    }
    local pet="BattlePet-0-0000000A1234"
    local button=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
    H.initSecureButton(button)
    H.setAction(button,"",{kind="macro",id="Buff"})
    H.setAction(button,"",{kind="battlepet",id=pet})
    H.setAction(button,"shift-",{kind="outfit",id=0})
    H.setAction(button,"shift-",{kind="outfit",id=87})
    H.setAction(button,"ctrl-",assert(H.specialAssignment("spell",17)))
    H.setAction(button,"alt-",{kind="outfit",id=32})
    for _,edge in ipairs({true,false}) do
        keydown=edge
        for _,keyboard in ipairs({true,false}) do
            wipe(calls)
            for _,mods in ipairs({0,1,2,4}) do env.mods=mods; click(button,keyboard) end
            assert(table.concat(calls,",")=="/summonpet "..pet..",toggle 4,clear,toggle 0",table.concat(calls,","))
        end
    end
    print("Verified pet and outfit clicks and keypresses through the exported secure action handler.")
end

-- A page/modifier transition after an empowered press must release the same action.
do
    env.mods=0; env.temporary=false; env.combat=false
    keydown=false
    C_Spell.IsPressHoldReleaseSpell=function(id) return id==42 end
    local button=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
    H.initSecureButton(button)
    button.GetID=function() return 0 end
    button.CalculateAction=SecureActionButtonMixin.CalculateAction
    env.slots[170]={kind="spell",id=42}
    H.setAction(button,"",{kind="slot",id=170})
    H.setAction(button,"shift-",{kind="slot",id=121})
    wipe(edges)
    env.combat=true
    env.dispatch(button,"LeftButton",true,true,false)
    env.mods=1
    env.dispatch(button,"LeftButton",false,true,false)
    assert(#edges==2 and edges[1][1]=="down" and edges[2][1]=="up" and edges[1][2]==170 and edges[2][2]==170)
    env.mods=0; env.combat=false
    local calls={}
    C_Macro={RunMacroText=function(text) calls[#calls+1]=text end}
    H.setAction(button,"",{kind="petaction",id=501})
    H.setAction(button,"shift-",{kind="petaction",id="PET_FOLLOW"})
    for _,edge in ipairs({true,false}) do
        keydown=edge; wipe(calls)
        env.combat=true; env.mods=0
        for _,down in ipairs({true,false}) do env.dispatch(button,"MiddleButton",down,false,true) end
        env.mods=1
        for _,down in ipairs({true,false}) do env.dispatch(button,"LeftButton",down,false,true) end
        assert(#calls==2 and calls[1]=="/petautocasttoggle "..C_Spell.GetSpellName(501) and calls[2]=="/petfollow",table.concat(calls,","))
        env.combat=false
    end
    print("Verified empowered release after layer change, middle-click autocast and combat orders.")
end
