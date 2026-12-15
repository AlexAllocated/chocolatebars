local env=dofile("tests/runtime.lua")
local H={}
for line in io.lines("chocolatebars.toc") do if line:match("%.lua$") then assert(loadfile(line))("chocolatebars",H) end end
local spellTypes={Spell=1,FutureSpell=2,Flyout=3,PetAction=4}
Enum.SpellBookItemType=spellTypes
local status={NotMissing=1,MissingFromAllBars=2,OnDisabledActionBar=4}
ActionButtonUtil={ActionBarActionStatus=status,OverrideStatusForUnplacedSpell=function(s) return s end}
C_ActionBar.IsHighestSpellRank=function(spell) return spell~=819 end
if arg[2] then dofile(arg[2]) end
local function slots(kind)
    return function(id)
        local matches={}
        for slot,action in pairs(env.slots) do if action.kind==kind and action.id==id then matches[#matches+1]=slot end end
        return matches
    end
end
C_ActionBar.FindSpellActionButtons=slots("spell")
C_ActionBar.FindFlyoutActionButtons=slots("flyout")
C_ActionBar.FindPetActionButtons=slots("petaction")
C_ActionBar.GetPetActionPetBarIndices=function() return {1} end
C_ActionBar.GetActionText=function(slot) return env.slots[slot].name end
C_PetInfo={IsPetActionPassive=function() return false end}
C_Spell.IsAutoAttackSpell=function(id) return id==6603 end
C_Spell.IsRangedAutoAttackSpell=function() return false end
C_Spell.IsSpellPassive=function(id) return id==817 end
C_Spell.GetBaseSpell=function(id) return id==8810 and 810 or id end

SpellSearchUtil={GetActionbarStatusForSpellBookItemInfo=function(info) return info.nativeStatus end}
if arg[1] then
    function CreateAnchor(...) return {...} end
    function CreateFromMixins(m) return CopyTable(m) end
    dofile(arg[1])
else
    SpellBookItemMixin={}
    function SpellBookItemMixin:HasValidData() return self.elementData and self.spellBookItemInfo end
    function SpellBookItemMixin:UpdateActionBarStatus()
        if not self:HasValidData() then return end
        self.actionBarStatus=not self.spellGrabbed and not self.inClickBindMode and self.elementData.showActionBarStatus
            and self.spellBookItemInfo.nativeStatus or status.NotMissing
        self:UpdateActionBarAnim()
    end
    function SpellBookItemMixin:UpdateActionBarAnim()
        local anim=self.Button.ActionBarHighlight.Anim
        if self.actionBarStatus==status.MissingFromAllBars then anim:PlaySynced() else anim:Stop() end
    end
end
local secureHook=hooksecurefunc
local hookCount=0
function hooksecurefunc(object,key,hook)
    if key~="UpdateActionBarStatus" then return secureHook(object,key,hook) end
    hookCount=hookCount+1
    local original=object[key]
    object[key]=function(self,...) original(self,...); hook(self,...) end
end
function RegisterStateDriver(holder) holder:Hide() end
function UnregisterStateDriver() end
local function bar(name)
    local frame=CreateFrame("Frame",name,UIParent)
    frame.actionButtons={}
    return frame
end
local function button(parent,index,slot)
    local b=CreateFrame("Button",nil,parent)
    b.GetID=function() return index end
    b.action=slot; parent.actionButtons[index]=b
    return b
end
local main=bar("MainActionBar")
local multi=bar("MultiBarBottomLeft")
local b=button(main,1,1); button(multi,1,61)
env.slots[1]={kind="spell",id=810}
env.slots[61]={kind="spell",id=812}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; assert(H.apply())
assert(main:IsShown() and not main:IsVisible() and not multi:IsVisible())

-- Load the book after login, as WoW does on the first open.
PlayerSpellsFrame=CreateFrame("Frame",nil,UIParent)
local book=CreateFrame("Frame",nil,PlayerSpellsFrame)
PlayerSpellsFrame.SpellBookFrame=book; book:Hide()
local page={}
function book:ForEachDisplayedSpell(fn) for _,item in ipairs(page) do fn(item) end end
local function row(spell,native,kind)
    local item=CreateFrame("Frame",nil,book)
    item.HasValidData=SpellBookItemMixin.HasValidData
    item.UpdateActionBarStatus=SpellBookItemMixin.UpdateActionBarStatus
    item.UpdateActionBarAnim=SpellBookItemMixin.UpdateActionBarAnim
    item.UpdateSynchronizedAnimState=SpellBookItemMixin.UpdateSynchronizedAnimState
    local anim={IsPlaying=function(self) return not not self.play end,
        PlaySynced=function(self) self.play=true end,Stop=function(self) self.play=false end}
    item.Button={ActionBarHighlight={Anim=anim}}
    item.elementData={showActionBarStatus=true}
    item.spellBookItemInfo={actionID=spell,spellID=spell,itemType=kind or spellTypes.Spell,nativeStatus=native}
    return item
end
local function glowing(item,want)
    assert(item.Button.ActionBarHighlight.Anim:IsPlaying()==want,"wrong glow for "..item.spellBookItemInfo.spellID)
    assert((item.actionBarStatus==status.MissingFromAllBars)==want)
end
local first=row(810,status.NotMissing)
local other=row(812,status.OnDisabledActionBar)
local absent=row(814,status.MissingFromAllBars)
page={first,other,absent}
env.event("ADDON_LOADED","Blizzard_PlayerSpells")
book:Show(); glowing(first,true); glowing(other,true); glowing(absent,true)
assert(hookCount==3)
local function put(key,layer,spell) assert(H.put(key,layer,{kind="spell",id=spell}) and H.apply()) end
put("F",1,8810); glowing(first,false)
-- Swapping the displayed layer or removing its separate bar never unmaps a spell.
put("G",2,814); glowing(absent,false)
env.mods=1; env.event("MODIFIER_STATE_CHANGED"); glowing(absent,false); glowing(first,false)
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
env.widgetLayout(H,true); assert(H.apply()); glowing(absent,false); glowing(first,false)
H.removeWidget(H.viewSettings("ansi"),2); assert(H.apply()); glowing(absent,false)
-- Only removing the final assignment brings the highlight back.
put("H",8,814)
assert(H.put("G",2,nil) and H.apply()); glowing(absent,false)
assert(H.put("H",8,nil) and H.apply()); glowing(absent,true)
for layer=1,#H.layers do
    put("G",layer,814)
    for mask=0,7 do
        env.mods=mask; env.event("MODIFIER_STATE_CHANGED")
        glowing(first,false); glowing(absent,false)
    end
    assert(H.put("G",layer,nil) and H.apply()); glowing(absent,true)
end
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
-- Pending edits must not change the applied mappings until combat ends.
put("H",3,814)
env.combat=true
assert(H.put("H",3,nil) and not H.apply()); H.refreshSpellBook(); glowing(absent,false)
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); glowing(absent,true)
-- Temporary action pages supplement the normal mappings while riding.
local parse,actionButton=SecureCmdOptionParse,GetActionButtonForID
function SecureCmdOptionParse(rule)
    if rule:find("vehicleui",1,true) then return env.temporary and "special" or "normal" end
    return parse and parse(rule)
end
function GetActionButtonForID(i) if i==1 then return {action=61} end end
put("1",1,814)
env.temporary=true; H.refreshHUD(true); H.refreshSpellBook()
glowing(other,false); glowing(absent,false)
env.temporary=false; H.refreshHUD(true); H.refreshSpellBook()
glowing(other,true); glowing(absent,false)
assert(H.put("1",1,nil) and H.apply()); glowing(absent,true)
SecureCmdOptionParse,GetActionButtonForID=parse,actionButton
-- The default and a learned form override both count throughout a form switch.
local bear=3411
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo() return bear,env.stanceSlot==1,true,bear end
env.event("UPDATE_SHAPESHIFT_FORMS")
assert(H.put("F",1,{kind="spell",id=814},bear) and H.apply())
glowing(first,false); glowing(absent,false)
env.stanceSlot=1; env.event("UPDATE_SHAPESHIFT_FORM")
glowing(first,false); glowing(absent,false)
assert(H.put("F",1,false,bear) and H.apply()); glowing(first,false); glowing(absent,true)
assert(H.put("F",1,nil,bear) and H.apply())
env.stanceSlot=0; env.event("UPDATE_SHAPESHIFT_FORM")
-- A mirrored Blizzard slot counts on an inactive modifier and follows paging.
env.movementBindings={ACTIONBUTTON1={"SHIFT-1"}}; env.event("UPDATE_BINDINGS")
b.action=61; H.refreshSpellBook(); glowing(other,false)
b.action=1; H.refreshSpellBook(); glowing(other,true)
env.movementBindings={}; env.event("UPDATE_BINDINGS")
H.db.layout="right"; assert(H.apply()); glowing(first,true)
H.db.layout="ansi"; assert(H.apply())
env.movementBindings={MOVEFORWARD={"F"}}; env.event("UPDATE_BINDINGS"); glowing(first,true)
H.db.blizzardBarMode="show"; assert(H.apply()); glowing(first,false); glowing(other,false)
local function poll() book.scripts.OnUpdate(book,.55) end
multi:Hide(); poll(); glowing(other,true)
multi:Show(); multi:SetAlpha(0); poll(); glowing(other,true)
multi:SetAlpha(1); poll(); glowing(other,false)
b.action=13; poll(); glowing(first,true) -- Slot 1 exists on a different page.
b.action=1; poll(); glowing(first,false); b:Hide(); poll(); glowing(first,true)
b:Show(); b.action=14; env.slots[14]={kind="macro",id=2,name="Buff"}
function GetMacroSpell(m) return (m=="Buff" or m==139) and 814 or nil end
poll(); glowing(absent,false)
b:Hide(); poll(); glowing(absent,true)
assert(H.put("L",3,{kind="macro",id="Buff"}) and H.apply()); glowing(absent,false)

local function newPage(rows)
    page=rows
    EventRegistry.callbacks["PlayerSpellsFrame.SpellBookFrame.DisplayedSpellsChanged"]()
end
local flyout=row(3,status.NotMissing,spellTypes.Flyout)
local pet=row(5,status.NotMissing,spellTypes.PetAction)
local stance=row(818,status.NotMissing)
local low=row(819,status.NotMissing)
local auto=row(6603,status.NotMissing)
local passive=row(817,status.NotMissing)
local future=row(820,status.NotMissing,spellTypes.FutureSpell)
local offspec=row(821,status.NotMissing); offspec.spellBookItemInfo.isOffSpec=true
newPage({flyout,pet,stance,low,auto,passive,future,offspec})
glowing(flyout,true); glowing(pet,true); glowing(stance,true)
assert(H.put("G",4,{kind="flyout",id=3}) and H.apply()); glowing(flyout,false)
assert(H.put("G",4,nil) and H.apply()); glowing(flyout,true)
glowing(low,ActionButtonUtil.OverrideStatusForUnplacedSpell(status.MissingFromAllBars,819,true)==status.MissingFromAllBars)
for _,item in ipairs({auto,passive,future,offspec}) do glowing(item,false) end
local petbar=bar("PetActionBar"); button(petbar,1,nil)
function GetPetActionInfo() end
local forms=bar("StanceBar"); button(forms,1,nil)
function GetShapeshiftFormInfo() return nil,false,true,818 end
b.action=15; b:Show(); env.slots[15]={kind="flyout",id=3}
poll(); glowing(flyout,false); glowing(pet,false); glowing(stance,false)
petbar:Hide(); forms:Hide(); poll(); glowing(pet,true); glowing(stance,true)
pet.spellBookItemInfo.spellID=818
put("P",1,818); glowing(pet,false); glowing(stance,false)
assert(H.put("P",1,nil) and H.apply()); glowing(pet,true); glowing(stance,true)
-- A visible extra, override or controller button also supplies its spell.
ExtraActionButton1=CreateFrame("Button",nil,UIParent); ExtraActionButton1.action=18
env.slots[18]={kind="spell",id=818}; poll(); glowing(stance,false)
ExtraActionButton1:Hide(); poll(); glowing(stance,true)
OverrideActionBar=bar("OverrideActionBar"); NUM_OVERRIDE_BUTTONS=6
OverrideActionBar.SpellButton1=button(OverrideActionBar,1,18); poll(); glowing(stance,false)
OverrideActionBar:Hide(); poll(); glowing(stance,true)
GamepadMainActionBarFrame=bar("GamepadMainActionBarFrame")
local pad=CreateFrame("Frame",nil,GamepadMainActionBarFrame); pad.actionButtons={}
button(pad,1,18)
function GamepadMainActionBarFrame:GetActionBars() return {topBar=pad} end
poll(); glowing(stance,false); pad:Hide(); poll(); glowing(stance,true)
-- Let Blizzard suppress highlights during click binding and pickup.
for _,field in ipairs({"inClickBindMode","spellGrabbed"}) do
    stance[field]=true; stance:UpdateActionBarStatus(); glowing(stance,false)
    stance[field]=nil; stance:UpdateActionBarStatus(); glowing(stance,true)
end
stance.elementData.showActionBarStatus=false; stance:UpdateActionBarStatus(); glowing(stance,false)
stance.elementData.showActionBarStatus=true
local count=hookCount
local outfit={elementData={outfitID=2},UpdateActionBarStatus=function() error("Outfit is not a spell") end}
newPage({first,other,absent,outfit}); assert(hookCount==count)
H.db.blizzardBarMode="all"; assert(H.apply()); glowing(first,true); glowing(other,true)
env.combat=true
H.db.enabled=false; assert(not H.apply()); H.refreshSpellBook(); glowing(first,true)
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); glowing(first,false); glowing(other,false)
glowing(absent,true) -- Blizzard gets its unmodified status when the HUD is disabled.
book:Hide(); H.db.enabled=true; assert(H.apply()); book:Show(); glowing(first,true)
print("Passed spellbook glow, native bar visibility and paging, all layers and stances, protected movement, macro and flyout placement and native restoration.")
