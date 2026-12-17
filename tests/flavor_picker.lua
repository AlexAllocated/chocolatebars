local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local ui=H.ui
HandCasterDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local group=H.viewSettings("left")
local second=H.addWidget("left"); H.toggleWidgetLayer(group,second,2)
assert(H.apply())
local function view(settings)
    for v in pairs(H.editMode.handles) do if v.root:IsShown() and v.settings==settings then return v end end
end
local base,shift=view(group.widgets[1]),view(second)
local entries,order={},{}
MenuConstants={VerticalGridDirection=1}
MenuUtil={CreateContextMenu=function(owner,build)
    assert(owner:IsVisible())
    entries,order={},{}
    build(owner,{
        SetGridMode=function(_,direction,columns) assert(direction==1 and columns==2) end,
        CreateTitle=function(_,text) assert(text=="Shared flavor") end,
        CreateRadio=function(_,label,selected,select,choice)
            assert(not entries[choice.id] and label:find(choice.name,1,true))
            order[#order+1]=choice.id
            entries[choice.id]={selected=function() return selected(choice) end,pick=function() select(choice) end}
            return {SetTooltip=function(_,tip) assert(type(tip)=="function") end}
        end,
    })
end}
local function open(bar) bar.flavorButton.scripts.OnClick(bar.flavorButton) end
open(shift)
assert(entries.chocolate.selected() and not entries.random.selected() and not H.db.lastRandomFlavor)
for i,choice in ipairs(ui.flavorChoices) do assert(order[i]==choice.id) end
for i,id in ipairs(order) do
    if id=="peanutbuttercups" then assert(order[i+1]=="peanutbutter") end
end
assert(entries.peanutbuttercups and entries.peanutbutter)
assert(ui.themes.peanutbutter.artwork=="PeanutButter" and ui.themes.peanutbuttercups.artwork=="PeanutCups")
H.setFlavor(second,nil,"mint")
H.selectLayerTheme(2,"espresso")
H.openGlobalSettings()
H.editor.globalTab.scripts.OnClick(H.editor.globalTab)
local field=H.editor.flavorRow.choice
field.scripts.OnClick(field)
local randomRow=H.editor.menuRows[1]
assert(randomRow.caption:GetText()=="Random on load" and not H.db.lastRandomFlavor)
randomRow.scripts.OnClick(randomRow)
assert(H.db.theme=="random" and H.ui.flavorName("random")==field.caption:GetText())
entries.chocolate.pick()
env.combat=true
local live=H.live
entries.random.pick()
local first=ui.palette
assert(first~=ui.themes.chocolate and H.db.theme=="random" and entries.random.selected())
assert(field.caption:GetText()=="Random on load ("..first.name..")")
assert(ui.paletteFor(base.deck)==first and ui.paletteFor(shift.deck)==ui.themes.espresso)
env.mods=1; env.event("MODIFIER_STATE_CHANGED")
assert(ui.palette==first and H.live==live and not H.pending)
env.combat=false; env.event("PLAYER_ENTERING_WORLD",false,false); assert(ui.palette==first)
env.mods=0; env.event("MODIFIER_STATE_CHANGED")
entries.brownie.pick(); assert(ui.paletteFor(base.deck)==ui.themes.brownie and ui.paletteFor(shift.deck)==ui.themes.espresso)
entries.random.pick(); assert(ui.palette==first)
H.selectLayerTheme(2,nil); assert(ui.paletteFor(shift.deck)==ui.themes.mint)
H.setFlavor(second,nil,"random"); assert(ui.paletteFor(shift.deck)==first)
H.selectTheme("dark"); assert(ui.paletteFor(base.deck)==ui.themes.dark and ui.paletteFor(shift.deck)==first)
H.selectLayerTheme(2,"random"); H.selectTheme("random")
local db=CopyTable(H.db)
assert(H.openDB(db,CopyTable(H.char)) and H.apply())
local nextFlavor=ui.palette
assert(db.theme=="random" and db.views.left.flavors[2]=="random" and db.lastRandomFlavor==nextFlavor.id and nextFlavor~=first)
group=H.viewSettings("left"); base,shift=view(group.widgets[1]),view(group.widgets[2])
assert(ui.paletteFor(base.deck)==nextFlavor and ui.paletteFor(shift.deck)==nextFlavor)
local p=H.viewPosition(shift); p.dockTo,p.dockSide=base.settings.id,1; H.positionBars()
assert(not base.flavorButton:IsVisible() and shift.flavorButton:IsVisible())
open(shift); entries.white.pick()
assert(H.db.theme=="white" and ui.paletteFor(shift.deck)==nextFlavor)
H.db.layout="tartarus"; assert(H.apply())
local pad=H.viewSettings("tartarus")
local thumb=view(pad.thumb); assert(thumb.flavorButton:IsVisible() and not view(pad.widgets[1]).flavorButton:IsVisible())
H.setThumbMode("detached"); thumb=view(pad.thumb); assert(thumb.flavorButton:IsVisible())
for _,wrapped in ipairs({true,false}) do
    env.setArtwork(H,wrapped and "wrapped" or "unwrapped")
    for _,side in ipairs({"left","right","both"}) do
        env.setWrapEnds(H,side)
        local gear,candy,lock=thumb.settingsButton,thumb.flavorButton,thumb.arrange
        assert(candy.point[2]==gear and gear.point[2]==lock)
        local toolsLeft=lock.point[4]-lock:GetWidth()/2+gear.point[4]-gear:GetWidth()+candy.point[4]-candy:GetWidth()
        local width=thumb.title:GetStringWidth()
        local titleEnd=thumb.header.point[4]+thumb.title.point[4]+width
        assert(titleEnd<=toolsLeft and (thumb.title:GetWidth()==0 or thumb.title:GetWidth()>=width))
    end
end
open(thumb); entries.random.pick(); assert(ui.palette==nextFlavor)
print("Verified quick flavor selection, per-load randomization, inherited and pinned flavors, combat, snapped groups, and detached thumb controls.")
