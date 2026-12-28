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
row=search("Heal"); assert(row.enabled and row.option.scope=="account")
assert(H.macro("Heal","character").index==139 and not H.macro("Heal"))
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
-- Commands use this device's mapping bank. Both saved WoW slots are read-only.
env.bindingSet=2
press(row); assert(keys("TOGGLECURRENCY")=="" and env.overrides.J.move=="TOGGLECURRENCY")
assert(not H.record("J")[1] and H.record("J")[2].kind=="macro")
H.db.enabled=false; assert(H.apply() and not next(env.overrides) and GetBindingAction("J",false)=="")
H.db.enabled=true; assert(H.apply() and env.overrides.J.move=="TOGGLECURRENCY")
choose("Z",5,4); row=search("run"); press(row)
assert(keys("TOGGLEAUTORUN")=="NUMLOCK" and keys("TOGGLEUI")=="ALT-Z" and keys("TOGGLESHEATH")=="Z F8")
assert(H.live.records.Z.native[5]=="TOGGLEUI" and H.cellBinding(H.live.records.Z,5)=="TOGGLEAUTORUN")
choose("J",1,4); row=search("sheathe"); press(row)
assert(not E.picker:IsShown() and keys("TOGGLESHEATH")=="Z F8" and env.overrides.J.move=="TOGGLESHEATH")
choose("M",1,4); press(search("sheathe"))
assert(keys("TOGGLEWORLDMAP")=="M" and env.overrides.M.move=="TOGGLESHEATH")
-- A failed rebuild restores the destination and preserves WoW's saved set.
choose("J",1,4)
local apply=H.apply; H.apply=function() H.apply=apply; return nil,"Failed" end
press(search("Currency"))
assert(E.picker:IsShown() and E.pickerHint:GetText()=="Failed")
assert(env.overrides.J.move=="TOGGLESHEATH" and keys("TOGGLESHEATH")=="Z F8" and not next(env.savedBindings))
-- An explicitly placed movement command remains editable.
choose("R",1,4); press(search("move forward"))
assert(keys("MOVEFORWARD")=="W UP" and H.live.records.R.move=="MOVEFORWARD" and env.overrides.R.move=="MOVEFORWARD")
H.openEditor("R",1); assert(E.choose.enabled and E.drop.enabled)
H.record("K")[1]={kind="spell",id=812}; H.record("K").stances={[42]={kind="spell",id=810}}
-- Editing the layer default preserves even overrides for an unavailable form.
choose("K",1,4)
press(search("Currency")); assert(H.record("K").stances[42].id==810 and not H.record("K")[1] and env.overrides.K.move=="TOGGLECURRENCY")
-- An inactive contextual mapping leaves the normal device route usable.
choose("K",1,4); press(search("HOUSING_TOGGLEEDITOR"))
assert(keys("HOUSING_TOGGLEEDITOR")=="" and env.overrides.K.move=="TOGGLECURRENCY")
env.activeContext="housing"; env.event("UPDATE_BINDINGS"); assert(env.overrides.K.move=="HOUSING_TOGGLEEDITOR")
env.activeContext=nil; env.event("UPDATE_BINDINGS"); assert(env.overrides.K.move=="TOGGLECURRENCY")
-- Tartarus commands use the Synapse profile; keyboard click-only keys can capture from the picker.
H.db.layout="tartarus"; assert(H.apply())
choose("K2",1,4); assert(not E.bindInput:IsShown() and H.nativeMappingInput("K2",1)=="2")
press(search("Currency")); assert(keys("TOGGLECURRENCY")=="" and env.overrides["2"].move=="TOGGLECURRENCY" and not env.nativeWrites)
H.db.layout="ansi"; assert(H.map("G",nil) and H.apply())
choose("G",1,4); assert(E.bindInput:IsShown() and not E.mappingRows[1].enabled)
press(E.bindInput); assert(E.capture:IsShown() and not E.picker:IsShown())
E.capture.scripts.OnKeyDown(E.capture,"F11"); press(E.confirmInput)
assert(E.picker:IsShown() and E.mappingType.id=="binding" and not E.inputError)
E.picker:Hide(); H.db.layout="tartarus"
assert(H.setMovement("K4","TURNLEFT") and H.apply())
H.openEditor("K4",1); assert(not E.drop.enabled); press(E.more)
for _,b in ipairs(E.menuRows) do if b:IsShown() and b.caption:GetText()=="Restore inherited binding" then press(b); break end end
assert(E.choose.enabled and not H.record("K4").move)
choose("K4",1,3); env.combat=true; env.event("PLAYER_REGEN_DISABLED"); assert(not E.picker:IsShown())
print("Passed the four mapping categories, inventory and macro refresh, device shortcuts, unchanged binding sets, stance preservation, context isolation and fixed Tartarus inputs.")
