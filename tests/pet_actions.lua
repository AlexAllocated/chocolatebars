local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
PET_FOLLOW="Follow"; PET_FOLLOW_TEXTURE=503
local pet={{"PET_FOLLOW","PET_FOLLOW_TEXTURE",true,true,false,false,0},{"Bite",502,false,false,true,true,504,true,false}}
local spell=504
function GetPetActionInfo(i) if pet[i] then return unpack(pet[i]) end end
function GetPetActionSlotUsable(i) return pet[i]~=nil end
function GetPetActionCooldown(i) return 11,3,1 end
function PickupPetAction(i) env.cursor={"petaction",0}; pet[i]=nil; env.hooks.PickupPetAction(i) end
local oldInfo=C_SpellBook.GetSpellBookItemInfo
function C_SpellBook.HasPetSpells() return spell and 2 end
function C_SpellBook.GetSpellBookItemInfo(index,bank)
    if bank~=1 then return oldInfo(index,bank) end
    if index==1 then return {name="Follow",iconID=503,actionID=900} end
    return {name="Bite",iconID=502,actionID=901,spellID=spell}
end
function C_SpellBook.PickupSpellBookItem(index,bank)
    assert(bank==1); env.cursor={"petaction",index==1 and 0 or 901,index}
    env.hooks.PickupSpellBookItem(index,bank)
end
function UpdateOnBarHighlightMarksBySpell() end
function UpdateOnBarHighlightMarksByPetAction() end
function ClearOnBarHighlightMarks() end
C_PetJournal={
    PickupSummonRandomPet=function() env.cursor={"battlepet",0}; env.hooks.PickupSummonRandomPet() end,
    HasFavoritePets=function() return env.favorites end,
}
C_MountJournal={
    Pickup=function(n) env.cursor={"mount",n}; env.hooks.Pickup(n) end,
    GetDynamicFlightModeSpellID=function() return 920 end,
    PickupDynamicFlightMode=function() env.cursor={"spell",0,0,920}; env.hooks.PickupDynamicFlightMode() end,
}
local commandButton=CreateFrame("Button","PetActionButton1",UIParent)
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; env.widgetLayout(H,false); assert(H.apply())
local function key(id) return assert(H.hudAnchor(id,1)) end
local function drop(id) assert(H.receiveCursor(id,1)); return H.record(id)[1] end
local function attr(key,name) return env.overrides[key].target.attrs["*"..name.."1"] end
assert(#H.collectionRows()==5)
env.cursor={"petaction",901,2}
local bite=drop("F")
assert(bite.kind=="petaction" and bite.id==504 and attr("F","spell")==504)
local f=key("F")
assert(f.petAuto==true and f.autoMark:IsShown() and f.icon.tex==502 and f.farMark:GetAlpha()==1)
assert(f.attrs.macrotext3=="/petautocasttoggle Spell 504")
assert(H.keyIndicatorText(f):find("Middle%-click"))
-- Only the Arrange overlay owns copy. The secure middle-click stays
-- bound to autocast in play, and the tooltip describes the active gesture.
H.copyAbility(f); assert(not H.isDraggingAbility())
H.setArranging(true)
assert(not H.keyIndicatorText(f):find("toggle autocast",1,true))
f.dropTarget.scripts.OnClick(f.dropTarget,"MiddleButton")
assert(H.isDraggingAbility() and f.displayAction and f.petAuto)
local dest=key("T").dropTarget
dest.scripts.OnClick(dest,"LeftButton")
assert(H.record("T")[1].id==504 and H.record("F")[1]==bite)
H.setArranging(false)
assert(not f.dropTarget:IsShown() and f.attrs.macrotext3=="/petautocasttoggle Spell 504")
assert(H.keyIndicatorText(f):find("toggle autocast",1,true))
assert(H.assignAbility("T",1,nil))
env.advanceTimers(2) -- Allow the independent placement highlight to finish.
env.hooks.UpdateOnBarHighlightMarksByPetAction(901)
assert(f.discovery:IsShown()); env.hooks.ClearOnBarHighlightMarks(); assert(not f.discovery:IsShown())
commandButton.scripts.OnMouseDown(commandButton)
PickupPetAction(1)
local follow=drop("G")
assert(follow.kind=="petaction" and follow.id=="PET_FOLLOW" and attr("G","macrotext")=="/petfollow")
assert(not H.petDispatch("/run Invalid()"))
C_SpellBook.PickupSpellBookItem(1,1)
assert(drop("Q").id=="PET_FOLLOW")
assert(H.assignAbility("Q",1,nil))
pet[3]=pet[2]; pet[2]=nil
pet[3][6]=false; pet[3][9]=true
env.combat=true; env.event("PET_BAR_UPDATE")
assert(f.petAuto==false and f.farMark:GetAlpha()==0 and H.keyIndicatorText(f):find("Autocast off"))
pet[3]={"Other",100,false,false,false,false,881}; spell=881
env.event("UNIT_PET","player")
assert(f.unusableMark:GetAlpha()==1 and not f.autoMark:IsShown() and attr("F","spell")==504)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
pet[3]={"Bite",502,false,false,true,false,504,true,true}; spell=504
env.event("UNIT_PET","player")
H.startAbilityDrag(f); assert(env.cursor[1]=="petaction" and env.cursor[2]==901)
H.cancelAbilityDrag()
assert(H.assignAbility("F",1,{kind="item",id=12})); assert(f.attrs.macrotext3==nil and not f.autoMark:IsShown())
env.cursor={"petaction",2}; assert(not H.receiveCursor("H",1)); ClearCursor()
C_PetJournal.PickupSummonRandomPet(); assert(drop("H").id=="randompet" and attr("H","macrotext")=="/randompet")
env.favorites=true; env.event("PET_JOURNAL_LIST_UPDATE")
assert(attr("H","macrotext")=="/randomfavoritepet")
C_MountJournal.Pickup(0); assert(drop("J").id=="favorite" and attr("J","spell")==150544)
C_MountJournal.PickupDynamicFlightMode(); assert(drop("K").id=="flight" and attr("K","spell")==920)
env.slots[61]={kind="summonmount",id=0}; assert(H.slotAssignment(61).id=="favorite")
env.slots[61]={kind="petaction",id=901}; assert(H.slotAssignment(61).id==504)
env.slots[61]={kind="spell",id=243819}; assert(H.slotAssignment(61).id=="randompet")
-- Round-trip moves preserve identities when the engine stores a plain spell.
local bar=CreateFrame("Button",nil,UIParent)
bar.action=62
bar.OnReceiveDrag=function(self)
    local c=env.cursor
    assert(c and not env.slots[self.action])
    if c[1]=="petaction" then
        -- A command cursor can expose only the book index. The slot has the action ID.
        local info=C_SpellBook.GetSpellBookItemInfo(c[3],1)
        env.slots[62]={kind="petaction",id=info.actionID}
    elseif c[1]=="mount" then env.slots[62]={kind="summonmount",id=c[2]}
    elseif c[1]=="battlepet" then env.slots[62]={kind="spell",id=243819}
    else env.slots[62]={kind="spell",id=c[4]} end
    ClearCursor()
end
for _,k in ipairs({"G","H","J","K"}) do
    local saved=H.record(k)[1]
    H.startAbilityDrag(key(k)); assert(env.cursor)
    H.dropOnBlizzardButton(bar)
    assert(not H.record(k)[1] and env.slots[62] and not env.cursor)
    PickupAction(62)
    assert(H.sameMapping(saved,drop(k)) and not env.slots[62] and not env.cursor)
end
print("Verified pet order and spell identity, combat pet changes, autocast, pet range, pickup and journal buttons.")
