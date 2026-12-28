-- The in-game control centers, artwork and pressed caps all use the same plate.
local H={layouts={},familyLayouts={},L=function(text) return text end}
assert(loadfile("UI/Themes/Palettes.lua"))("chocolatebars",H)
assert(loadfile("Features/Devices/Devices.lua"))("chocolatebars",H)
for _,id in ipairs(H.mouseOrder) do
    local d=H.layouts[id]
    for _,k in ipairs(d.keys) do
        print(d.mouse,k.label,k.x+k.w/2-4.6,2.4-k.y-k.h/2,k.w,k.h,H.ui.keyBand(k.id,k.row) or "Cocoa")
    end
end
