local env=dofile("tests/runtime.lua")
local H={}
for path in io.lines("chocolatebars.toc") do if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end end
ChocolateBarsDB={layout="left",keyboardLayout="QWERTY",theme="chocolate"}
env.event("ADDON_LOADED","chocolatebars");env.event("PLAYER_LOGIN")
for _,id in ipairs(H.layoutOrder) do
 local l=H.layouts[id]
 for _,k in ipairs(l.keys) do print(id,k.label,k.x,k.y,k.w,k.h,k.fixedThumb and 'thumb' or 'finger') end
end
