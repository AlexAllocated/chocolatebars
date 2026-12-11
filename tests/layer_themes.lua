local env=dofile("tests/runtime.lua")
local H={}
assert(loadfile("prototype/Tartarus.lua"))("chocolatebars",H)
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
    if wrapped==nil then wrapped=H.db.wrapped end
    local prefix=wrapped and p.artwork or p.bare
    assert(v.shell.tex==ui.media..prefix..name and v.palm.tex==ui.media..prefix.."TartarusPalm")
    assert(v.leftStamp.tex==ui.media..p.artwork.."WrapperStamp" and v.rightStamp.tex==v.leftStamp.tex)
    local paper=wrapped and H.db.artwork
    assert(v.rollBody:IsShown()==(paper and v.layout.family=="keyboard"))
    assert(v.leftStamp:IsShown()==(paper and v.wrappedLeft and (v.layout.family=="keyboard" or v.hemPalm==true)))
    if paper then
        color(v.title.shadowColor,p.wrapperShadow)
    else
        assert(v.title.fontFile==STANDARD_TEXT_FONT)
    end
    assert(v.headerPaper:IsShown()==paper and v.arrange.seal:IsShown()==paper)
    assert(v.settingsButton.seal:IsShown()==paper)
    local visible=0
    for other in pairs(H.editMode.handles) do if other.root:IsVisible() then visible=visible+1 end end
    assert(v.foilTab:IsShown()==(visible>1 and v.activeCaption) and not v.printMark:IsShown())
    assert(v.settingsButton.sealStock:IsShown()==paper and v.settingsButton.sealStock.tex==ui.media..p.artwork.."WrapperLabel")
    color(v.settingsButton.icon.tint,paper and p.wrapperInk or p.hudInk)
    if paper then
        assert(v.headerPaper.tex==ui.media..p.artwork.."WrapperHeaderEnds")
        color(v.title.textColor,p.wrapperInk)
    end
    local b=v.tiles[1]
    local cap=p.bandedKeys and "StrawberryKeycap" or "Keycap"
    assert(b.cap.tex==ui.media..p.artwork..cap)
    assert(b.pressedCap.tex==ui.media..(b.baked and (prefix..name.."Down") or (p.artwork..cap.."Down")))
    assert(b.iconShape==(b.depressed and H.actionFaces[p.artwork.."Down"] or H.actionFaces[p.artwork]))
    assert(b.currentSpellBorder.tex==ui.media..p.artwork.."KeyRims" and b.currentSpellBorder.allPoints==b)
    color(b.currentSpellBorder.tint,p.queueInk); color(b.keyRims[2].tint,p.procInk)
    color(b.assisted.tint,p.procInk); color(b.lowMark.tint,p.resourceInk); color(b.lockoutMark.tint,p.warningInk)
    color(b.cd.swipeColor,p.cooldownSwipe); color(b.lockout.swipeColor,p.lockoutSwipe)
    color(b.legend.textColor,p.lightKeyInk)
    assert(b.legend.outline==(p.plainPrint and "" or "OUTLINE"))
end
env.movementBindings={MOVEFORWARD={"W"}}
HandCasterDB={layout="ansi",mode="fixed",layerThemes={[3]="obsolete",[90]="ruby"},layerWrappers={[3]="wrong",[90]=false}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(not next(H.db.layerThemes) and not next(H.db.layerWrappers))
local spell={kind="spell",id=810}
assert(H.put("F",1,spell) and H.apply())
H.openEditor("F",1); click(E.widgetTab)
local flavor=E.styleRows.theme.choice
local paper=E.styleRows.wrapped.choice
local function inspect(layer)
    local group=H.viewSettings(H.db.layout)
    H.openEditor(nil,layer,H.barForLayer(group,layer))
end
local function shared(field,value)
    click(E.defaults); choose(field,value)
end
local base,shift=view(1),view(2)
env.downKeys.F=true; H.refreshHUD(false)
local held=key(base.tiles,"F")
local snapshot,route,spellIcon=H.live,env.overrides.F.target,held.icon.tex
env.combat=true
inspect(2)
assert(paper.caption:GetText()=="Wrapped" and E.styleRows.theme.source:GetText()=="Inherited from Bar 2 (shared defaults)")
choose(paper,"Unwrapped")
checkView(shift,"chocolate","TypingKeysFull",false); checkView(base,"chocolate","TypingKeysFull",true)
assert(H.db.layerWrappers[2]==false and not H.db.layerThemes[2])
choose(flavor,"Ruby Chocolate")
assert(flavor.caption:GetText()=="Ruby Chocolate" and H.db.layerThemes[2]=="ruby")
checkView(base,"chocolate","TypingKeysFull",true); checkView(shift,"ruby","TypingKeysFull",false)
color(key(base.tiles,"W").arrow.tint,ui.themes.chocolate.keySecondary)
shared(flavor,"Red Velvet")
checkView(base,"redvelvet","TypingKeysFull",true); checkView(shift,"ruby","TypingKeysFull",false)
color(E.keyTitle.textColor,ui.themes.redvelvet.accent)
assert(held.icon.tex==spellIcon and held.depressed and held.pressedCap:IsShown())
assert(H.live==snapshot and env.overrides.F.target==route and not H.pending)
click(E.controlTab); choose(E.layerChoice,"Shift")
assert(E.art.shell.tex==ui.media.."RubyBareTypingKeysFull")
color(key(E.keys,"G").legend.textColor,ui.themes.ruby.keyInk)
click(E.widgetTab); inspect(2)
choose(paper,"Wrapped")
shared(paper,"Unwrapped")
checkView(base,"redvelvet","TypingKeysFull",false); checkView(shift,"ruby","TypingKeysFull",true)
-- Either preference can match the current global setting and still be pinned.
inspect(2); choose(flavor,"Red Velvet"); shared(flavor,"Dark Chocolate")
checkView(shift,"redvelvet","TypingKeysFull",true)
inspect(2); choose(flavor,"Inherit from Bar 2")
assert(not H.db.layerThemes[2] and flavor.caption:GetText()=="Dark Chocolate")
checkView(shift,"dark","TypingKeysFull",true)
choose(paper,"Inherit from Bar 2")
assert(H.db.layerWrappers[2]==nil and paper.caption:GetText()=="Unwrapped")
checkView(shift,"dark","TypingKeysFull",false)
env.combat=false
env.widgetLayout(H,false); assert(H.apply()); H.refreshEditor()
assert(E.styleTarget:IsVisible() and flavor:IsVisible())
local ids={"mint","neapolitan","ube","pretzel","espresso","peppermintbark","coconut","redvelvet"}
local wrappers={true,false,true,nil,false,nil,true,true}
for i,id in ipairs(ids) do
    choose(E.styleTarget,H.layers[i].name.." layer"); choose(flavor,ui.themes[id].name)
    if wrappers[i]~=nil then choose(paper,wrappers[i] and "Wrapped" or "Unwrapped") end
end
local changing=view(nil)
env.combat=true; snapshot=H.live
for mask=0,7 do
    env.mods=mask; env.event("MODIFIER_STATE_CHANGED")
    checkView(changing,ids[mask+1],"TypingKeysFull",wrappers[mask+1])
    assert(key(changing.tiles,"F").depressed and ui.palette.id=="dark" and H.live==snapshot and not H.pending)
end
choose(flavor,"Inherit from Base bar"); ids[8]="dark"
checkView(changing,"dark","TypingKeysFull",true)
choose(paper,"Inherit from Base bar"); wrappers[8]=nil
shared(paper,"Wrapped"); checkView(changing,"dark","TypingKeysFull",true)
env.combat=false; env.mods=0; env.downKeys.F=false
-- The same eight choices follow the device and survive switching display modes and logging in.
choose(E.device,"Tartarus V2"); click(E.generalTab); click(E.palm); env.widgetLayout(H,true,true)
assert(H.apply())
for i,id in ipairs(ids) do checkView(view(i),id,"TartarusV2",wrappers[i]); assert(view(i).palm:IsShown()) end
click(E.bg)
for i,id in ipairs(ids) do checkView(view(i),id,"TartarusV2",wrappers[i]); assert(not view(i).shell:IsShown()) end
inspect(2); choose(paper,"Wrapped"); wrappers[2]=true
shared(paper,"Unwrapped")
for i,id in ipairs(ids) do checkView(view(i),id,"TartarusV2",wrappers[i]) end
local saved=CopyTable(H.db)
H.openDB(saved,{}); assert(H.apply())
assert(H.db.theme=="dark" and not H.db.wrapped and H.db.layerThemes[1]=="mint" and not H.db.layerThemes[8])
assert(H.db.layerWrappers[2]==true and H.db.layerWrappers[5]==false and H.db.layerWrappers[8]==nil)
H.db.artwork=true; assert(H.apply())
for i,id in ipairs(ids) do checkView(view(i),id,"TartarusV2",wrappers[i]); assert(view(i).palm:IsShown()) end
print("Passed independent inheritance and overrides for flavor and wrapper, eight simultaneous layers, live modifier switching in combat, editor previews, wrappers, pressed and loose keys, device switching and persistence.")
