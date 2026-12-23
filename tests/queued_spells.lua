local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end

-- The game owns the queue. It can change through a keypress, the native UI, or the next swing.
local queuedID
C_Spell.IsCurrentSpell=function(id) return id==queuedID end
C_Spell.GetOverrideSpell=function(id) return id==42 and 2042 or id end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.db.layout="left"
assert(H.put("F",1,{kind="spell",id=42}))
assert(H.put("G",1,{kind="macro",id="Buff"})) -- the native macro resolver returns spell 42
assert(H.put("F",2,{kind="item",id=90}))
assert(H.apply())

local view=next(H.editMode.handles)
local function tile(keys,id)
    for _,key in ipairs(keys) do if key.key.id==id then return key end end
end
local f,g=tile(view.tiles,"F"),tile(view.tiles,"G")
H.openEditor("F",1)
local preview=tile(H.editor.keys,"F")
local function state(expected)
    for _,key in ipairs({f,g,preview}) do
        assert(key.currentSpellBorder.activeValue==expected,"wrong current spell highlight")
    end
end
state(false)
env.combat=true
queuedID=2042
env.event("CURRENT_SPELL_CAST_CHANGED")
state(true)
assert(not f.activeGlow.activeValue and not f.depressed)
for _,key in ipairs({f,preview}) do
    local border=key.currentSpellBorder
    assert(border.tex==H.ui.media..H.pieceMasks[H.ui.paletteFor(key).artwork][key.piece].."Rims.blp" and key.rim.tex==border.tex)
    assert(border.allPoints==key.artSlot and border.texCoord[1]==0 and border.texCoord[2]==.125)
    assert(key.icon:GetWidth()==key.icon:GetHeight() and key.icon:GetWidth()<key:GetWidth())
    H.setKeyDepressed(key,true); assert(border.allPoints==key.artSlot and border.texCoord[3]==.5 and key.face:GetScale()<1)
    H.setKeyDepressed(key,false); assert(border.texCoord[3]==0)
end
C_SpellActivationOverlay={IsSpellOverlayed=function(id) return id==2042 end}
env.event("ACTIONBAR_UPDATE_STATE")
state(true); assert(f.proc.activeValue and preview.proc.activeValue)
queuedID=nil
env.event("ACTIONBAR_UPDATE_STATE")
state(false); assert(f.proc.activeValue)
queuedID=2042
env.event("ACTIONBAR_UPDATE_STATE")
state(true)

-- Changing layers during the queue reuses the same tiles for an item and an empty key.
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
assert(not f.currentSpellBorder.activeValue and not g.currentSpellBorder.activeValue)
assert(preview.currentSpellBorder.activeValue)
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
state(true)
queuedID=nil
env.event("CURRENT_SPELL_CAST_CHANGED")
state(false)
env.combat=false

-- A toggled spell can stay lit after a spell leaves the queue.
C_Spell.IsActiveSpell=function(id) return id==2042 end
env.event("SPELL_UPDATE_ICON")
assert(f.activeGlow.activeValue and not f.currentSpellBorder.activeValue)
print("Passed queued spell highlights on HUD and editor, macro and override IDs, combat, cancellation, consumption and layer reuse.")
