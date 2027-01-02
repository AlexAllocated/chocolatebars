-- Reproduce both X workflows from the editor and exercise the visible buttons.
local env=dofile("tests/runtime.lua")
local locale=arg[1] or "enUS"
function GetLocale() return locale end
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local cat=3412
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo(slot) return 132115,env.stanceSlot==slot,true,cat end
function GetSpecialization() return 1 end
function GetSpecializationInfo() return 123 end
env.movementBindings={SITORSTAND={"X"},TOGGLEQUESTLOG={"L"},TOGGLEBACKPACK={"B"},MOVEFORWARD={"W","UP"},
    CUSTOM_VOICE={},HOUSING_TOGGLEEDITOR={}}
env.bindingLabels={SITORSTAND="Sit / descend",TOGGLEQUESTLOG="Toggle Quest Log",TOGGLEBACKPACK="Backpack"}
env.bindingContexts={HOUSING_TOGGLEEDITOR="housing"}
env.customBindings={CUSTOM_VOICE=true}
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local E=H.editor
local function press(b)
    assert(b:IsVisible() and b:IsEnabled())
    b.scripts.OnClick(b,"LeftButton")
end
local function option(label)
    press(E.more)
    for _,row in ipairs(E.menuRows) do
        if row:IsShown() and row.caption:GetText()==H.L(label) then press(row); return end
    end
    error(label)
end
local function search(query)
    E.search:SetText(query); E.search.scripts.OnTextChanged(E.search)
    return E.mappingRows[1]
end
local function binding(query)
    press(E.choose); press(E.mappingTabs[4])
    local row=search(query)
    assert(row.option and row.option.id==query)
    return row
end
local function inherited()
    assert(E.dropName:GetText()==H.L("Sit / descend") and E.choose:IsEnabled())
    assert(E.mappingHint:IsShown() and E.mappingHint:GetText()==H.L("Replacing movement requires confirmation."))
    assert(not env.overrides.X and not H.record("X").shortcuts)
end
local function untouched()
    assert(GetBindingAction("X",false)=="SITORSTAND" and GetBindingAction("L",false)=="TOGGLEQUESTLOG")
    assert(not next(env.savedBindings) and not env.nativeWrites)
end
H.openEditor("X",1); inherited()
assert(not H.assignNative("X",1,"TOGGLEQUESTLOG"))
assert(not H.put("X",1,{kind="spell",id=812}))
press(binding("TOGGLEQUESTLOG"))
assert(E.review:IsShown() and E.review.message:GetText():find(H.L("Sit / descend"),1,true) and E.review.message:GetText():find("Toggle Quest Log"))
assert(not E.search.focused)
local review=E.review
for _=1,10 do env.event("UPDATE_BINDINGS") end
assert(E.review==review and review:IsVisible() and not env.overrides.X)
press(E.review.cancel); inherited()
assert(E.picker:IsShown() and E.search.focused and E.search:GetText()=="TOGGLEQUESTLOG")
E.search.scripts.OnEnterPressed(E.search)
assert(E.review:IsShown())
E.review.scripts.OnKeyDown(E.review,"ESCAPE")
assert(not E.review:IsShown()); inherited()
press(E.mappingRows[1]); press(E.review.accept)
assert(not E.picker:IsShown() and not E.review:IsShown() and env.overrides.X.move=="TOGGLEQUESTLOG")
assert(E.choose:IsEnabled() and not E.mappingHint:IsShown() and E.dropName:GetText()=="Toggle Quest Log")
-- An existing local shortcut is immediately editable, with no extra prompt.
press(binding("TOGGLEBACKPACK"))
assert(not E.review:IsShown() and env.overrides.X.move=="TOGGLEBACKPACK")
option("Restore inherited binding"); inherited(); untouched()

-- Unbinding is an explicit account-wide operation. Recover X without losing the search.
option("Unbind physical input"); press(E.review.cancel); inherited()
option("Unbind physical input"); press(E.review.accept)
assert(E.choose:IsEnabled() and E.mappingHint:GetText()==H.L("Click only. Bind input for shortcuts.") and H.db.inputs.keyboard.X==false)
local row=binding("TOGGLEQUESTLOG")
assert(not row:IsEnabled() and E.bindInput:IsShown() and E.pickerHint:GetText()==H.L("Shortcuts need a physical input. Choose Bind input."))
press(E.bindInput); assert(E.capture:IsShown())
E.capture.scripts.OnKeyDown(E.capture,"X"); press(E.confirmInput)
assert(E.picker:IsShown() and E.search:GetText()=="TOGGLEQUESTLOG" and row:IsEnabled() and not E.bindInput:IsShown())
press(row); press(E.review.accept)
assert(env.overrides.X.move=="TOGGLEQUESTLOG")
option("Reset this control"); assert(E.review:IsShown()); press(E.review.cancel)
assert(env.overrides.X.move=="TOGGLEQUESTLOG"); option("Reset this control"); press(E.review.accept)
assert(H.db.inputs.keyboard.X==nil); inherited(); untouched()

-- A dormant spell masked by movement survives a replacement, undo and a failed apply.
local saved=H.record("X")
saved[1]={kind="spell",id=812}; saved[2]={kind="spell",id=810}
assert(H.apply()); H.openEditor("X",1)
press(E.drop); local spell=E.mappingRows[1].option.id; press(E.mappingRows[1])
assert(E.review:IsShown())
local apply=H.apply
H.apply=function() return nil,"Test failure" end
press(E.review.accept); H.apply=apply
assert(E.pickerHint:GetText()=="Test failure" and H.record("X")[1].id==812)
inherited()
press(E.mappingRows[1]); press(E.review.accept)
assert(H.record("X")[1].id==spell and H.record("X").underMovement.id==812 and H.record("X")[2].id==810)
assert(env.overrides.X.target and not H.isDraggingAbility())
option("Restore inherited binding"); inherited(); assert(H.record("X")[1].id==812)
untouched()

-- Do not apply a pending choice to another form, key, scope or binding.
press(binding("TOGGLEQUESTLOG"))
env.stanceSlot=1; env.event("UPDATE_SHAPESHIFT_FORM")
assert(not E.picker:IsShown() and not E.review:IsShown())
assert(not E.choose:IsEnabled() and E.mappingHint:GetText():find(H.F("Default {1}",H.layers[1].name),1,true))
env.stanceSlot=nil; env.event("UPDATE_SHAPESHIFT_FORM")
press(binding("TOGGLEQUESTLOG")); H.openEditor("W",1)
assert(not E.review:IsShown() and not env.overrides.W)
H.openEditor("X",1); inherited()
option("Reset this control"); H.char.mappingScope="spec"; H.selectMappingScope()
assert(not E.review:IsShown() and H.record("X")[2].id==810)
H.char.mappingScope="shared"; H.selectMappingScope(); H.refreshEditor()
press(binding("TOGGLEQUESTLOG"))
env.movementBindings.SITORSTAND={"X","DOWN"}; env.event("UPDATE_BINDINGS")
assert(not E.review:IsShown() and not E.picker:IsShown()); inherited()
press(binding("TOGGLEQUESTLOG"))
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not E.review:IsShown() and not E.picker:IsShown())
assert(not E.choose:IsEnabled() and not E.mapping:IsEnabled() and E.mappingHint:GetText()==H.L("Choose a mapping after combat."))
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); inherited()
assert(E.mapping:IsEnabled())
-- Context-specific commands must not displace ordinary movement outside the context.
press(binding("HOUSING_TOGGLEEDITOR")); press(E.review.accept)
assert(not env.overrides.X)
env.activeContext="housing"; env.event("UPDATE_BINDINGS")
assert(env.overrides.X.move=="HOUSING_TOGGLEEDITOR")
env.activeContext=nil; env.event("UPDATE_BINDINGS")
assert(not env.overrides.X)
option("Restore inherited binding"); inherited(); untouched()

-- The full keyboard keeps its inspector below the canvas and uses the same bank.
H.db.layout="ansi"; assert(H.apply()); H.openEditor("X",1); inherited()
assert(E.mappingHint:GetWidth()==171)
press(binding("TOGGLEQUESTLOG")); press(E.review.accept)
assert(env.overrides.X.move=="TOGGLEQUESTLOG")
option("Clear this layer"); press(E.review.cancel)
assert(env.overrides.X.move=="TOGGLEQUESTLOG")
option("Clear this layer"); press(E.review.accept)
assert(H.record("X")[2].id==810); inherited()
-- Physical conflicts show a correction alongside Choose Mapping. Recapturing
-- an unused key recovers the control without clearing the other assignment.
assert(H.map("F","Q") and H.apply()); H.openEditor("Q",1)
assert(not E.choose:IsEnabled() and E.mappingHint:GetText()==H.L("Rebind to an unused input."))
press(E.mapping); E.capture.scripts.OnKeyDown(E.capture,"F10"); press(E.confirmInput)
assert(E.choose:IsEnabled() and H.db.inputs.keyboard.Q=="F10" and H.db.inputs.keyboard.F=="Q")
-- Modifier inputs, diagonals and held wheel movement explain their restrictions.
assert(H.map("Z","LSHIFT") and H.apply()); H.openEditor("Z",1)
assert(not E.choose:IsEnabled() and E.mappingHint:GetText()==H.L("Rebind the modifier first."))
H.db.layout="tartarus"; assert(H.apply()); H.openEditor("PADNE",1)
assert(not E.choose:IsEnabled() and E.mappingHint:GetText()==H.L("Map the two directions separately."))
H.openEditor("WU",1)
row=binding("MOVEFORWARD"); assert(not row:IsEnabled() and row.option.reason and row.detail:GetText()==H.L("Needs a key or button"))
assert(search("TOGGLEQUESTLOG"):IsEnabled())
print(locale.." passed protected X replacements, undo, input recovery, scope, form, combat, context, rollback and restriction messages.")
