local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={MOVEFORWARD={"W"},TOGGLEAUTORUN={"NUMLOCK","F9"},CUSTOM_VOICE={}}
env.customBindings={CUSTOM_VOICE=true}
env.bags[0]={{itemID=77,stackCount=2,iconFileID=123}}
C_EquipmentSet={GetEquipmentSetIDs=function() return {0} end,GetEquipmentSetInfo=function() return "Fishing",42,0,false end}
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo() return 3411,false,true,3411 end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="left"; assert(H.put("F",1,{kind="spell",id=810})); assert(H.apply())
H.openEditor("F",1)
local E=H.editor
local function click(b) b.scripts.OnClick(b) end
local function hover(f,owner)
    assert(f.scripts.OnEnter,"Missing hover handler for "..f.kind)
    f.scripts.OnEnter(f)
    assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==(owner or f))
    assert(type(GameTooltip.text)=="string" and #GameTooltip.text>0)
    assert(type(GameTooltip.detail)=="string" and #GameTooltip.detail>20 and GameTooltip.detail~=GameTooltip.text,GameTooltip.text)
    if f.kind=="Button" and not f:IsEnabled() then assert(f.motionWhileDisabled) end
    return GameTooltip.detail
end
local function leave(b)
    b.scripts.OnLeave(b)
    assert(not GameTooltip:IsShown())
end
-- A missing or blank caption should never discard the help or pass nil to WoW.
do
    local icon=CreateFrame("Button",nil,UIParent)
    local body="Open the selected bar in settings."
    H.ui.help(icon,nil,body)
    assert(hover(icon)==body and GameTooltip.text=="ChocolateBars")
    leave(icon)
    icon.caption=icon:CreateFontString(nil,"OVERLAY")
    icon.caption:SetText("")
    assert(hover(icon)==body and GameTooltip.text=="ChocolateBars")
    leave(icon)
end
-- The tooltip must describe the assigned rank even if both ranks display the
-- same override icon, or the spellbook search returns a higher-rank slot.
do
    local ranks={[812]="Rang 4"}
    local originalSubtext,originalOverride=C_Spell.GetSpellSubtext,C_Spell.GetOverrideSpell
    local originalFind=C_SpellBook.FindSpellBookSlotForSpell
    C_Spell.GetSpellSubtext=function(id) return ranks[id] end
    C_Spell.GetOverrideSpell=function(id) return id==810 and 812 or originalOverride(id) end
    local bookSlot=1
    C_SpellBook.FindSpellBookSlotForSpell=function(id)
        if id==810 then return bookSlot,Enum.SpellBookSpellBank.Player end
    end
    assert(H.put("F",2,{kind="spell",id=812}) and H.apply()); H.refreshEditor()
    local key=H.hudAnchor("F",1)
    assert(key.assignedSpellID==810 and key.displaySpellID==812)
    local lines={}
    local addLine=GameTooltip.AddLine
    function GameTooltip:AddLine(text,...) lines[#lines+1]=text; addLine(self,text,...) end
    local function shows(text) return table.concat(lines,"\n"):find(text,1,true) end
    key.scripts.OnEnter(key)
    assert(GameTooltip.tooltipSpell==810 and shows("Rank 2") and not shows("Rang 4"))
    GameTooltipTextRight1=GameTooltip:CreateFontString()
    GameTooltipTextRight1:SetText("Rank 2")
    lines={}; H.refreshKeyTooltip(); assert(not shows("Rank 2"))
    GameTooltipTextRight1=nil
    lines={}; bookSlot=3; env.event("SPELL_TEXT_UPDATE")
    assert(not shows("Rank 2") and not shows("Rang 4"))
    ranks[810]="Rang 2"; lines={}; env.event("SPELL_TEXT_UPDATE"); assert(shows("Rang 2"))
    H.setArranging(true); lines={}; key.dropTarget.scripts.OnEnter(key.dropTarget)
    assert(shows("Rang 2") and shows("Lock the bars to cast") and GameTooltip:GetOwner()==key.dropTarget)
    lines={}; env.mods=1; env.event("MODIFIER_STATE_CHANGED")
    assert(shows("Rang 4") and not shows("Rang 2"))
    leave(key.dropTarget); H.setArranging(false)
    env.mods=0; env.event("MODIFIER_STATE_CHANGED")
    env.cursor={"spell",0,0,812}; env.event("CURSOR_CHANGED"); lines={}
    key.dropTarget.scripts.OnEnter(key.dropTarget); assert(shows("Rang 2"))
    leave(key.dropTarget); ClearCursor(); env.event("CURSOR_CHANGED")
    local editorKey
    for _,b in ipairs(E.keys) do if b.key.id=="F" then editorKey=b; break end end
    H.carryDisplacedAbility({kind="spell",id=812})
    assert(hover(editorKey):find("Rang 2",1,true))
    H.cancelAbilityDrag()
    ranks[810]=nil; env.event("SPELL_TEXT_UPDATE"); assert(not GameTooltip.detail:find("Rang",1,true))
    leave(editorKey)
    GameTooltip.AddLine=addLine
    C_Spell.GetSpellSubtext,C_Spell.GetOverrideSpell=originalSubtext,originalOverride
    C_SpellBook.FindSpellBookSlotForSpell=originalFind
    assert(H.put("F",2,nil) and H.apply()); H.refreshEditor()
end
local function walk(root)
    -- The invisible popup backdrop dismisses the menu when clicked outside it.
    for _,f in ipairs(env.all) do
        local p=f
        while p and p~=root do p=p:GetParent() end
        if p and f:IsVisible() and f.mouseEnabled~=false and f~=E.popup and (f.kind=="Button" or f.kind=="EditBox" or f.kind=="Slider") then
            hover(f); leave(f)
        end
    end
end
local function menu(b,label)
    click(b)
    walk(E.menuBox)
    if not label then click(E.popup); return end
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() and row.caption:GetText()==label then click(row); return end
    end
    error("Missing menu choice "..label)
end
local function search(term)
    E.search:SetText(term); E.search.scripts.OnTextChanged(E.search)
    return E.mappingRows[1]
end

walk(E.body)
menu(E.scope); menu(E.layerChoice); menu(E.stanceChoice)
menu(E.more,"Vehicle / possession slot"); walk(E.menuBox); click(E.popup)
menu(E.more,"Copy assignment")
local copyHelp=hover(E.choose)
assert(copyHelp:find("empty key",1,true) and copyHelp:find("inherits Default Base",1,true))
menu(E.more,"Cancel copy")
assert(H.put("F",1,{kind="spell",id=812},3411)); H.apply()
menu(E.stanceChoice,H.stanceNames[3411]); menu(E.more); menu(E.stanceChoice,"Default Base")

H.openEditor("W",1)
assert(not E.choose:IsEnabled() and hover(E.choose):find("protected on Base",1,true))
assert(hover(E.drop):find("protected on Base",1,true))
H.openEditor("F",1)
click(E.mapping); walk(E.capture)
E.capture.scripts.OnKeyDown(E.capture,"F8"); walk(E.capture)
assert(hover(E.confirmInput):find("F8",1,true)); H.cancelCapture()

click(E.choose)
for _,tab in ipairs(E.mappingTabs) do click(tab); walk(E.picker) end
click(E.mappingTabs[4])
local row=search("CUSTOM_VOICE")
assert(not row:IsEnabled() and hover(row):find("custom binding",1,true))
search("TOGGLEAUTORUN")
assert(GameTooltip:GetOwner()==row and GameTooltip.text==row.option.name and not GameTooltip.detail:find("custom binding",1,true))
click(row); assert(E.slotPrompt:IsShown()); walk(E.slotPrompt)
assert(hover(E.replaceButtons[1]):find("NUMLOCK",1,true) and hover(E.replaceButtons[2]):find("F9",1,true))
E.picker:Hide()

H.db.layout="tartarus"; H.apply(); H.openEditor("PADNE",1); H.openMappingPicker("binding")
assert(not E.bindInput:IsVisible() and E.pickerHint:GetText()==H.diagonalHelp)
walk(E.picker); E.picker:Hide()

for _,layout in ipairs(H.layoutOrder) do
    click(E.globalTab); menu(E.device,layout=="tartarus" and "Tartarus V2" or H.layouts[layout].name)
    click(E.globalTab); walk(E.global)
    menu(E.flavorRow.choice)
    click(E.widgetTab); click(E.widgetRows[1]); walk(E.widgets); menu(E.styleTarget,"Shift layer"); menu(E.styleHost)
    click(E.layoutPage); walk(E.widgets)
end
click(E.globalTab); menu(E.device,"Left-hand keyboard"); walk(E.global); menu(E.bg)
for _,id in ipairs({"cues","effects","actions"}) do click(E.sectionButtons[id]); walk(E.global) end
click(E.enabled); assert(not E.nativeBars:IsEnabled()); hover(E.nativeBars)
click(E.enabled); click(E.controlTab); menu(E.scope)
local label
for _,f in ipairs(env.all) do
    if f:GetParent()==E.scope:GetParent() and f.text=="Mapping scope" then label=f end
end
assert(label and label.mouseMotion and hover(label,E.scope):find("Shared is selected",1,true))
leave(label)
hover(E.scope); GameTooltip:SetOwner(UIParent,"ANCHOR_RIGHT"); E.scope.scripts.OnLeave(E.scope)
assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==UIParent); GameTooltip:Hide()
hover(E.scope); hover(E.layerChoice); E.scope.scripts.OnLeave(E.scope)
assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==E.layerChoice)
E.layerChoice:Hide(); assert(not GameTooltip:IsShown()); E.layerChoice:Show()

env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
for v in pairs(H.editMode.handles) do
    if v.root:IsShown() then
        assert(hover(v.header):find("gold corner",1,true)); hover(v.arrange)
        assert(hover(v.settingsButton):find("ChocolateBars settings",1,true))
        hover(v.handle); v.handle.scripts.OnMouseDown(v.handle,"LeftButton")
        walk(v.tools); assert(hover(v.undo):find("enable Undo",1,true))
        click(v.larger); assert(GameTooltip.detail:find("before your most recent",1,true)); break
    end
end
print("Passed settings help for editor controls, devices, layers, popups, protected keys, search row reuse, disabled controls, label hover and Edit Mode.")
