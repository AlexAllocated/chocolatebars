-- Exercise the packaged UI in each locale, including regional keyboards on an English client.
local function exercise(locale)
    local env=dofile("tests/runtime.lua")
    ChocolateBarsDB=nil
    ChocolateBarsCharacterDB=nil
    GetLocale=function() return locale end
    local stance=3411
    GetNumShapeshiftForms=function() return 1 end
    GetShapeshiftFormInfo=function() return stance,false,true,stance end
    local H={}
    for path in io.lines("chocolatebars.toc") do
        if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
    end
    local native=next(H.strings)~=nil
    assert(native==H.localizedBrands)
    for _,flavor in ipairs(H.ui.themeOrder) do
        local name=flavor.artwork
        local folder="Brands\\"..locale.."\\"
        local stamp=native and (folder..name.."Stamp.blp") or (name.."WrapperStamp")
        assert(H.brandStamp(name)==stamp)
        for edition,cell in pairs(H.brandCells) do
            local path,uv=H.brandPrint(name,edition)
            assert(path==(native and H.ui.media..folder..name..".blp" or H.ui.compactMedia..name.."Cover.blp"))
            assert(uv==cell)
        end
    end
    env.movementBindings.MOVEFORWARD={"Z","UP"}
    env.event("ADDON_LOADED","chocolatebars")
    env.event("PLAYER_LOGIN")
    assert(H.db.keyboardLayout=="QWERTY")
    local original=H.layouts.ansi
    local tartarus=H.familyLayouts.tartarus
    assert(original.byID.Q.row==2 and original.byID.Z.row==4)
    assert(H.put("Y",2,{kind="spell",id=812}))
    assert(H.put("Y",1,{kind="spell",id=900},stance))
    H.apply()
    H.openEditor("Y",2)
    local E=H.editor
    local function click(button) button.scripts.OnClick(button) end
    -- Navigation remains fixed when switching panes in every client language.
    local tabs={E.globalTab,E.deviceTab,E.widgetTab,E.controlTab}
    local positions={}
    for _,tab in ipairs(tabs) do positions[tab]=tab.point end
    for _,tab in ipairs(tabs) do
        click(tab)
        assert(E.device:IsVisible() and E.patchNotes:IsVisible())
        for _,b in ipairs(tabs) do
            assert(b:IsVisible() and positions[b]==b.point and b.caption.wordWrap==false)
            assert(b.selected==(tab==b))
        end
    end
    H.openEditor("Y",2)
    click(E.globalTab)
    local function choose(button,label)
        click(button)
        for _,row in ipairs(E.menuRows) do
            if row:IsVisible() and row.caption:GetText()==label then click(row); return end
        end
        error("Missing menu choice "..label.." for "..locale)
    end
    H.openEditor("Y",2)
    choose(E.stanceChoice,H.stanceNames[stance])
    assert(E.selectedAction.id==812 and E.dropHint:GetText()==H.F("Uses default {1}",H.layers[2].name))
    choose(E.stanceChoice,H.F("Default {1}",H.layers[2].name))
    assert(H.editorStance()==0)
    click(E.globalTab)
    assert(E.keyboardLayout:IsShown() and E.keyboardLayoutTitle:GetText()==H.L("Keyboard layout"))
    assert(E.controlTab.caption:GetText()==H.L("Key mappings"))
    assert(H.L("a player macro named X")=="a player macro named X")
    if locale=="enUS" or locale=="enGB" or locale=="unknown" then
        assert(next(H.strings)==nil)
    else
        assert(next(H.strings) and H.L("Keyboard layout")~="Keyboard layout")
    end
    assert(H.F("Bar {1}","42"):find("42",1,true))
    local choices=H.ui.flavorChoices
    assert(choices[1].name==H.L("Random flavor") and choices[2].id=="chocolate")
    H.toggleFlavorFavorite("mint")
    assert(choices[2].name==H.L("Random favorite") and choices[3].id=="chocolate")
    assert(H.ui.flavorPalette("randomFavorite")==H.ui.themes.mint)
    H.toggleFlavorFavorite("mint")
    assert(choices[2].id=="chocolate")
    choose(E.keyboardLayout,"AZERTY")
    local french=H.layouts.ansi
    assert(french.byID.A.row==2 and french.byID.Q.row==3 and french.byID.W.row==4)
    assert(not french.byID["Ù"] and H.layouts.right.byID.M.row==3)
    assert(french.byID.Y and H.layouts.left.byID.Z and H.live.layout==french)
    assert(not H.canAssign(french,H.db.inputs.keyboard,H.char.assignments.keyboard,"Z",1))
    assert(H.char.assignments.keyboard.Y[2].id==812 and env.overrides["SHIFT-Y"])
    assert(H.cellAction(H.live.records.Y,1,stance).id==900)
    choose(E.device,H.layouts.right.name)
    assert(H.live.layout==H.layouts.right and H.live.layout.artID=="left")
    assert(H.live.layout.byID.M and not H.live.layout.byID.Z)
    choose(E.device,H.layouts.ansi.name)
    env.combat=true
    env.event("PLAYER_REGEN_DISABLED")
    choose(E.keyboardLayout,"QWERTZ")
    assert(H.pending and H.live.layout==french and H.db.keyboardLayout=="QWERTZ")
    env.combat=false
    env.event("PLAYER_REGEN_ENABLED")
    local german=H.live.layout
    assert(german==H.layouts.ansi and german.byID.Y.row==4 and german.byID.Z.row==2)
    assert(german.byID["Ö"] and not german.byID["ß"] and H.layouts.left.byID.Y)
    for _,device in ipairs({H.layouts.left,H.layouts.right}) do
        for _,k in ipairs(device.keys) do
            assert(german.byID[k.id].row==k.row)
            assert(k.x>=0 and k.x+k.w<=device.width+.001)
        end
    end
    for _,preset in ipairs({
        {"Dvorak", {"1234567890", "',.PYFGCRL", "AOEUIDHTNS", ";QJKXBMWVZ"}},
        {"Colemak", {"1234567890", "QWFPGJLUY;", "ARSTDHNEIO", "ZXCVBKM,./"}},
    }) do
        local name,rows=preset[1],preset[2]
        choose(E.keyboardLayout,name)
        assert(H.db.keyboardLayout==name and H.live.layout==H.layouts.ansi)
        for _,side in ipairs({"ansi","left","right"}) do
            local actual={"","","",""}
            for _,k in ipairs(H.layouts[side].keys) do actual[k.row]=actual[k.row]..k.label end
            for r,expected in ipairs(rows) do
                if side=="left" then expected=expected:sub(1,5) end
                if side=="right" then expected=expected:sub(6,10) end
                assert(actual[r]==expected,name.." "..side.." row "..r)
            end
        end
        assert(env.overrides["SHIFT-Y"] and H.live.records.Y[2].id==812)
        assert(H.cellAction(H.live.records.Y,1,stance).id==900)
        assert(not H.canAssign(H.layouts.ansi,H.db.inputs.keyboard,H.char.assignments.keyboard,"Z",1))
        choose(E.device,H.layouts.right.name)
        assert(H.live.layout==H.layouts.right)
        choose(E.device,H.layouts.ansi.name)
    end
    choose(E.keyboardLayout,"QWERTZ")
    choose(E.device,"Tartarus V2")
    assert(not E.keyboardLayout:IsShown() and H.live.layout==tartarus)
    assert(tartarus.byID.K7.profileInput=="W" and tartarus.byID.PADW.profileInput=="LEFT")
    choose(E.device,H.layouts.ansi.name)
    assert(H.live.layout==german and H.live.records.Y[2].id==812)
    assert(H.cellAction(H.live.records.Y,1,stance).id==900)
    assert(H.put("Ö",2,{kind="spell",id=813}))
    choose(E.keyboardLayout,"QWERTY")
    assert(not H.live.layout.byID["Ö"] and not env.overrides["SHIFT-Ö"])
    choose(E.keyboardLayout,"QWERTZ")
    assert(H.live.records["Ö"][2].id==813 and env.overrides["SHIFT-Ö"])
    assert(H.map("Ö","F11"))
    choose(E.keyboardLayout,"QWERTY")
    assert(not H.map("F","F11"))
    choose(E.keyboardLayout,"QWERTZ")
    assert(H.map("Ö",nil))
    local db,char=H.db,H.char
    assert(H.openDB(db,char) and H.db.keyboardLayout=="QWERTZ")
    db.keyboardLayout="unsupported"
    assert(H.openDB(db,char) and H.db.keyboardLayout=="QWERTY" and H.layouts.ansi==original)
end
for _,locale in ipairs({"enUS","enGB","frFR","deDE","esES","esMX","itIT","ptBR","ruRU","koKR","zhCN","zhTW","unknown"}) do exercise(locale) end
print("Passed client locales, English fallback, global keyboard selection, regional key geometry, movement, modifiers, combat and fixed Tartarus inputs.")
