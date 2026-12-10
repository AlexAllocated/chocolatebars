local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("HandCaster.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("HandCaster",H) end
end
local ui=H.ui
local function click(button) button.scripts.OnClick(button) end
local function sameColor(actual,expected)
    assert(actual and #actual==#expected)
    for i,channel in ipairs(expected) do assert(actual[i]==channel) end
end
local function luminance(color)
    local sum=0
    for i,weight in ipairs({.2126,.7152,.0722}) do
        local c=color[i]
        sum=sum+weight*(c<=.04045 and c/12.92 or ((c+.055)/1.055)^2.4)
    end
    return sum
end
local function readable(palette,fg,bg)
    local a,b=luminance(palette[fg]),luminance(palette[bg])
    assert((math.max(a,b)+.05)/(math.min(a,b)+.05)>=4.5, palette.name.." "..fg.." on "..bg)
end

assert(ui.palette.name=="Chocolate" and ui.themeOrder[1]==ui.palette)
assert(H.openDB({version=1},{}).theme=="chocolate")
assert(H.openDB({theme="retired"},{}).theme=="chocolate")
assert(H.openDB({theme="classic"},{}).theme=="classic" and ui.palette.name=="Gilded")
assert(H.openDB({theme="gruvbox"},{}).theme=="gruvbox" and ui.palette.name=="Gruvbox")
env.movementBindings={MOVEFORWARD={"W"}}
env.event("ADDON_LOADED","HandCaster"); env.event("PLAYER_LOGIN")
assert(H.db.theme=="chocolate")
H.db.layout="ansi"; H.db.mode="fixed"
assert(H.put("F",1,{kind="spell",id=810}) and H.apply())
local binding=env.overrides.F.target
local E=H.editor
H.openEditor("F",1)
H.openMappingPicker("spell")
local spellIcon=E.mappingRows[1].icon
local spellTexture=spellIcon.tex
click(E.appearanceTab)
local function tile(view,id)
    for _,key in ipairs(view.tiles) do if key.key.id==id then return key end end
end
local views={}
for view in pairs(H.editMode.handles) do
    if view.root:IsVisible() then views[view.fixed]=view end
end
assert(views[1] and views[2])
local held=tile(views[1],"F")
env.downKeys.F=true
H.refreshHUD(false)
assert(held.depressed)
local activeSnapshot=H.live
env.combat=true
assert(#ui.themeOrder==12 and ui.themeOrder[2]==ui.themes.unwrapped)
for i,palette in ipairs(ui.themeOrder) do
    click(E.theme)
    local row=E.menuRows[i]
    assert(row.caption:GetText()==palette.name)
    sameColor(row.swatches.accent.color,palette.accent)
    click(row)
    assert(H.db.theme==palette.id and ui.palette==palette and E.theme.caption:GetText()==palette.name)
    assert(H.live==activeSnapshot and env.overrides.F.target==binding and not H.pending and held.depressed)
    sameColor(E.inspector.backdropColor,palette.deep)
    sameColor(E.keyTitle.textColor,palette.accent)
    sameColor(E.choose.caption.textColor,palette.onPrimary)
    sameColor(E.pickerTitle.textColor,palette.ink)
    for _,view in ipairs(views) do
        local art=ui.media..(({chocolate="Chocolate",unwrapped="Unwrapped"})[palette.id] or "")
        assert(view.shell.tex==art.."TypingKeysFull" and view.palm.tex==art.."TartarusPalm")
        assert(tile(view,"F").pressedCap.tex==art.."TypingKeysFullDown")
        sameColor(view.shell.tint,palette.hardware)
        assert(view.shell.desaturated==(palette.id=="monochrome"))
        sameColor(tile(view,"F").pressedCap.tint,palette.hardware)
        sameColor(view.indicator.color,palette.hudAccent)
    end
    sameColor(tile(views[1],"W").arrow.tint,palette.hudSecondary)
    assert(not spellIcon.desaturated)
    sameColor(spellIcon.tint,palette.white); assert(spellIcon.tex==spellTexture)
    for _,colors in ipairs({{"muted","surface"},{"ink","surface"},{"accent","hover"},{"accent","selected"},
            {"onPrimary","primary"},{"onPrimary","primaryHover"},{"hudMuted","rail"}}) do
        readable(palette,colors[1],colors[2])
    end
end
env.combat=false
click(E.theme); click(E.menuRows[1])
click(E.appearanceDevice)
assert(not E.menuRows[1].swatches.accent:IsShown())
click(E.menuRows[1])
assert(H.db.layout=="tartarus" and ui.palette==ui.themes.chocolate)
click(E.bg); click(E.controlTab)
local first=E.keys[1]
assert(not first.baked and first.cap:IsShown() and first.cap.tex==ui.media.."ChocolateKeycap")
sameColor(first.cap.tint,ui.palette.hardware)
H.selectTheme("unwrapped")
assert(first.cap.tex==ui.media.."ChocolateKeycap")
for id,cap in pairs({K1="Keycap",PADN="PadKey",WC="Roller"}) do
    local control=tile(views[1],id)
    assert(control.cap.tex==ui.media.."Chocolate"..cap)
    assert(control.pressedCap.tex==ui.media.."Chocolate"..cap.."Down")
end
H.db.artwork=true; H.db.palm=true
for layout,name in pairs({ansi="TypingKeysFull",left="TypingKeysLeft",right="TypingKeysRight",tartarus="TartarusV2"}) do
    H.db.layout=layout
    assert(H.apply()); H.refreshEditor()
    local path=ui.media.."Unwrapped"..name
    assert(views[1].shell.tex==path and E.art.shell.tex==path)
    assert(views[1].tiles[1].pressedCap.tex==path.."Down")
    if layout=="tartarus" then
        assert(views[1].palm:IsShown() and views[1].palm.tex==ui.media.."UnwrappedTartarusPalm")
        assert(E.art.palm:IsShown() and E.art.palm.tex==views[1].palm.tex)
    end
end
local saved=CopyTable(H.db)
H.selectTheme("parchment")
assert(H.openDB(saved,{}).theme=="unwrapped" and ui.palette==ui.themes.unwrapped)
print("Passed twelve palettes, wrapped and unwrapped device art, readable UI states, migration and persistence, live combat switching, artwork, native icon colors, and picker reuse.")
