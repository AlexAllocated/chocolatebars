-- Side button layouts can change without creating a new device in Edit Mode.
local env=dofile("tests/runtime.lua")
local H={}
for f in io.lines("chocolatebars.toc") do
    if f:match("%.lua$") then assert(loadfile(f))("chocolatebars",H) end
end
local types=Enum.EditModeLayoutType
Enum.EditModePresetLayoutsMeta={NumValues=1}
local raw={activeLayout=2,layouts={
    {layoutName="Raid",layoutType=types.Account},
    {layoutName="Raid",layoutType=types.Character},
}}
C_EditMode={GetLayouts=function() return raw end}
UIParent:SetSize(2200,1300)
ChocolateBarsDB={layout="ansi",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars");env.event("PLAYER_LOGIN")
local function change(id,op)
    assert(H.changeDevice(id,op) and H.apply())
end
local function main(id)
    for v in pairs(H.editMode.handles) do
        if v.root:IsVisible() and v.settings==H.db.views[id].widgets[1] then return v end
    end
    error("No visible bar for "..id)
end
local function place(id,x,y,scale)
    local v=main(id)
    H.setViewScale(v.settings,scale)
    H.saveViewPosition(v,x,y)
end
local function check(id,x,y,scale)
    local v=main(id)
    assert(math.abs(v.barX-x)<.001 and math.abs(v.barY-y)<.001 and v.root:GetScale()==scale,id)
end
local function profile(i)
    raw.activeLayout=i
    env.event("EDIT_MODE_LAYOUTS_UPDATED")
end
change("mouse6","add")
place("mouse6",1650,900,.73)
change("mouse12","add")
place("mouse12",725,380,1.16)
profile(3)
place("mouse12",860,705,.92)
profile(1)
place("mouse12",980,480,.67)
profile(2)
change("mouse2","replace")
check("mouse2",725,380,1.16)
check("mouse6",1650,900,.73)
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
check("mouse2",725,380,1.16)
profile(3)
check("mouse12",860,705,.92)
change("mousehex","replace")
check("mousehex",860,705,.92)
profile(1)
check("mouse12",980,480,.67)
change("mousehex","replace")
place("mousehex",1040,530,1.25)
change("mouse12","replace")
check("mouse12",1040,530,1.25)
profile(2)
check("mouse2",725,380,1.16)
check("mouse6",1650,900,.73)
-- Adding a different mouse with the vacated plate must not share the original position.
change("mouse12","add")
place("mouse12",1050,1050,1.1)
check("mouse2",725,380,1.16)
check("mouse6",1650,900,.73)
check("mouse12",1050,1050,1.1)
print("Mouse positions and sizes survived plate changes, reload, and account, character and preset profile switches.")
