local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local ui=H.ui
local fonts={
    bounce="DejaVuSans-Bold.ttf", crest="DejaVuSerif-Bold.ttf",
    punch="LiberationSans-BoldItalic.ttf", swing="LiberationSerif-BoldItalic.ttf",
}
local locale=GetLocale and GetLocale()
local useGameFace=locale=="koKR" or locale=="zhCN" or locale=="zhTW"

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

local flavors={"Milk Chocolate","Dark Chocolate","White Chocolate","Peanut Butter Cups","Peanut Butter Chocolate","Cookies & Cream","Caramel Chocolate","Mint Chocolate","Chocolate Orange","Chocolate Cherry Float",
    "S'mores","Honeycomb Crunch","Ruby Chocolate","Pistachio Praline","Chocolate Wafer","Birthday Cake","Red Velvet","Ube White Chocolate","Chocolate-Dipped Pretzel","Neapolitan","Espresso Truffle","Peppermint Bark","Toasted Coconut","Brownie","Macadamia"}
assert(ui.palette.name==flavors[1] and ui.themeOrder[1]==ui.palette and #ui.themeOrder==#flavors)
for i,palette in ipairs(ui.themeOrder) do
    assert(palette.name==flavors[i])
    assert(H.openDB({theme=palette.id},{}).barArtwork=="wrapped")
    assert(H.openDB({theme=palette.id,wrapped=false},{}).barArtwork=="unwrapped")
end
for _,save in ipairs({{version=1},{theme="chocolate"},{theme="unwrapped"},{theme="classic"},{theme="gruvbox"}}) do
    local wrapped=save.theme==nil or save.theme=="chocolate"
    local action={kind="spell",id=810}
    local char={assignments={keyboard={F={[1]=action}}}}
    local db=H.openDB(save,char)
    assert(db.theme=="chocolate" and (db.barArtwork=="wrapped")==wrapped and char.assignments.keyboard.F[1]==action)
    assert((H.openDB(db,char).barArtwork=="wrapped")==wrapped)
end
env.movementBindings={MOVEFORWARD={"W"}}
HandCasterDB={inactiveCues={matte=false,foil=false,fade=true}} -- Check each flavor at its original finish.
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.db.theme=="chocolate" and H.db.barArtwork=="wrapped")
H.db.layout="ansi"; env.widgetLayout(H,true)
assert(H.put("F",1,{kind="spell",id=810}) and H.apply())
local binding=env.overrides.F.target
local E=H.editor
H.openEditor("F",1)
H.openMappingPicker("spell")
local spellIcon=E.mappingRows[1].icon
local spellTexture=spellIcon.tex
click(E.widgetTab); click(E.globalTab)
local flavor,paper=E.flavorRow.choice,E.bg
local function tile(view,id)
    for _,key in ipairs(view.tiles) do if key.key.id==id then return key end end
end
local views={}
for view in pairs(H.editMode.handles) do
    if view.root:IsVisible() then views[env.legacyWidgetID(view)]=view end
end
assert(views[1] and views[2])
local held=tile(views[1],"F")
env.downKeys.F=true
H.refreshHUD(false)
assert(held.depressed)
local activeSnapshot=H.live
env.combat=true

for i,palette in ipairs(ui.themeOrder) do
    local previousWrapper=H.db.barArtwork
    activeSnapshot=H.live; binding=env.overrides.F.target; env.combat=true
    click(flavor)
    local index=i+1 -- Random flavor precedes the fixed flavors.
    local row=E.menuRows[index]
    assert(row.caption:GetText()==palette.name)
    local rows=math.ceil((#flavors+1)/2)
    assert(row.point[2]==(index<=rows and 4 or 284) and row.point[3]==-4-((index-1)%rows)*27)
    assert(E.menuBox:GetHeight()==rows*27+8 and E.menuBox:GetWidth()==560)
    sameColor(row.swatches.chocolateColor.color,palette.chocolateColor)
    sameColor(row.swatches.wrapperColor.color,palette.wrapperColor)
    sameColor(row.swatches.accent.color,palette.accent)
    click(row)
    assert(H.db.theme==palette.id and ui.palette==palette and flavor.caption:GetText()==palette.name)
    assert(H.live==activeSnapshot and env.overrides.F.target==binding and not H.pending and held.depressed)
    sameColor(E.inspector.backdropColor,palette.deep)
    sameColor(E.keyTitle.textColor,palette.accent)
    sameColor(E.choose.caption.textColor,palette.onPrimary)
    sameColor(E.pickerTitle.textColor,palette.ink)
    assert(H.db.barArtwork==previousWrapper)
    for _,wrapped in ipairs({false,true,false}) do
        env.combat=false; click(E.globalTab); click(paper); click(E.menuRows[wrapped and 1 or 4])
        assert((H.db.barArtwork=="wrapped")==wrapped and H.db.theme==palette.id and paper.caption:GetText()==(wrapped and "Left wrapped" or "Unwrapped"))
        local art=ui.media..(wrapped and palette.artwork or palette.bare)
        local labelArt=ui.media..palette.artwork.."WrapperLabel"
        assert(E.previewCaption:IsShown()==wrapped)
        for _,view in ipairs(views) do
            assert(not view.foilTab:IsShown() and not view.printMark:IsShown() and not view.underline:IsShown())
            for _,button in ipairs({view.arrange,view.settingsButton,view.flavorButton}) do
                assert(button.sealStock:IsShown()==wrapped and button.sealStock.tex==labelArt)
            end
            local alpha=view.activeCaption and 1 or H.live.inactive
            assert(view.header:GetAlpha()==1 and tile(view,"F").face:GetAlpha()==alpha)
            assert(view.leftStamp:GetAlpha()==1 and view.settingsButton:GetAlpha()==1)
            assert(view.shell:GetAlpha()==1)
            if wrapped then assert(view.shell.tex==art.."Jacket.blp") else assert(not view.shell:IsVisible()) end
            local pressed=ui.compactMedia..((wrapped or palette.artwork=="PeanutCups" or palette.artwork=="Smores") and palette.artwork or palette.bare)
            assert(tile(view,"F").pressedCap.tex==pressed.."TypingKeysFullDown.blp")
            sameColor(view.shell.tint,palette.hardware)
            assert(not view.shell.desaturated)
            sameColor(tile(view,"F").pressedCap.tint,palette.hardware)
            assert(view.headerPaper:IsShown()==wrapped and view.arrange.seal:IsShown()==wrapped)
            assert(view.settingsButton.seal:IsShown()==wrapped)
            sameColor(view.settingsButton.icon.tint,wrapped and palette.wrapperInk or palette.hudInk)
            assert(view.rail:IsShown()~=wrapped and view.arrange.rail:IsShown()~=wrapped)
            local expected=wrapped and not useGameFace and ui.media.."Fonts\\"..fonts[palette.lettering] or STANDARD_TEXT_FONT
            assert(view.title.fontFile==expected and view.title.fontSize==(wrapped and 15 or 12))
            assert(E.previewCaption.fontFile==expected)
            if wrapped then
                sameColor(view.title.textColor,palette.wrapperInk)
                for channel=1,3 do
                    assert(view.title.shadowColor[channel]==palette.wrapperShadow[channel])
                    assert(E.previewCaption.shadowColor[channel]==palette.wrapperShadow[channel])
                end
                for _,button in ipairs({view.arrange,view.settingsButton,view.flavorButton}) do
                    sameColor(button.icon.tint,palette.wrapperInk)
                    sameColor(button.seal.tint,palette.wrapperInk)
                    sameColor(button.sealHighlight.tint,palette.wrapperInk)
                end
                assert(view.title.outline=="" and view.headerPaper.tex==(view.layout.family=="tartarus" and ui.media..palette.artwork.."SamplerThumbHeader.blp" or ui.compactMedia..palette.artwork.."WrapperHeaderEnds.blp"))
            end
        end
        assert(held.depressed and held.pressedCap:IsShown() and env.overrides.F.target==binding and not H.pending)
    end
    -- Held keys can change flavor during combat. Check both states and the
    -- layers that would otherwise paint an opaque square over the bevel.
    for _,key in ipairs({held,tile(views[2],"F"),E.previewKeys[1]}) do
        local shape=key.baked and not key.depressed and H.castFaces[palette.artwork]
            or key.depressed and H.actionFaces[palette.artwork.."Down"] or H.actionFaces[palette.artwork]
        local path=ui.media..shape.texture
        assert(key.iconShape==shape and key.icon:GetWidth()==key.keyExtent*shape.span)
        assert(key.icon.point[4]==shape.x*key.keyExtent and key.icon.point[5]==shape.y*key.keyExtent)
        for _,region in ipairs({key.icon,key.arrow,key.farMask,key.lowMask,key.unusableMask}) do
            assert(region.mask.tex==path and region.mask.allPoints==key.icon)
        end
        assert(key.arrow:GetWidth()==key.icon:GetWidth()*shape.glyphScale)
        assert(key.arrow.point[2]==key.icon and key.arrow.point[5]==key.icon:GetWidth()*shape.glyphY)
        assert(key.cd.swipeTexture==path and key.lockout.swipeTexture==path)
        sameColor(key.currentSpellBorder.tint,palette.queueInk)
        sameColor(key.keyRims[2].tint,palette.procInk)
        sameColor(key.lowMark.tint,palette.resourceInk); sameColor(key.farMark.tint,palette.warningInk)
        sameColor(key.lowMask.color,palette.lowTint); sameColor(key.farMask.color,palette.farTint)
        sameColor(key.cd.swipeColor,palette.cooldownSwipe); sameColor(key.lockout.swipeColor,palette.lockoutSwipe)
        sameColor(key.recharge.edgeColor,palette.procInk); sameColor(key.lockout:GetCountdownFontString().textColor,palette.warningInk)
        local row=key.depressed and .5 or 0
        for index,rim in ipairs(key.keyRims) do
            assert(rim.tex==ui.media..palette.artwork.."KeyRims" and rim.allPoints==key)
            assert(rim.texCoord[1]==math.min(index-1,4)/8 and rim.texCoord[3]==row and rim.texCoord[4]==row+.5)
        end
        for _,mark in ipairs(key.feedbackMarks) do assert(mark.tex==ui.media.."CombatMarks" and mark.point[2]==key) end
    end
    local forward=tile(views[1],"W")
    assert(forward.directionGlyph and forward.arrow.mask==forward.icon.mask)
    assert(forward.arrow:GetWidth()==forward.icon:GetWidth() and forward.arrow.point[5]==0)
    sameColor(forward.arrow.tint,palette.lightKeySecondary)
    sameColor(tile(views[1],"1").legend.textColor,palette.lightKeyInk)
    local empty=tile(views[1],"G").legend
    sameColor(empty.textColor,palette.lightKeyInk)
    sameColor(tile(views[1],"V").legend.textColor,palette.keyInk)
    assert(empty.outline=="" and empty.fontSize==tile(views[1],"G").legendSize)
    assert(empty.fontFile:find("DejaVuSans%-Bold.ttf"))
    local dx,dy=empty:GetShadowOffset()
    assert(dx==.7 and dy==-1)
    assert(held.legend.outline=="OUTLINE" and held.legend.fontSize==9)
    assert(held.legend.fontFile==NumberFontNormalSmallGray:GetFont() and held.legend.point[1]=="TOPRIGHT")
    assert(not held.legendPlate and held.count.point[1]=="BOTTOMRIGHT")
    sameColor(held.legend.textColor,palette.hotkeyInk)
    assert(not spellIcon.desaturated)
    sameColor(spellIcon.tint,palette.white); assert(spellIcon.tex==spellTexture)
    for _,colors in ipairs({{"muted","surface"},{"ink","surface"},{"accent","hover"},{"accent","selected"},
            {"onPrimary","primary"},{"onPrimary","primaryHover"},{"hudMuted","rail"}}) do
        readable(palette,colors[1],colors[2])
    end
end
env.combat=false
click(flavor); click(E.menuRows[2])
click(E.globalTab); click(E.device)
assert(not E.menuRows[2].swatches.accent:IsShown())
assert(E.menuBox:GetWidth()==218 and E.menuRows[2].point[2]==4 and E.menuRows[2].point[3]==-31)
assert(not E.menuRows[#flavors]:IsShown())
click(E.menuRows[4])
assert(H.db.layout=="tartarus" and ui.palette==ui.themes.chocolate)
click(E.globalTab); click(E.bg); click(E.menuRows[5]); click(E.controlTab)
H.openEditor("WC",1)
assert(H.assignAbility("WC",1,{kind="spell",id=810}))
H.refreshEditor()
local wheel
for _,b in ipairs(E.keys) do if b.key and b.key.id=="WC" then wheel=b end end
assert(wheel.legend.point[1]=="TOP" and wheel.legend.point[2]==wheel and wheel.legend.point[3]=="BOTTOM" and wheel.count.point[1]=="BOTTOMLEFT")
assert(not wheel.legendPlate and wheel.legend.fontSize>=9 and wheel.symbol:GetText()=="")
assert(H.assignAbility("WC",1,nil))
H.refreshEditor()
assert(wheel.legend.point[1]=="TOP" and wheel.legend:GetText()=="Click" and wheel.symbol:GetText()=="F7")
local first=E.keys[1]
assert(not first.baked and first.cap:IsShown() and first.cap.tex==ui.media.."ChocolateKeycap")
sameColor(first.cap.tint,ui.palette.hardware)
for _,palette in ipairs(ui.themeOrder) do
    H.selectTheme(palette.id)
    local firstCap=palette.bandedKeys and "StrawberryKeycap" or "Keycap"
    local secondCap=palette.bandedKeys and "VanillaKeycap" or "Keycap"
    for id,cap in pairs({K1=firstCap,K6=secondCap,THUMB=secondCap,K13=secondCap,K15=secondCap,K16="Keycap",K20="Keycap",PADN="Keycap",WC="SamplerWafer"}) do
        local owner=views[1]
        if H.layouts.tartarus.byID[id].fixedThumb then
            for v in pairs(H.editMode.handles) do if v.isThumb and v.root:IsShown() then owner=v end end
        end
        local control=assert(tile(owner,id))
        local ext=id=="WC" and ".blp" or ""
        assert(control.cap.tex==ui.media..palette.artwork..cap..ext)
        assert(control.pressedCap.tex==ui.media..palette.artwork..cap.."Down"..ext)
    end
    assert(first.cap.tex==ui.media..palette.artwork..firstCap)
end
for _,palette in ipairs(ui.themeOrder) do
    for _,wrapped in ipairs({false,true}) do
        H.db.barArtwork=wrapped and "wrapped" or "unwrapped"; H.selectTheme(palette.id)
        local prefix=ui.media..(wrapped and palette.artwork or palette.bare)
        for layout,name in pairs({ansi="TypingKeysFull",left="TypingKeysLeft",right="TypingKeysLeft",tartarus="Sampler"}) do
            H.db.layout=layout
            assert(H.apply()); H.refreshEditor()
            local hasBare=palette.artwork=="MintChocolate" or palette.artwork=="CookiesCream" or palette.artwork=="Smores"
            local body=layout=="tartarus" and not hasBare and ui.media..palette.artwork or prefix
            local ext=layout=="tartarus" and ".blp" or ""
            if layout=="tartarus" or wrapped then
                local skin=layout=="tartarus" and body..name..ext or body.."Jacket.blp"
                assert(views[1].shell.tex==skin and E.art.shell.tex==skin)
            else
                assert(not views[1].shell:IsVisible() and not E.art.shell:IsVisible())
            end
            assert(not views[1].wrappedRight and views[1].wrappedLeft==wrapped)
            local pressed=layout=="tartarus" and ui.media..palette.artwork
                or ui.compactMedia..((wrapped or palette.artwork=="PeanutCups" or palette.artwork=="Smores") and palette.artwork or palette.bare)
            assert(views[1].tiles[1].pressedCap.tex==pressed..name.."Down.blp")
        end
        local saved=CopyTable(H.db)
        H.selectTheme("chocolate")
        local restored=H.openDB(saved,{})
        assert(restored.theme==palette.id and (restored.barArtwork=="wrapped")==wrapped and ui.palette==palette)
    end
end
print("Passed twenty-five chocolate flavors, both wrappers on every device, saved settings migration, live combat switches, loose caps, native spell colors and label contrast.")
