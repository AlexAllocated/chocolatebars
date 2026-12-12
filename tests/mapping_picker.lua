local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={TOGGLESHEATH={"Z","F8"},TOGGLEUI={"ALT-Z"},TOGGLEAUTORUN={"NUMLOCK"},
    TOGGLECURRENCY={},MOVEFORWARD={"W","UP"},TOGGLEWORLDMAP={"M"},HOUSING_TOGGLEEDITOR={},CUSTOM_VOICE={}}
for i=1,14 do env.movementBindings["ACTIONBUTTON"..i]={} end
env.bindingLabels={TOGGLESHEATH="Sheathe/Unsheathe",TOGGLEUI="Toggle User Interface",
    TOGGLEAUTORUN="Toggle Auto Run",TOGGLECURRENCY="Currency",MOVEFORWARD="Move Forward"}
-- An addon's literal binding category can also be the name of its global namespace.
_G.PickerTestAddon={}
_G.BINDING_HEADER_MOVEMENT="Movement Keys"
env.bindingCategories={TOGGLESHEATH="PickerTestAddon",MOVEFORWARD="BINDING_HEADER_MOVEMENT",TOGGLECURRENCY={}}
env.bindingContexts={HOUSING_TOGGLEEDITOR="housing"}; env.customBindings={CUSTOM_VOICE=true}
env.bags[0]={{itemID=77,stackCount=3,iconFileID=120}}; env.bags[5]={{itemID=77,stackCount=2,iconFileID=120},{itemID=88,stackCount=1,iconFileID=222}}
env.bags[-1]={{itemID=99,stackCount=4,iconFileID=101}}
env.itemNames={[77]="Healing Potion",[88]="Copper Ore",[99]="In The Bank"}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; assert(H.apply())
local E=H.editor
local function press(b) b.scripts.OnClick(b) end
local function choose(id,n,tab)
    H.openEditor(id,n)
    assert(E.choose.enabled and E.choose.caption:GetText()=="Choose Mapping" and not E.role)
    press(E.choose); press(E.mappingTabs[tab])
end
local function search(query)
    E.search:SetText(query); E.search.scripts.OnTextChanged(E.search)
    return E.mappingRows[1]
end
local function keys(cmd)
    return table.concat(env.movementBindings[cmd]," ")
end
choose("J",2,2); assert(E.pickerTitle:GetText():find("Shift",1,true))
local row=search("character"); assert(row.option.id=="Buff" and row.option.group=="Character macro")
press(row); assert(H.record("J")[2].kind=="macro" and env.overrides["SHIFT-J"].target.attrs["*macro1"]=="Buff")
choose("J",1,2); env.duplicateMacro=true; env.event("UPDATE_MACROS")
row=search("Heal"); assert(not row.enabled and row.option.disabled)
E.search.scripts.OnEnterPressed(); assert(E.picker:IsShown() and not H.record("J")[1])
env.duplicateMacro=false; env.event("UPDATE_MACROS"); assert(row.enabled)
press(E.mappingTabs[3]); assert(#E.catalog==2 and not E.inputError)
row=search("potion"); assert(row.option.detail=="5 in bags" and row.icon.tex==120)
press(row); assert(H.record("J")[1].kind=="item" and env.overrides.J.target.attrs["*item1"]=="item:77")
choose("J",1,3); row=search("Ore"); env.bags[5][2]=nil
press(row); assert(E.picker:IsShown() and E.pickerHint:GetText():find("no longer",1,true))
env.bags[0]={}; env.bags[5]={}; env.event("BAG_UPDATE_DELAYED")
search(""); assert(not E.mappingRows[1]:IsShown() and E.pageText:GetText()=="No items in your bags.")
press(E.mappingTabs[4]); assert(#E.catalog==22 and E.next.enabled and E.previous.enabled==false)
press(E.next); assert(E.previous.enabled)
assert(search("CUSTOM_VOICE").option.disabled)
assert(search("pickertestaddon").option.id=="TOGGLESHEATH")
assert(search("movement keys").option.id=="MOVEFORWARD")
assert(not search("table:").option)
search("currency"); assert(E.mappingPage==1 and row.option.detail=="Unbound" and row.icon.tex==H.ui.media.."Bindings")
-- Picking a native command replaces the selected HandCaster mapping. Another layer survives.
env.bindingSet=2
press(row); assert(keys("TOGGLECURRENCY")=="J" and env.savedBindings[2].TOGGLECURRENCY[1]=="J")
assert(not H.record("J")[1] and H.record("J")[2].kind=="macro" and not env.overrides.J)
H.db.enabled=false; assert(H.apply() and not next(env.overrides) and GetBindingAction("J",false)=="TOGGLECURRENCY")
H.db.enabled=true; assert(H.apply())
choose("Z",5,4); row=search("run"); press(row)
assert(keys("TOGGLEAUTORUN")=="NUMLOCK ALT-Z" and keys("TOGGLEUI")=="" and keys("TOGGLESHEATH")=="Z F8")
assert(H.live.records.Z.native[5]=="TOGGLEAUTORUN")
choose("J",1,4); row=search("sheathe"); press(row)
assert(E.slotPrompt:IsShown() and E.replaceButtons[1].caption:GetText()=="Replace Z")
assert(keys("TOGGLECURRENCY")=="J" and keys("TOGGLESHEATH")=="Z F8")
press(E.replaceButtons[2]); assert(keys("TOGGLESHEATH")=="Z J" and keys("TOGGLECURRENCY")=="")
choose("M",1,4); press(search("sheathe")); press(E.replaceButtons[1])
assert(keys("TOGGLESHEATH")=="M J" and keys("TOGGLEWORLDMAP")=="" and not E.picker:IsShown())
-- A failed save restores the command's primary/alternate and the destination's previous owner.
choose("J",1,4); env.failSave=true; press(search("Currency"))
assert(E.picker:IsShown() and E.pickerHint:GetText():find("could not save"))
assert(keys("TOGGLECURRENCY")=="" and keys("TOGGLESHEATH")=="M J" and env.savedBindings[2].TOGGLESHEATH[2]=="J")
-- What was previously a control type is now a real WoW movement command.
choose("R",1,4); press(search("move forward")); press(E.replaceButtons[2])
assert(keys("MOVEFORWARD")=="W R" and H.live.records.R.move=="MOVEFORWARD")
H.openEditor("R",1); assert(not E.choose.enabled and not E.drop.enabled)
-- Selecting a Base WoW command clears its stance variants, with advance notice in the picker.
H.record("K")[1]={kind="spell",id=812}; H.record("K").stances={[42]={kind="spell",id=810}}
choose("K",1,4); assert(E.pickerHint:GetText():find("stance overrides",1,true))
press(search("Currency")); assert(not H.record("K").stances and not H.record("K")[1] and keys("TOGGLECURRENCY")=="K")
-- Context-specific commands only replace shortcuts in the same WoW context.
choose("K",1,4); press(search("HOUSING_TOGGLEEDITOR"))
assert(keys("HOUSING_TOGGLEEDITOR")=="K" and keys("TOGGLECURRENCY")=="K")
env.activeContext="housing"; env.event("UPDATE_BINDINGS"); assert(H.live.records.K.native[1]=="HOUSING_TOGGLEEDITOR")
env.activeContext=nil; env.event("UPDATE_BINDINGS"); assert(H.live.records.K.native[1]=="TOGGLECURRENCY")
-- Tartarus commands use the Synapse profile; keyboard click-only keys can capture from the picker.
H.db.layout="tartarus"; assert(H.apply())
choose("K2",1,4); assert(not E.bindInput:IsShown() and H.nativeMappingInput("K2",1)=="2")
press(search("Currency")); assert(keys("TOGGLECURRENCY")=="K 2" and H.live.records.K2.native[1]=="TOGGLECURRENCY")
H.db.layout="ansi"; assert(H.map("G",nil) and H.apply())
choose("G",1,4); assert(E.bindInput:IsShown() and not E.mappingRows[1].enabled)
press(E.bindInput); assert(E.capture:IsShown() and not E.picker:IsShown())
E.capture.scripts.OnKeyDown(E.capture,"F11"); press(E.confirmInput)
assert(E.picker:IsShown() and E.mappingType.id=="binding" and not E.inputError)
E.picker:Hide(); H.db.layout="tartarus"
assert(H.setMovement("K4","TURNLEFT") and H.apply())
H.openEditor("K4",1); assert(not E.drop.enabled); press(E.more)
for _,b in ipairs(E.menuRows) do if b:IsShown() and b.caption:GetText()=="Use WoW binding" then press(b); break end end
assert(E.choose.enabled and not H.record("K4").move)
choose("K4",1,3); env.combat=true; env.event("PLAYER_REGEN_DISABLED"); assert(not E.picker:IsShown())
print("Passed the four mapping categories, inventory and macro refresh, native shortcut slots, persistent binding sets, stance replacement, context isolation and fixed Tartarus inputs.")
