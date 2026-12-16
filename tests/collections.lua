local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end

local meta=getmetatable(UIParent)
local original=meta.__index
local methods={}
meta.__index=function(f,k) return methods[k] or original(f,k) end
function methods:SetFrameRef(k,v) self.refs=self.refs or {}; self.refs[k]=v end
function methods:GetFrameRef(k) return self.refs and self.refs[k] end
function methods:Execute(body) setfenv(assert(loadstring(body)),self.scope or {})() end
-- Run the actual popup snippets with a shared restricted environment per header.
local wrap=SecureHandlerWrapScript
function SecureHandlerWrapScript(b,script,header,before,after)
    if b.securePreClick or before:find('GetFrameRef("panel")',1,true) then
        header.scope=header.scope or {}
        local function compile(snippet)
            if not snippet then return end
            local fn=assert(loadstring("return function(self,button,down,message) "..snippet.." end"))()
            setfenv(fn,header.scope); return fn
        end
        b.flyoutPre,b.flyoutPost=compile(before),compile(after)
    else wrap(b,script,header,before,after) end
end
C_Flyout={GetNumFlyouts=function() return 1 end,GetFlyoutID=function() return 90 end,
    GetFlyoutInfo=function(id) if id==90 then return {name="Portals",isKnown=true,numSlots=2} end end,
    GetFlyoutTexture=function() return 234 end,
    GetFlyoutSlotInfo=function(_,i) return {isKnown=i==1,spellID=41+i,overrideSpellID=41+i} end}
C_EquipmentSet={GetEquipmentSetIDs=function() return {0} end,
    GetEquipmentSetInfo=function(id) if id==0 then return "Fishing",456,0,true end end,
    GetEquipmentSetID=function(name) if name=="Fishing" then return 0 end end}
C_ToyBox={GetNumFilteredToys=function() return 2 end,GetToyFromIndex=function(i) return 70+i end,
    GetToyInfo=function(id) return id,"Train",345 end}
function PlayerHasToy(id) return id==71 end
C_MountJournal={GetMountIDs=function() return {21,22} end,GetMountInfoByID=function(id)
    return "Raptor",500+id,789,false,true,0,false,false,nil,false,id==21
end}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN"); H.db.layout="left"; H.apply()
local rows=H.collectionRows(); assert(#rows==4)
assert(H.collectionAction("equipmentset","Fishing").id==0 and H.collectionAction("item",71).kind=="toy")
assert(not H.collectionAction("item",72))
H.openEditor("F",1); H.openMappingPicker()
local E=H.editor
E.mappingTabs[5].scripts.OnClick(E.mappingTabs[5])
E.search:SetText("Portals"); E.search.scripts.OnTextChanged(E.search)
local row=E.mappingRows[1]; assert(row.option.kind=="flyout"); row.scripts.OnClick(row)
assert(H.record("F")[1].kind=="flyout")
local target=env.overrides.F.target
local launch=target.attrs["*clickbutton1"]; assert(launch and launch.flyoutPre)
local anchor=launch:GetFrameRef("anchor"); assert(anchor.key.id=="F" and anchor:IsVisible())
local panel=launch:GetFrameRef("panel")
env.combat=true
launch:flyoutPre("LeftButton",false); assert(panel:IsShown() and panel:GetParent()==anchor)
assert(#panel.cells==1 and panel.cells[1].attrs["*spell1"]==42)
launch:flyoutPre("LeftButton",false); assert(not panel:IsShown())
launch:flyoutPre("LeftButton",false)
local child=panel.cells[1]
local _,message=child:flyoutPre("LeftButton",false)
child:flyoutPost("LeftButton",false,message); assert(not panel:IsShown())
env.combat=false
-- Preload the keyboard launcher on the key in the owning widget, even when
-- its default currently displays Shift and the flyout lives on Ctrl.
local group=H.viewSettings("left")
local side=H.addWidget("left")
H.toggleWidgetLayer(group,side,2); H.toggleWidgetLayer(group,side,3)
assert(H.put("F",3,{kind="flyout",id=90})); assert(H.apply())
local ctrlLaunch=env.overrides["CTRL-F"].target.attrs["*clickbutton1"]
local ctrlAnchor=ctrlLaunch:GetFrameRef("anchor")
assert(ctrlAnchor.widget.settings==side and ctrlAnchor.key.id=="F" and ctrlAnchor.displayLayer==2)
env.mods=2; env.event("MODIFIER_STATE_CHANGED")
assert(ctrlAnchor.displayLayer==3)
env.combat=true
ctrlLaunch:flyoutPre("LeftButton",false)
assert(panel:IsShown() and panel:GetParent()==ctrlAnchor)
ctrlLaunch:flyoutPre("LeftButton",false)
env.combat=false; env.mods=0; env.event("MODIFIER_STATE_CHANGED")
local previous
for _,a in ipairs({{"equipmentset","Fishing","equipmentset","Fishing"},{"item",71,"toy",71},{"mount",21,"spell",521}}) do
    env.cursor={a[1],a[2]}; assert(H.receiveCursor("G",1))
    local b=env.overrides.G.target
    assert(b.attrs["*type1"]==a[3] and b.attrs["*"..a[3].."1"]==a[4])
    if previous then
        assert(H.displacedAbility(H.cursorPayload())==previous)
        H.cancelAbilityDrag()
    end
    previous=H.record("G")[1]
end
-- Arrange uses collection pickup APIs for their real cursor payloads.
C_EquipmentSet.PickupEquipmentSet=function(id) env.cursor={"equipmentset",id} end
C_ToyBox.PickupToyBoxItem=function(id) env.cursor={"item",id} end
C_MountJournal.GetNumDisplayedMounts=function() return 2 end
C_MountJournal.GetDisplayedMountID=function(index) return 23-index end
C_MountJournal.Pickup=function(index) assert(index==2); env.cursor={"mount",21} end
Enum.SpellBookItemType.Flyout=2
local spellbookInfo=C_SpellBook.GetSpellBookItemInfo
C_SpellBook.GetSpellBookItemInfo=function(slot,bank)
    if slot==3 then return {itemType=2,actionID=90} end
    return spellbookInfo(slot,bank)
end
C_SpellBook.PickupSpellBookItem=function(slot,bank)
    assert(slot==3 and bank==Enum.SpellBookSpellBank.Player); env.cursor={"flyout",90}
end
for _,row in ipairs({{"equipmentset",0,"equipmentset"},{"toy",71,"item"},{"mount",21,"mount"},{"flyout",90,"flyout"}}) do
    local a={kind=row[1],id=row[2]}
    assert(H.assignAbility("G",1,a))
    H.startAbilityDrag({key={id="G"},displayAction=a,displayLayer=1})
    assert(env.cursor and env.cursor[1]==row[3] and env.cursor[2]==a.id)
    H.cancelAbilityDrag(); assert(not env.cursor and H.record("G")[1]==a)
end
C_SpellBook.GetSpellBookItemInfo=spellbookInfo

-- Explicit conditional display can refer to a different spell or item from /cast.
local oldInfo=GetMacroInfo
function GetMacroInfo(i)
    if i==139 then return "Buff",134400,"#showtooltip [mod:shift] item:71; Test Spell\n/cast Other" end
    return oldInfo(i)
end
local parse=SecureCmdOptionParse
function SecureCmdOptionParse(options)
    if options:find("Test Spell",1,true) then return env.mods==1 and "item:71" or "Test Spell" end
    return parse and parse(options)
end
C_Spell.GetSpellIDForSpellIdentifier=function(name) if name=="Test Spell" then return 800 end end
assert(H.put("G",1,{kind="macro",id="Buff"})); env.widgetLayout(H,true); assert(H.apply())
local base
for v in pairs(H.editMode.handles) do if env.legacyWidgetID(v)==1 then base=v end end
local g
for _,b in ipairs(base.tiles) do if b:IsShown() and b.key.id=="G" then g=b; break end end
assert(g.displaySpellID==800); g.scripts.OnEnter(g); assert(GameTooltip.tooltipSpell==800)
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
assert(g.displayItemID==71 and not g.displaySpellID and GameTooltip.tooltipItem==71)
print("Passed collection picker, secure keyboard flyouts and dismissal, owned toys/mounts, set ID zero, cursor dispatch and conditional macro icon/tooltip refresh.")

-- Screen-edge placement uses restricted frame handles even during combat.
env.combat=false
anchor.GetRect=function() return 50,UIParent:GetHeight()-40,32,32 end
H.closeFlyouts()
launch:flyoutPre("LeftButton",false)
assert(panel.point[1]=="TOPLEFT" and panel.point[3]=="BOTTOMLEFT")
assert(child.cd.duration and child.recharge.duration and child.icon.tex)
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id} end
env.combat=true; child.scripts.OnDragStart(child); assert(not env.cursor and panel:IsShown())
env.combat=false; child.scripts.OnDragStart(child)
assert(env.cursor[4]==42 and not panel:IsShown())
ClearCursor()
anchor.GetRect=function() return 50,5,32,32 end
launch:flyoutPre("LeftButton",false)
assert(panel.point[1]=="BOTTOMLEFT" and panel.point[3]=="TOPLEFT")
print("Verified flyout child pickup, combat-safe dragging, cooldowns and both screen edges.")
