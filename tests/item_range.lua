local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end

-- Start with saved mappings so the first HUD paint happens during login.
HandCasterDB={layout="left"}
HandCasterCharacterDB={assignments={keyboard={
    F={{kind="item",id=71}}, G={{kind="toy",id=72}},
    R={{kind="macro",id="Buff"}}, T={{kind="item",id=73}},
}}}
C_Item.IsItemInRange=function() error("Protected item-range API called") end
C_Item.GetItemSpell=function(item)
    if item==71 or item==72 then return "Use",1000+item end
end
C_Item.IsUsableItem=function() return true,false end
function GetMacroSpell() end
function GetMacroItem() return "Item","item:71" end
C_Item.GetItemIDForItemInfo=function(link) assert(link=="item:71"); return 71 end
local secretRange=C_Spell.IsSpellInRange(42,"target")
local range
C_Spell.IsSpellInRange=function(spell,unit)
    assert((spell==1071 or spell==1072) and unit=="target")
    return range
end

env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN"); env.event("PLAYER_ENTERING_WORLD")
local item,toy,macro,plain=H.hudAnchor("F",1),H.hudAnchor("G",1),H.hudAnchor("R",1),H.hudAnchor("T",1)
assert(item.displayItemID==71 and toy.toyID==72 and macro.displayItemID==71 and plain.displayItemID==73)
local function checkTint(expected)
    for _,tile in ipairs({item,toy,macro}) do assert(tile.icon.tint[2]==expected) end
    assert(plain.icon.tint[2]==1)
end
checkTint(1) -- No target or no usable range result.
-- Returning to the source layer mid-drag rebuilds the list of range checks.
-- Canceling must put the item back into that list immediately.
C_Item.PickupItem=function(id) env.cursor={"item",id} end
H.setArranging(true)
H.startAbilityDrag(item)
assert(not item.displayAction and env.cursor[2]==71)
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
assert(not item.displayItemID)
H.cancelAbilityDrag()
assert(item.displayItemID==71)
range=false; H.refreshRange(); checkTint(H.ui.paletteFor(item).farTint[2])
range=true; H.refreshRange(); checkTint(1)
range=false; env.event("PLAYER_TARGET_CHANGED"); checkTint(H.ui.paletteFor(item).farTint[2])
H.setArranging(false)
env.combat=true
range=true; for _,tick in ipairs(env.timers) do tick() end; checkTint(1)
range=secretRange; H.refreshRange()
assert(item.farMask.activeValue==secretRange and item.farMark.activeValue==secretRange)
assert(plain.farMask.alpha==0 and plain.farMark.alpha==0)
range=nil; H.refreshRange(); checkTint(1); assert(item.farMask.alpha==0 and item.farMark.alpha==0)
C_Item.IsUsableItem=function() return false,true end
H.refreshRange()
assert(item.icon.tint[2]==H.ui.paletteFor(item).lowTint[2] and plain.icon.tint[2]==H.ui.paletteFor(plain).lowTint[2])
print("Passed saved item, toy and item-macro range feedback at login, on target changes and during combat refresh.")

-- Gear and quality follow the displayed item, even through an item macro.
EQUIPPED="Equipped"
C_TradeSkillUI={
    GetItemReagentQualityInfo=function(id) if id==73 then return {iconInventory="Silver"} end end,
    GetItemCraftedQualityInfo=function(id) if id==71 then return {iconInventory="Gold"} end end,
}
C_Item.IsEquippedItem=function(id) return id==71 end
env.event("PLAYER_EQUIPMENT_CHANGED")
assert(item.quality:IsShown() and item.quality.tex=="Gold" and macro.quality.tex=="Gold")
assert(plain.quality.tex=="Silver" and not toy.quality:IsShown())
assert(item.activeGlow:GetAlpha()==1 and macro.activeGlow:GetAlpha()==1 and plain.activeGlow:GetAlpha()==0)
assert(H.keyIndicatorText(item):find("Equipped"))
C_Item.IsEquippedItem=function() return false end
C_TradeSkillUI=nil
env.event("PLAYER_EQUIPMENT_CHANGED")
assert(item.activeGlow:GetAlpha()==0 and not item.quality:IsShown())
print("Verified crafted and reagent quality, equipment changes and item macros.")
