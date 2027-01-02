local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local ui=H.ui
ChocolateBarsDB={layout="left",wrapperAnimations=false}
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
        local action=CreateFrame("Button",nil,row)
        action:SetSize(w,h)
        function action:AttachFontString()
            self.glyph=self:CreateFontString()
            return self.glyph
        end
        row.flavorAction=action
        return action
    end,
    SetUtilityButtonTooltipText=function(action,text) action.tooltip=text end,
    SetUtilityButtonClickHandler=function(action,click) action:SetScript("OnClick",click) end,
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
                function row.fontString:GetUnboundedStringWidth() return 190 end
                entry.chips={}
                function row:AttachTexture()
                    local chip=self:CreateTexture()
                    entry.chips[#entry.chips+1]=chip
                    return chip
                end
                local w,h=entry.init(row,entry,self)
                entry.width=w
                assert(w>=206+row.flavorAction:GetWidth() and h>=row.flavorAction:GetHeight())
                entry.flavorAction=row.flavorAction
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
local function checkChips(id,palette)
    local entry=entries[id]
    assert(#entry.chips==(palette and 3 or 0))
    if not palette then return end
    local edge=-entry.flavorAction:GetWidth()
    for i,role in ipairs({"chocolateColor","wrapperColor","accent"}) do
        local chip=entry.chips[i]
        assert(chip.point[1]=="RIGHT" and chip.point[2]<edge)
        for j=1,3 do assert(chip.color[j]==palette[role][j]) end
    end
    local first=entry.chips[1]
    assert(entry.width+first.point[2]-first:GetWidth()>206)
end
open(shift)
checkChips("random",nil)
for _,p in ipairs(ui.themeOrder) do checkChips(p.id,p) end
assert(entries.chocolate.selected() and not entries.random.selected() and not H.db.lastRandomFlavor)
for i,choice in ipairs(ui.flavorChoices) do assert(order[i]==choice.id) end
for i,id in ipairs(order) do
    if id=="peanutbuttercups" then assert(order[i+1]=="peanutbutter") end
end
assert(entries.peanutbuttercups and entries.peanutbutter)
assert(ui.themes.peanutbutter.artwork=="PeanutButter" and ui.themes.peanutbuttercups.artwork=="PeanutCups")
local cups=ui.themes.peanutbuttercups
assert(cups.wrapperColor[1]>cups.wrapperColor[2], "Cups keeps its orange wrapper")
for _,silver in ipairs({cups.foilColor,cups.highlight,cups.hudAccent}) do
    assert(silver[1]>.7 and silver[1]<silver[2] and silver[2]<silver[3] and silver[3]-silver[1]<.15,
        "Cups foil and active highlights should be cool silver")
end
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
    local h=row(ui.themes[id].name).flavorAction
    assert(h and h:IsVisible())
    return h
end
local function menuAction(id)
    local h=entries[id].flavorAction
    assert(h and h:IsVisible())
    return h
end
local function noAction(b) assert(not b.flavorAction or not b.flavorAction:IsShown()) end
local E=H.editor
H.selectTheme("chocolate")
H.openGlobalSettings()
click(E.globalTab)
click(field)
assert(not entries.randomFavorite and menuAction("random").glyph:GetText()=="⚄")
assert(row("Random flavor").flavorAction.glyph:GetText()=="⚄")
for _,p in ipairs(ui.themeOrder) do
    assert(favorite(p.id).glyph:GetText()=="♡" and menuAction(p.id).glyph:GetText()=="♡")
end
local normal=ui.flavorPalette("random")
local mint=favorite("mint")
mint.scripts.OnEnter(mint)
assert(GameTooltip.text=="Add Mint Chocolate to favorites")
click(mint)
assert(E.popup:IsVisible() and H.db.theme=="chocolate" and not H.db.lastRandomFavorite)
assert(E.menuRows[2]==row("Random favorite") and favorite("mint").glyph:GetText()=="♥")
assert(E.menuRows[2].flavorAction.glyph:GetText()=="⚄")
mint=favorite("mint"); mint.scripts.OnEnter(mint)
assert(GameTooltip.text=="Remove Mint Chocolate from favorites")
mint.scripts.OnLeave(mint)
click(row("Random favorite"))
assert(H.sharedFlavor()=="randomFavorite" and H.db.theme=="mint" and ui.palette==ui.themes.mint)
assert(field.caption:GetText()=="Random favorite (Mint Chocolate)")
assert(ui.flavorPalette("random")==normal and H.db.lastRandomFlavor==normal.id)
open(thumb)
assert(entries.randomFavorite.selected() and not entries.mint.selected() and menuAction("randomFavorite").glyph:GetText()=="⚄")
checkChips("randomFavorite",ui.themes.mint)
checkChips("random",nil)
assert(order[1]=="random" and order[2]=="randomFavorite" and order[3]=="chocolate")
assert(menuAction("mint").glyph:GetText()=="♥")
local active=H.live
env.combat=true
click(menuAction("ruby"))
assert(menuAction("ruby").glyph:GetText()=="♥" and ui.palette==ui.themes.mint)
click(menuAction("mint"))
checkChips("randomFavorite",ui.themes.ruby)
assert(ui.palette==ui.themes.ruby and H.db.theme=="ruby" and H.live==active and not H.pending)
assert(ui.flavorPalette("random")==normal)
click(menuAction("mint"))
assert(ui.palette==ui.themes.ruby)
env.combat=false
click(E.deviceTab)
local device=E.studio.buttons.flavor
click(device)
assert(favorite("mint").glyph:GetText()=="♥")
noAction(E.menuRows[1])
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
click(menuAction("ruby"))
click(menuAction("mint"))
assert(not entries.randomFavorite and entries.mint.selected() and H.sharedFlavor()=="mint")
assert(pad.theme=="mint" and pad.widgets[1].theme=="mint" and pad.flavors[2]=="mint")
assert(pad.thumb.theme=="mint" and pad.thumb.flavors[3]=="mint" and not next(H.db.favoriteFlavors))
assert(ui.paletteFor(thumb.deck)==ui.themes.mint and not H.db.favoriteOnLoad)
click(menuAction("ruby"))
assert(order[2]=="randomFavorite" and entries.mint.selected())
entries.randomFavorite.pick()
assert(ui.palette==ui.themes.ruby and ui.paletteFor(thumb.deck)==ui.themes.mint)
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
assert(ui.palette==ui.themes.ruby)
assert(H.openDB({favoriteOnLoad=true,favoriteFlavors={missing=true,random=true,mint="yes",ruby=false}},{}))
assert(not next(H.db.favoriteFlavors) and not H.db.favoriteOnLoad and not ui.isFlavorChoice("randomFavorite"))
assert(#ui.flavorChoices==#ui.themeOrder+1)
print("Verified hearts in both pickers, shared favorites, independent draws, combat, reload, override fallback and stale data.")

-- Dice reroll the session choice without closing either picker. A roll
-- from an inherited field must not turn that field into an override.
E.panel:Hide()
assert(H.openDB({layout="left",wrapperAnimations=false,favoriteFlavors={mint=true,ruby=true}},{}))
assert(H.apply())
group=H.viewSettings("left")
local bar=group.widgets[1]
base=view(bar)
H.openGlobalSettings()
click(E.globalTab)
click(field)
local function die(name)
    local b=row(name).flavorAction
    assert(b and b:IsVisible() and b.glyph:GetText()=="⚄")
    return b
end
assert(not H.db.lastRandomFavorite and not H.db.lastRandomFlavor)
local roll=die("Random flavor")
roll.scripts.OnEnter(roll)
assert(GameTooltip.text=="Roll a new flavor")
roll.scripts.OnLeave(roll)
local initial=ui.palette
H.setWrapperAnimations(true)
click(roll)
assert(base.peeling and base.peeling.flavor==ui.palette.artwork)
assert(E.previewArt.peeling and E.previewArt.peeling.flavor==base.peeling.flavor)
H.setWrapperAnimations(false)
assert(H.sharedFlavor()=="random" and ui.palette~=initial and E.popup:IsVisible())
for i=1,8 do
    local old=ui.palette
    click(die("Random flavor"))
    assert(ui.palette~=old and ui.paletteFor(base.deck)==ui.palette)
    assert(field.caption:GetText()==ui.flavorName("random") and H.db.lastRandomFlavor==ui.palette.id)
    assert(not H.db.lastRandomFavorite and E.popup:IsVisible())
end
normal=ui.palette
click(die("Random favorite"))
assert(ui.palette~=normal and H.db.favoriteFlavors[ui.palette.id])
local pick=ui.palette
click(die("Random favorite"))
assert(ui.palette~=pick and H.db.favoriteFlavors[ui.palette.id])
assert(H.db.favoriteOnLoad and H.db.theme==ui.palette.id and ui.flavorPalette("random")==normal)
click(row("Random favorite"))
assert(not E.popup:IsVisible())
pick=ui.palette
click(E.deviceTab)
click(E.studio.buttons.flavor)
noAction(E.menuRows[1])
click(die("Random favorite"))
assert(group.theme==nil and ui.palette~=pick and H.db.theme==ui.palette.id)
assert(ui.paletteFor(base.deck)==ui.palette and E.popup:IsVisible())
pick=ui.palette
click(die("Random flavor"))
assert(group.theme=="random" and ui.palette==pick and H.db.lastRandomFavorite==pick.id)
assert(ui.paletteFor(base.deck)~=normal and ui.paletteFor(base.deck)~=pick)
normal=ui.paletteFor(base.deck)
H.openEditor(nil,nil,bar)
click(field)
click(die("Random flavor"))
assert(not bar.theme and ui.paletteFor(base.deck)~=normal)
-- If the bar already shows the other one of two favorites, switching
-- modes must change the bar even though the global pick stays the same.
local shown=ui.paletteFor(base.deck)
click(die("Random favorite"))
assert(bar.theme=="randomFavorite" and ui.palette~=shown and ui.paletteFor(base.deck)==ui.palette)
if not H.db.favoriteFlavors[shown.id] then assert(ui.palette~=pick) end
H.openEditor(nil,1,bar)
click(field)
pick=ui.palette
click(die("Random favorite"))
assert(not group.flavors[1] and ui.palette~=pick)
click(die("Random flavor"))
assert(group.flavors[1]=="random" and bar.theme=="randomFavorite")
assert(ui.paletteFor(base.deck)==ui.flavorPalette("random"))
click(E.globalTab)
click(E.bg)
for _,b in ipairs(E.menuRows) do if b:IsVisible() then noAction(b) end end
click(E.popup)
open(base)
local menu=manager.menu
local previousLive=H.live
env.combat=true
pick=ui.palette
normal=ui.flavorPalette("random")
click(menuAction("randomFavorite"))
assert(manager.menu==menu and entries.randomFavorite.selected() and ui.palette~=pick)
assert(ui.flavorPalette("random")==normal and ui.paletteFor(base.deck)==normal)
click(menuAction("random"))
assert(manager.menu==menu and entries.random.selected() and ui.palette~=normal)
assert(ui.paletteFor(base.deck)==ui.palette and H.live==previousLive and not H.pending)
env.combat=false
click(menuAction("mint"))
assert(menuAction("randomFavorite").tooltip=="Add a second favorite to roll a different one.")
click(menuAction("randomFavorite")); click(menuAction("randomFavorite"))
assert(H.db.favoriteOnLoad and ui.palette==ui.themes.ruby)
click(menuAction("ruby"))
assert(not entries.randomFavorite and entries.ruby.selected())
assert(not H.db.favoriteOnLoad and not next(H.db.favoriteFlavors))
print("Verified independent rerolls, shared picks, inheritance in all four scopes, one favorite, menu reuse and combat.")
