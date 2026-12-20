local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local ui,E=H.ui,H.editor
local function click(button) button.scripts.OnClick(button) end
local function choose(button,name)
    click(button)
    for _,row in ipairs(E.menuRows) do
        if row:IsShown() and row.caption:GetText()==name then click(row); return end
    end
    error("Missing menu choice "..name)
end
local function view(fixed)
    for v in pairs(H.editMode.handles) do
        if env.legacyWidgetID(v)==fixed and v.root:IsVisible() then return v end
    end
    error("Missing view")
end
local function key(tiles,id)
    for _,b in ipairs(tiles) do if b.key.id==id and b:IsShown() then return b end end
    error("Missing key "..id)
end
local function color(actual,expected)
    for i,value in ipairs(expected) do assert(actual[i]==value) end
end
local function checkView(v,id,name,wrapped)
    local p=ui.themes[id]
    if wrapped==nil then wrapped=H.db.barArtwork=="wrapped" end
    local prefix=wrapped and p.artwork or p.bare
    if wrapped then
        assert(v.shell.tex==ui.media..prefix..(v.layout.rows and "Jacket.blp" or name))
        assert(v.leftStamp.tex==ui.media..p.artwork.."WrapperStamp" and v.rightStamp.tex==v.leftStamp.tex)
    else
        assert(not v.shell:IsVisible())
    end
    if H.hasChocolateArtwork() then
        assert(v.sculpture.base:IsVisible() and v.sculpture.base.tex:find(ui.media..p.artwork.."Tablet",1,true))
    end
    local paper=wrapped and H.hasChocolateArtwork()
    assert(v.rollBody:IsShown()==paper)
    assert(v.leftStamp:IsShown()==(paper and v.wrappedLeft))
    assert(v.rightStamp:IsShown()==(paper and v.wrappedRight))
    if paper then
        color(v.title.shadowColor,p.wrapperShadow)
    else
        assert(v.title.fontFile==STANDARD_TEXT_FONT)
    end
    assert(v.headerPaper:IsShown()==paper and v.arrange.seal:IsShown()==paper)
    assert(v.settingsButton.seal:IsShown()==paper)
    local visible=0
    for other in pairs(H.editMode.handles) do if other.root:IsVisible() and not other.isThumb then visible=visible+1 end end
    assert(v.foilTab:IsShown()==(visible>1 and v.activeCaption) and not v.printMark:IsShown())
    assert(v.settingsButton.sealStock:IsShown()==paper and v.settingsButton.sealStock.tex==ui.media..p.artwork.."WrapperLabel")
    color(v.settingsButton.icon.tint,paper and p.wrapperInk or p.hudInk)
    if paper then
        assert(v.headerPaper.tex==(v.layout.family=="tartarus" and ui.media..p.artwork.."SamplerThumbHeader.blp" or ui.compactMedia..p.artwork.."WrapperHeaderEnds.blp"))
        color(v.title.textColor,p.wrapperInk)
    end
    local b=v.tiles[1]
    local cap=p.bandedKeys and "StrawberryKeycap" or "Keycap"
    assert(b.cap.tex==ui.media..p.artwork..cap)
    local pressed=p.artwork..cap.."Down"
    if b.baked then
        pressed=v.layout.family=="tartarus" and p.artwork.."SamplerDown.blp"
            or "Compact\\"..((p.artwork=="PeanutCups" or p.artwork=="Smores") and p.artwork or prefix)..name.."Down.blp"
    end
    assert(b.pressedCap.tex==ui.media..pressed)
    assert(b.iconShape==(b.baked and not b.depressed and H.castFaces[p.artwork]
            or b.depressed and H.actionFaces[p.artwork.."Down"] or H.actionFaces[p.artwork]))
    assert(b.currentSpellBorder.tex==ui.media..p.artwork.."KeyRims" and b.currentSpellBorder.allPoints==b)
    color(b.currentSpellBorder.tint,p.queueInk); color(b.keyRims[2].tint,p.procInk)
    color(b.assisted.tint,p.procInk); color(b.lowMark.tint,p.resourceInk); color(b.lockoutMark.tint,p.warningInk)
    color(b.cd.swipeColor,p.cooldownSwipe); color(b.lockout.swipeColor,p.lockoutSwipe)
    color(b.legend.textColor,p.lightKeyInk)
    assert(b.legend.outline==((b.baked or p.plainPrint) and "" or "OUTLINE"))
end
env.movementBindings={MOVEFORWARD={"W"}}
HandCasterDB={layout="ansi",mode="fixed",layerThemes={[3]="obsolete",[90]="ruby"},layerWrappers={[3]="wrong",[90]=false}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(not next(H.db.layerThemes) and H.db.layerWrappers==nil)
local spell={kind="spell",id=810}
assert(H.put("F",1,spell) and H.apply())
H.openEditor("F",1); click(E.widgetTab)
local flavor=E.flavorRow.choice
local function inspect(layer)
    local group=H.viewSettings(H.db.layout)
    H.openEditor(nil,layer,H.barForLayer(group,layer))
    assert(E.widgetTab.selected and E.stylePane:IsVisible())
end
local function shared(field,value)
    click(E.globalTab); choose(field,value)
end
local base,shift=view(1),view(2)
env.downKeys.F=true; H.refreshHUD(false)
local held=key(base.tiles,"F")
local snapshot,route,spellIcon=H.live,env.overrides.F.target,held.icon.tex
env.combat=true
inspect(2)
assert(E.flavorRow.source:GetText()=="Inherited from Bar 2")
choose(flavor,"Ruby Chocolate")
assert(flavor.caption:GetText()=="Ruby Chocolate" and H.db.views.ansi.flavors[2]=="ruby")
checkView(base,"chocolate","TypingKeysFull",true); checkView(shift,"ruby","TypingKeysFull",true)
color(key(base.tiles,"W").arrow.tint,ui.themes.chocolate.keySecondary)
shared(flavor,"Red Velvet")
checkView(base,"redvelvet","TypingKeysFull",true); checkView(shift,"ruby","TypingKeysFull",true)
color(E.keyTitle.textColor,ui.themes.redvelvet.accent)
assert(held.icon.tex==spellIcon and held.depressed and held.pressedCap:IsShown())
assert(H.live==snapshot and env.overrides.F.target==route and not H.pending)
click(E.controlTab); choose(E.layerChoice,"Shift")
assert(E.art.shell.tex==ui.media.."RubyJacket.blp")
color(key(E.keys,"G").legend.textColor,ui.themes.ruby.keyInk)
click(E.widgetTab); inspect(2)
-- Either preference can match the current global setting and still be pinned.
inspect(2); choose(flavor,"Red Velvet"); shared(flavor,"Dark Chocolate")
checkView(shift,"redvelvet","TypingKeysFull",true)
inspect(2); choose(flavor,"Inherit from Bar 2")
assert(not H.db.views.ansi.flavors[2] and flavor.caption:GetText()=="Dark Chocolate")
checkView(shift,"dark","TypingKeysFull",true)
-- Changing bar artwork in combat stages geometry; even a modifier repaint keeps the live wrapper.
env.setArtwork(H,"unwrapped"); env.mods=1; env.event("MODIFIER_STATE_CHANGED")
assert(H.pending and H.live==snapshot and shift.headerPaper:IsVisible())
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); env.mods=0
checkView(shift,"dark","TypingKeysFull",false)
env.widgetLayout(H,false); assert(H.apply()); H.refreshEditor()
assert(E.styleTarget:IsVisible() and flavor:IsVisible())
local ids={"mint","neapolitan","ube","pretzel","espresso","peppermintbark","coconut","redvelvet"}
for i,id in ipairs(ids) do
    choose(E.styleTarget,H.layers[i].name.." layer"); choose(flavor,ui.themes[id].name)
end
local changing=view(nil)
env.combat=true; snapshot=H.live
for mask=0,7 do
    env.mods=mask; env.event("MODIFIER_STATE_CHANGED")
    checkView(changing,ids[mask+1],"TypingKeysFull",false)
    assert(key(changing.tiles,"F").depressed and ui.palette.id=="dark" and H.live==snapshot and not H.pending)
end
choose(flavor,"Inherit from Base bar"); ids[8]="dark"
checkView(changing,"dark","TypingKeysFull",false)
env.combat=false; env.mods=0; env.downKeys.F=false
-- An unrelated device follows Global, while the original keeps its layer choices.
click(E.globalTab); choose(E.device,"Tartarus Pro"); env.widgetLayout(H,true,true)
assert(H.apply())
for _,mode in ipairs({"Left wrapped","Unwrapped","Keycaps only"}) do
    choose(E.bg,mode)
    for i,id in ipairs(ids) do
        checkView(view(i),"dark","Sampler.blp",mode=="Left wrapped")
        assert(view(i).shell:IsShown()==(mode=="Left wrapped"))
        assert(view(i).sculpture.base:IsVisible()==(mode~="Keycaps only"))
    end
end
local saved=CopyTable(H.db)
H.openDB(saved,{}); assert(H.apply())
assert(H.db.theme=="dark" and H.db.barArtwork=="keycaps" and H.db.views.ansi.flavors[1]=="mint" and not H.db.views.ansi.flavors[8] and not next(H.db.views.tartarusPro.flavors))
assert(H.db.layerWrappers==nil and H.db.layerEnds==nil)
print("Passed flavor inheritance and overrides with global artwork, eight simultaneous layers, live modifier switching in combat, editor previews, wrappers, pressed and loose keys, device switching and persistence.")
