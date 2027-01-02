local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end

local first,second="BattlePet-0-00000000A001","BattlePet-0-00000000A002"
local pets={[first]={name="Rabbit",icon=905},[second]={name="Rabbit",customName="Muffin",icon=906}}
local outfit={outfitID=47,name="Muffin",icon=907,playerFacingOutfitIndex=2}
local equipped,summoned=0,nil
local function carry(kind,id) env.cursor={kind,id}; env.event("CURSOR_CHANGED") end
C_PetJournal={
    GetPetInfoTableByPetID=function(id) return pets[id] end,
    GetOwnedPetIDs=function() return {first,second} end,
    IsCurrentlySummoned=function(id) return id==summoned end,
    PickupPet=function(id) carry("battlepet",id) end,
    GetSummonBattlePetCooldown=function() return 88,2,1 end,
}
local clearSpell=1247917
Constants={TransmogOutfitDataConsts={CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID=clearSpell,EQUIP_TRANSMOG_OUTFIT_MANUAL_SPELL_ID=14}}
TRANSMOG_SHOW_EQUIPPED_GEAR="Show Equipped Gear"
C_TransmogOutfitInfo={
    GetOutfitInfo=function(id) if id==47 then return outfit end end,
    GetOutfitsInfo=function() return {outfit} end,
    GetActiveOutfitID=function() return equipped end,
    PickupOutfit=function(id)
        -- Show Equipped Gear uses PickupOutfit(0) but can yield a spell cursor.
        if id~=0 then return carry("outfit",id) end
        env.cursor={"spell",0,0,clearSpell}
        env.event("CURSOR_CHANGED")
    end,
}
local bar=CreateFrame("Frame","MultiBarBottomLeft",UIParent)
local native=CreateFrame("Button","MultiBarBottomLeftButton1",bar)
bar.actionButtons={native}; native.action=61
native.OnReceiveDrag=function(self)
    PlaceAction(self.action)
    local slot=env.slots[self.action]
    if slot.kind=="battlepet" then slot.kind="summonpet" end
    env.event("CURSOR_CHANGED")
end
local old={kind="spell",id=clearSpell}
local scoped={kind="spell",id=clearSpell}
local ordinary={kind="spell",id=14}
ChocolateBarsCharacterDB={assignments={keyboard={T={[1]=old,[2]=ordinary}}},
    scopes={inactive={keyboard={T={layerStances={[3]={[5]=scoped}}}}}}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="ansi"; H.db.blizzardBarMode="show"; env.widgetLayout(H,false); assert(H.apply())
local function hud(id) return assert(H.hudAnchor(id,1)) end
local function drop(id)
    local button=hud(id).dropTarget
    button.scripts.OnReceiveDrag(button)
end
local function saved(id) return H.record(id)[1] end
local function attrs(key) return env.overrides[key].target.attrs end

-- A wardrobe drag and a previously saved spell must both use the outfit
-- handler on keyboard and mouse. The shared equip cooldown is not a clear.
C_TransmogOutfitInfo.PickupOutfit(0); drop("B")
local function checkClear(key)
    assert(saved(key).kind=="outfit" and saved(key).id==0,key)
    assert(attrs(key)["*type1"]=="outfit" and attrs(key)["*action1"]=="clear")
    assert(hud(key).attrs.type1=="outfit" and hud(key).attrs.action1=="clear")
end
checkClear("B"); checkClear("T")
assert(scoped.kind=="outfit" and scoped.id==0)
assert(ordinary.kind=="spell" and ordinary.id==14)
assert(not H.specialAssignment("spell",14))
assert(not env.cursor)

-- A real HUD drop saves the specific companion and updates in place on rename.
carry("battlepet",second); drop("F")
assert(not env.cursor and saved("F").id==second and saved("F").kind=="battlepet")
assert(attrs("F")["*macrotext1"]=="/summonpet "..second)
assert(H.actionLabel(saved("F"))=="Muffin" and hud("F").icon.tex==906)
C_PetJournal.GetPetSummonInfo=function() return false,1,"Your companion is resting." end
env.event("COMPANION_UPDATE")
assert(hud("F").icon.desaturated and H.keyIndicatorText(hud("F")):find("companion is resting"))
summoned=second; pets[second].customName="Scone"; env.event("PET_JOURNAL_LIST_UPDATE")
assert(not hud("F").petError and not hud("F").icon.desaturated)
assert(H.actionLabel(saved("F"))=="Scone" and hud("F").activeGlow.activeValue)
assert(attrs("F")["*macrotext1"]=="/summonpet "..second)

-- Swapping carries the previous identity, even when the other kind uses numeric IDs.
carry("outfit",47); drop("F")
assert(saved("F").id==47 and saved("F").kind=="outfit" and hud("F").icon.tex==907)
assert(attrs("F")["*outfit-index1"]==2 and not attrs("F")["*macrotext1"])
assert(env.cursor[1]=="battlepet" and env.cursor[2]==second)
drop("G"); assert(saved("G").id==second and not env.cursor)
equipped=47; env.event("TRANSMOG_DISPLAYED_OUTFIT_CHANGED"); assert(hud("F").activeGlow.activeValue)
env.combat=true; outfit.playerFacingOutfitIndex=5; env.event("TRANSMOG_OUTFITS_CHANGED")
assert(H.pending and attrs("F")["*outfit-index1"]==2)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
assert(attrs("F")["*outfit-index1"]==5 and saved("F").id==47)
carry("outfit",0); assert(H.receiveCursor("F",2)); assert(attrs("SHIFT-F")["*action1"]=="clear")
assert(H.actionLabel(H.record("F")[2])==TRANSMOG_SHOW_EQUIPPED_GEAR)

-- Neither malformed cursor data nor a stale wardrobe entry can claim a key.
for _,bad in ipairs({{"battlepet",123},{"battlepet","Rabbit"},{"battlepet",first.."\n/say fail"},
    {"battlepet","BattlePet-0-FFFF"},{"outfit",12},{"outfit","47"},{"petaction",1}}) do
    carry(unpack(bad)); assert(not H.receiveCursor("F",1) and saved("F").id==47 and env.cursor); ClearCursor()
end
assert(not H.secureJournalAction("battlepet",first.."\n/say fail"))
outfit.isDisabled=true; env.event("TRANSMOG_OUTFITS_CHANGED")
assert(attrs("F")["*type1"]=="" and not attrs("F")["*outfit-index1"])
outfit.isDisabled=false; env.event("TRANSMOG_OUTFITS_CHANGED")
assert(attrs("F")["*outfit-index1"]==5)

-- Named pet and outfit with identical names share a searchable list.
pets[second].customName="Muffin"
H.openEditor("R",1); H.openMappingPicker()
local E=H.editor
E.mappingTabs[5].scripts.OnClick(E.mappingTabs[5])
E.search:SetText("Rabbit"); E.search.scripts.OnTextChanged(E.search)
local firstRow=E.mappingRows[1]; assert(firstRow.option.id==second and E.mappingRows[2].option.id==first)
local old=pets[second]
pets[second]=nil
firstRow.scripts.OnClick(firstRow)
assert(not saved("R") and E.picker:IsShown())
pets[second]=old; env.event("PET_JOURNAL_LIST_UPDATE")
assert(firstRow.option.id==second)
firstRow.scripts.OnClick(firstRow); assert(saved("R").id==second)
H.setArranging(true)
for _,key in ipairs({"F","G","B"}) do
    local action=saved(key)
    local target=hud(key).dropTarget; target.scripts.OnDragStart(target)
    if key=="B" then assert(env.cursor[1]=="spell" and env.cursor[4]==clearSpell)
    else assert(env.cursor[1]==action.kind and env.cursor[2]==action.id) end
    H.dropOnBlizzardButton(native)
    assert(not saved(key) and not env.cursor and H.slotAssignment(61).id==action.id)
    PickupAction(61); drop(key)
    assert(saved(key).kind==action.kind and saved(key).id==action.id and not env.slots[61] and not env.cursor)
end
checkClear("B")
print("Passed Pet Journal and transmog drops, identities, picker, swaps, combat deferral and Blizzard round trips.")
