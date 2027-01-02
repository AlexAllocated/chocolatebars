local env=dofile("tests/runtime.lua")
local locale,device,model=arg[1],arg[2],arg[3]
GetLocale=function() return locale end
local H={}
for f in io.lines("chocolatebars.toc") do
 if f:match("%.lua$") then assert(loadfile(f))("chocolatebars",H) end
 if f=="UI/Components/WrapperPeel.lua" then env.peelDriver=env.frames[#env.frames] end
end
ChocolateBarsDB={layout=device,keyboardLayout="QWERTY",theme=arg[4] or "chocolate",tartarusModel=model,barArtwork="wrapped",wrapSide=arg[6] or "left",titleBars="always",wrapperAnimations=true}
env.event("ADDON_LOADED","chocolatebars");env.event("PLAYER_LOGIN")
assert(H.db.keyboardLayout=="QWERTY" and H.locale==locale)
if device=="tartarus" then assert(H.db.tartarusModel==model) end
print("device",H.deviceName(H.live.layout),H.ui.themes[H.db.theme].name,H.L("Left wrapped"))
local vis={}
for v in pairs(H.editMode.handles) do if v.root:IsShown() then table.insert(vis,v) end end
table.sort(vis,function(a,b) return not a.isThumb and b.isThumb end)
local function uv(t) return t.texCoord or {0,1,0,1} end
local function vec(v) local a={} for _,n in ipairs(v or {}) do a[#a+1]=tostring(n) end return table.concat(a,",") end
local function texture(t)
 local name=(t.tex or ""):match("Media\\(.+)$") or (t.tex or ""):match("([^\\]+)$") or ""
 return (name:gsub("\\","/"))
end
for _,v in ipairs(vis) do
 local xo=v.isThumb and H.live.layout.refill.width*v.units or 0
 local function art(n,t)
  if t and t.IsShown and t:IsShown() and type(t.tex)=="string" and t.point and t.width and t.height then
   print("art",n,texture(t),xo+(t.point[4] or 0),-(t.point[5] or 0),t.width,t.height,vec(uv(t)),vec(t.tint or {1,1,1}),t.alpha or 1)
  end
 end
 for _,name in ipairs({"shell","rightShell","cutLeft","endRight","topHem","bottomHem","headerPaper","leftFlap","rightFlap","leftStamp","rightStamp","rollLeft","rollBody","rollRight"}) do art(name,v[name]) end

 print("title",v.title:GetText(),xo,vec(v.title.textColor),v.units,v.root.width,v.layout.width)
 for _,b in ipairs(v.tiles) do if b:IsShown() then
  local k=b.key
  local wt=b.wheelTitle and b.wheelTitle:IsShown() and b.wheelTitle:GetText() or ""
  -- A movement key has a small corner label and a separately tinted
  -- direction icon. Use the displayed glyph for the center of the proof.
  local direction=b.directionGlyph and b.arrow:IsShown()
  print("key",k.id,k.label,xo+(k.x+k.w/2)*v.units-b.cutOffset,(k.y+k.h/2)*v.units,k.w*v.units,k.h*v.units,vec(direction and b.arrow.tint or b.legend.textColor),direction and vec(uv(b.arrow)) or "-",b.symbol:GetText() or "", wt,k.row or 0)
 end end
 for _,n in ipairs({"header","title","arrange","settingsButton","flavorButton"}) do
  local t=v[n]
  if t and t:IsShown() and t.point then
   local p=t.point
   print("ctrl",n,p[1],p[2]==v.deck and "deck" or p[2]==v.header and "header" or p[2]==v.arrange and "arrange" or p[2]==v.settingsButton and "settingsButton" or "other",p[3] or "",p[4] or 0,p[5] or 0,t.width or 0,t.height or 0,xo,t.icon and texture(t.icon) or "",t.icon and vec(uv(t.icon)) or "",t.icon and vec(t.icon.tint) or "")
  end
 end
end

env.event("PLAYER_ENTERING_WORLD",false,true)
for i=1,7 do local f=env.peelDriver; if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.05) end end
local owner=vis[1];local p=assert(owner.peeling)
assert(p.index==0)
if arg[5]=="tear" then
 for step=1,240 do
  env.peelDriver.scripts.OnUpdate(env.peelDriver,.016)
  if p.index>0 then break end
 end
 assert(p.index==1,"expected the first moving frame")
end

-- The still-visible header art is sampled above before the peel starts. Its
-- temporary seal is anchored to the header texture, in deck coordinates,
-- independently of the lid. Capture both the refill and the attached thumb.
for _,v in ipairs(vis) do
 local active=v.peeling
 local header=active and active.stock or v
 local offset=v.isThumb and H.live.layout.refill.width*v.units or 0
 for _,original in ipairs({header.headerPaper,header.leftFlap,header.rightFlap,header.thumbPaper}) do
  local seal=header.sealParts and header.sealParts[original]
  if seal and seal:IsShown() then
   assert(seal.point[2]==original and original.point,"unexpected sampler seal anchor")
   local x=offset+(original.point[4] or 0)+(seal.point[4] or 0)
   local y=-(original.point[5] or 0)-(seal.point[5] or 0)
   print("peel","headerSeal",texture(seal),x,y,seal.width,seal.height,vec(uv(seal)),vec(seal.tint or {1,1,1}),seal.alpha or 1)
  end
 end
end

local yOffset=p.frame.point[5] or 0
local function peeltex(name,t,mask)
 if t and t:IsShown() and t.point and t.width and t.height and type(t.tex)=="string" then
  print("peel",name,texture(t),t.point[4],-(t.point[5]+yOffset),t.width,t.height,vec(uv(t)),vec(t.tint or {1,1,1}),t.alpha or 1,
    mask and t.mask and texture(mask) or "", mask and t.mask and vec(uv(mask)) or "")
 end
end
if p.lid then
 peeltex("lid",p.lid)
 for i,t in ipairs(p.edges) do peeltex("edge",t,p.edgeMasks[i]) end
 for i,t in ipairs(p.wings or {}) do peeltex("wing",t) end
 peeltex("ink",p.samplerPrint.ink)
 peeltex("foil",p.foil)
 for _,cap in ipairs(p.caps) do peeltex("cap",cap) end
else
 for i=1,p.used do peeltex("paper",p.strips[i]) end
 for i=1,p.used do peeltex("ink",p.strips[i].ink) end
end
