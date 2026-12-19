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
MenuVariants={GetDefaultContextMenuMixin=function() return {} end}
AnchorUtil={CreateAnchor=function(_,owner) return {owner=owner} end}
MenuTemplates={
    AttachBasicButton=function(row,w,h)
        local heart=CreateFrame("Button",nil,row)
        heart:SetSize(w,h)
        function heart:AttachFontString()
            self.glyph=self:CreateFontString()
            return self.glyph
        end
        row.heart=heart
        return heart
    end,
    SetUtilityButtonTooltipText=function(heart,text) heart.tooltip=text end,
    SetUtilityButtonClickHandler=function(heart,click) heart:SetScript("OnClick",click) end,
}
MenuUtil={CreateRootMenuDescription=function()
    entries,order={},{}
    local menu={}
    function menu:SetGridMode(direction,columns) assert(direction==1 and columns==2) end
    function menu:CreateTitle(text) assert(text=="Shared flavor") end
    function menu:CreateRadio(label,selected,select,choice)
        assert(not entries[choice.id] and label:find(choice.name,1,true))
        order[#order+1]=choice.id
        local entry={selected=function() return selected(choice) end,pick=function() select(choice) end}
        function entry:GetData() return choice end
        function entry:SetTooltip(tip) assert(type(tip)=="function") end
        function entry:AddInitializer(init) self.init=init end
        entries[choice.id]=entry
        return entry
    end
    function menu:ReinitializeAll()
        for _,entry in pairs(entries) do
            if entry.init then
                local row=CreateFrame("Button",nil,self.owner)
                row.leftTexture1=row:CreateTexture(); row.leftTexture1:SetWidth(16)
                row.fontString=row:CreateFontString(); row.fontString:SetWidth(190)
                local w,h=entry.init(row,entry,self)
                assert(w>=206+row.heart:GetWidth() and h>=row.heart:GetHeight())
                entry.heart=row.heart
            end
        end
    end
    return menu
end}
local manager={}
function manager:OpenMenu(owner,menu,anchor)
    assert(owner:IsVisible() and anchor.owner==owner)
    self.menu=menu; menu.owner=owner
    menu:ReinitializeAll()
    return menu
end
function manager:GetOpenMenu() return self.menu end
Menu={GetManager=function() return manager end,PopulateDescription=function(build,owner,menu) build(owner,menu) end}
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
assert(randomRow.caption:GetText()=="Random flavor" and not H.db.lastRandomFlavor)
randomRow.scripts.OnClick(randomRow)
assert(H.db.theme=="random" and H.ui.flavorName("random")==field.caption:GetText())
entries.chocolate.pick()
env.combat=true
local live=H.live
entries.random.pick()
local first=ui.palette
assert(first~=ui.themes.chocolate and H.db.theme=="random" and entries.random.selected())
assert(field.caption:GetText()=="Random flavor ("..first.name..")")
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

-- A heart toggles independently of its radio. The same favorites and
-- the same per-load pick are available from Settings and the candy button.
local function click(b)
    assert(b and b:IsVisible())
    b.scripts.OnClick(b,"LeftButton",false)
end
local function row(name)
    for _,b in ipairs(H.editor.menuRows) do
        if b:IsVisible() and b.caption:GetText()==name then return b end
    end
    error("Missing flavor row "..name)
end
local function favorite(id)
    local h=row(ui.themes[id].name).heart
    assert(h and h:IsVisible())
    return h
end
local function menuHeart(id)
    local h=entries[id].heart
    assert(h and h:IsVisible())
    return h
end
local function noHeart(b) assert(not b.heart or not b.heart:IsShown()) end
local E=H.editor
H.selectTheme("chocolate")
H.openGlobalSettings()
click(E.globalTab)
click(field)
assert(not entries.randomFavorite and not entries.random.heart)
noHeart(row("Random flavor"))
for _,p in ipairs(ui.themeOrder) do
    assert(favorite(p.id).glyph:GetText()=="♡" and menuHeart(p.id).glyph:GetText()=="♡")
end
local normal=ui.flavorPalette("random")
local mint=favorite("mint")
mint.scripts.OnEnter(mint)
assert(GameTooltip.text=="Add Mint Chocolate to favorites")
click(mint)
assert(E.popup:IsVisible() and H.db.theme=="chocolate" and not H.db.lastRandomFavorite)
assert(E.menuRows[2]==row("Random favorite") and favorite("mint").glyph:GetText()=="♥")
noHeart(E.menuRows[2])
mint=favorite("mint"); mint.scripts.OnEnter(mint)
assert(GameTooltip.text=="Remove Mint Chocolate from favorites")
mint.scripts.OnLeave(mint)
click(row("Random favorite"))
assert(H.sharedFlavor()=="randomFavorite" and H.db.theme=="mint" and ui.palette==ui.themes.mint)
assert(field.caption:GetText()=="Random favorite (Mint Chocolate)")
assert(ui.flavorPalette("random")==normal and H.db.lastRandomFlavor==normal.id)
open(thumb)
assert(entries.randomFavorite.selected() and not entries.mint.selected() and not entries.randomFavorite.heart)
assert(order[1]=="random" and order[2]=="randomFavorite" and order[3]=="chocolate")
assert(menuHeart("mint").glyph:GetText()=="♥")
local active=H.live
env.combat=true
click(menuHeart("ruby"))
assert(menuHeart("ruby").glyph:GetText()=="♥" and ui.palette==ui.themes.mint)
click(menuHeart("mint"))
assert(ui.palette==ui.themes.ruby and H.db.theme=="ruby" and H.live==active and not H.pending)
assert(ui.flavorPalette("random")==normal)
click(menuHeart("mint"))
assert(ui.palette==ui.themes.ruby)
env.combat=false
click(E.deviceTab)
local device=E.studio.buttons.flavor
click(device)
assert(favorite("mint").glyph:GetText()=="♥")
noHeart(E.menuRows[1])
assert(E.menuRows[2]==row("Random flavor") and E.menuRows[3]==row("Random favorite"))
local previous=pad.theme
click(favorite("white"))
assert(favorite("white").glyph:GetText()=="♥" and pad.theme==previous and E.popup:IsVisible())
click(favorite("white"))
assert(favorite("white").glyph:GetText()=="♡" and not H.db.favoriteFlavors.white and pad.theme==previous)
click(row("Random favorite"))
assert(pad.theme=="randomFavorite")
H.setFlavor(pad.widgets[1],nil,"randomFavorite")
H.setFlavor(pad.widgets[1],2,"randomFavorite")
H.setFlavor(pad.thumb,nil,"randomFavorite")
H.setFlavor(pad.thumb,3,"randomFavorite")
local db=CopyTable(H.db)
assert(H.openDB(db,CopyTable(H.char)) and H.apply())
pad=H.viewSettings("tartarus"); thumb=view(pad.thumb)
assert(H.sharedFlavor()=="randomFavorite" and H.db.theme=="mint" and ui.palette==ui.themes.mint)
assert(ui.paletteFor(thumb.deck)==ui.palette)
assert(pad.theme=="randomFavorite" and pad.flavors[2]=="randomFavorite")
open(thumb)
click(menuHeart("ruby"))
click(menuHeart("mint"))
assert(not entries.randomFavorite and entries.mint.selected() and H.sharedFlavor()=="mint")
assert(pad.theme=="mint" and pad.widgets[1].theme=="mint" and pad.flavors[2]=="mint")
assert(pad.thumb.theme=="mint" and pad.thumb.flavors[3]=="mint" and not next(H.db.favoriteFlavors))
assert(ui.paletteFor(thumb.deck)==ui.themes.mint and not H.db.favoriteOnLoad)
click(menuHeart("ruby"))
assert(order[2]=="randomFavorite" and entries.mint.selected())
entries.randomFavorite.pick()
assert(ui.palette==ui.themes.ruby and ui.paletteFor(thumb.deck)==ui.themes.mint)
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
assert(ui.palette==ui.themes.ruby)
assert(H.openDB({favoriteOnLoad=true,favoriteFlavors={missing=true,random=true,mint="yes",ruby=false}},{}))
assert(not next(H.db.favoriteFlavors) and not H.db.favoriteOnLoad and not ui.isFlavorChoice("randomFavorite"))
assert(#ui.flavorChoices==#ui.themeOrder+1)
print("Verified hearts in both pickers, shared favorites, independent draws, combat, reload, override fallback and stale data.")
