-- A left-wrapped sleeve of cups covers a decorative key row. All four
-- sections need to share one fade, including where the wrapper overlaps.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
ChocolateBarsDB={layout="left",theme="peanutbuttercups",barArtwork="wrapped",wrapSide="left",
    wrapperAnimations=false,hudOpacity=.5,inactiveCues={glow=true,fade=true},inactive=.35}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local g=H.viewSettings("left")
for i=2,4 do
    local w=H.addWidget("left")
    H.toggleWidgetLayer(g,w,i)
    local pos=H.editProfiles.placement(w,true)
    pos.dockTo,pos.dockSide=g.widgets[i-1].id,1
end
assert(H.put("F",1,{kind="spell",id=810}))
assert(H.apply())
local bars={}
for v in pairs(H.editMode.handles) do
    for i,w in ipairs(g.widgets) do
        if v.settings==w then
            bars[i]=v
            v.deck.left,v.deck.top=40+(i-1)*v.units*v.layout.dockPitch,240
        end
    end
end
local base,shift=bars[1],bars[2]
local canvas=base.root:GetParent()
assert(canvas~=UIParent and canvas:GetParent()==UIParent and canvas.allPoints==UIParent)
assert(canvas.frameBuffer and canvas.flatten and canvas:GetAlpha()==.5)
local function inside(region)
    while region and region~=canvas do region=region:GetParent() end
    return region==canvas
end
for i=1,4 do
    local v=bars[i]
    assert(v.root:GetParent()==canvas and v.root:GetAlpha()==1)
    if i>1 then assert(v.leftBar==bars[i-1]) end
    local cups=assert(v.sculpture.rowFill0)
    assert(cups.tex:match("PeanutCupsTabletCrown%.blp$"))
    for _,region in ipairs({cups,v.headerPaper,v.title,v.sculpture.base}) do
        assert(region:IsVisible() and inside(region))
        assert(region:GetEffectiveAlpha()==1 and env.screenAlpha(region)==.5)
    end
end
local bound=env.overrides.F.target
local icon
for _,tile in ipairs(base.tiles) do
    if tile.icon:IsVisible() and tile.icon.tex then icon=tile.icon end
end
assert(icon and inside(icon) and icon:GetEffectiveAlpha()==1)
assert(shift.tiles[1].face:GetEffectiveAlpha()==.35)
env.combat=true
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
assert(shift.foilStop.scripts.OnUpdate)(shift.foilStop,.05)
assert(shift.barGlow:IsShown() and inside(shift.barGlow))
local key=shift.tiles[3].face
local partial=key:GetEffectiveAlpha()
assert(partial>.35 and partial<1)
H.setHUDOpacity(.25)
assert(canvas.frameBuffer and key:GetEffectiveAlpha()==partial and env.screenAlpha(key)==partial*.25)
assert(env.overrides.F.target==bound)
env.combat=false
H.setArranging(true)
assert(base.arrangeFrame:IsVisible() and env.screenAlpha(base.arrangeFrame)==1)
H.setHUDOpacity(0)
assert(not canvas.frameBuffer and not canvas.flatten and env.screenAlpha(base.headerPaper)==0)
assert(env.screenAlpha(base.arrangeFrame)==1 and base.root:IsShown())
H.setArranging(false)
-- Even a fully hidden HUD must stay hidden when a reveal starts. Moving
-- the slider during the reveal changes the whole image immediately.
H.setHUDPeeling(true)
assert(not canvas.frameBuffer and env.screenAlpha(base.headerPaper)==0)
H.setHUDOpacity(.3)
assert(canvas.frameBuffer and env.screenAlpha(base.headerPaper)==.3)
H.setHUDOpacity(.6)
assert(canvas.frameBuffer and env.screenAlpha(base.headerPaper)==.6)
H.setHUDPeeling(false)
assert(canvas.frameBuffer and env.screenAlpha(base.headerPaper)==.6)
H.setHUDOpacity(1)
assert(not canvas.frameBuffer and not canvas.flatten and canvas:GetAlpha()==1)
H.setHUDOpacity(.5)
H.hideHUD()
assert(not canvas.frameBuffer and not canvas.flatten)
assert(H.apply() and canvas.frameBuffer and canvas:GetAlpha()==.5)
print("Verified shared HUD fade, hidden cups, sliding key opacity, combat, Arrange, peel and reset.")
