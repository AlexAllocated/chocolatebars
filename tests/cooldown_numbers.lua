local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.countdown=true
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function toggle(on)
    env.countdown=on
    CVarCallbackRegistry.callbacks.countdownForCooldowns()
end
local function verify(hide)
    for _,b in ipairs(env.frames) do
        if b.cd then
            assert(b.cd.hideCountdownNumbers==hide and b.recharge.hideCountdownNumbers)
            assert(b.cd:GetCountdownFontString().fontSize>0)
        end
    end
end
local function height(b)
    local digits=b.cd:GetCountdownFontString()
    return digits.fontSize*digits:GetEffectiveScale()
end
verify(false)
toggle(false); verify(true)
H.db.layout="left"; env.widgetLayout(H,true); assert(H.apply())
H.openEditor("F",2); verify(true)
local base,shift
for v in pairs(H.editMode.handles) do if env.legacyWidgetID(v)==1 then base=v elseif env.legacyWidgetID(v)==2 then shift=v end end
assert(H.put("F",1,{kind="spell",id=810}) and H.put("F",2,{kind="item",id=42}) and H.apply())
toggle(true); verify(false)
local function fkey(v) for _,b in ipairs(v.tiles) do if b.key.id=="F" then return b end end end
local a,b=fkey(base),fkey(shift)
env.nativeLayout={layoutType=Enum.EditModeLayoutType.Account,layoutName="Raid"}; env.event("EDIT_MODE_LAYOUTS_UPDATED")
H.setViewScale(base.settings,.5); H.setViewScale(shift.settings,2,1.5)
assert(math.abs(height(b)-height(a)*3)<.000001 and height(a)>0)
local before=height(b)
H.setViewScale(base.settings,1)
assert(height(b)==before and math.abs(height(b)-height(a)*1.5)<.000001)
env.nativeLayout={layoutType=Enum.EditModeLayoutType.Account,layoutName="Solo"}; env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(height(a)==height(b) and height(b)<before)
env.nativeLayout.layoutName="Raid"; env.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(height(b)==before and math.abs(height(b)-height(a)*1.5)<.000001)
env.combat=true; toggle(false); verify(true); toggle(true); verify(false)
print("Passed native cooldown-number preference, live toggles, settings tiles and independent layer font scaling.")
