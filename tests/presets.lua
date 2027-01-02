-- Two independent add-on sessions, using the real TOC and the normal editor.
local function boot(account,character,locale)
    local env=dofile("tests/runtime.lua")
    ChocolateBarsDB,ChocolateBarsCharacterDB=account,character
    ChocolateBarsReleaseNotes=nil
    ChocolateBarsIntroduction=nil
    GetLocale=function() return locale or "enUS" end
    local H={}
    for file in io.lines("chocolatebars.toc") do
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
    end
    C_AddOns={GetAddOnMetadata=function() return "1.16.0" end}
    env.event("ADDON_LOADED","chocolatebars")
    env.event("PLAYER_LOGIN")
    env.event("PLAYER_ENTERING_WORLD",true,false)
    return H,env
end
local function click(button)
    assert(button:IsEnabled() and button:IsVisible())
    button.scripts.OnClick(button)
end

-- Either login order. QT may still be waiting for its own UI to become safe.
QuestTogether={IsPresetSetupActive=function() return true end}
local H,env=boot()
local db=H.db
for i=1,40 do H.wakeStyleWelcome() end
env.advanceTimers(1)
assert(db.appearanceWelcomePending and not H.editor.presetWindow and not ChocolateBarsReleaseNotes)
QuestTogether=nil
env.event("LOADING_SCREEN_ENABLED")
env.advanceTimers(1)
assert(not H.editor.presetWindow)
env.event("LOADING_SCREEN_DISABLED")
env.advanceTimers(1)
local function welcomeStage(env)
    local frame=assert(ChocolateBarsIntroduction)
    assert(frame:IsVisible() and UISpecialFrames[#UISpecialFrames]=="ChocolateBarsIntroduction")
    for _,stage in ipairs(env.all) do
        if stage.videoPlayer and stage.videoPlayer.frame==frame then
            assert(stage.duration>50 and stage.duration<52 and stage.playing)
            return stage
        end
    end
    error("missing welcome player")
end
local stage=welcomeStage(env)
assert(not H.editor.presetWindow and not ChocolateBarsReleaseNotes)
stage.scripts.OnUpdate(stage,.01)
env.now=env.now+55
stage.scripts.OnUpdate(stage,55)
assert(not ChocolateBarsIntroduction:IsShown() and not stage.playing)
env.advanceTimers(.5)
local f=assert(H.editor.presetWindow)
assert(f:IsVisible() and f.selected=="classic" and H.matchStylePreset()=="classic")
assert(#f.cards==4 and f.cards[1].id=="classic" and f.cards[2].id=="unwrapped")
local caps,outlined=f.cards[3],f.cards[4]
assert(caps.id=="keycaps" and caps.baseTitle=="Keycaps" and outlined.id=="outlined")
local count=#env.frames
for _,card in ipairs(f.cards) do
    assert(#card.tiles==40 and card.art.layoutID=="ansi")
    local tile=card.tiles[1]
    assert(not tile.cd and not tile.mouseEnabled and tile.icon.tex==f.cards[1].tiles[1].icon.tex)
end
click(f.layers[2])
assert(outlined.tiles[1].legend.text=="S-1" and outlined.tiles[1].buttonStyle.layers[2].labelColor=="FFDA54")
assert(caps.tiles[1].cap:IsVisible() and caps.tiles[5].cap:IsVisible() and caps.tiles[5].legend:IsShown())
assert(not outlined.tiles[5].cap:IsShown() and outlined.tiles[5].legend:IsShown())
click(caps.expand)
assert(f.expandedPreset=="keycaps" and caps.details:IsVisible() and not caps.art.deck:IsVisible())
assert(f.selected=="classic" and db.barArtwork=="wrapped")
click(outlined)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not f:IsShown() and db.appearanceWelcomePending and db.barArtwork=="wrapped")
f.apply.scripts.OnClick()
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); env.advanceTimers(.5)
assert(f:IsVisible() and not f.expandedPreset and f.selected=="classic" and #env.frames==count)
-- Both dropdowns preview all four styles together. Even a pending first
-- setup should leave device selection and global flavor alone.
local function choose(button,index)
    click(button)
    assert(f.popup:IsVisible())
    click(f.menuRows[index])
    assert(not f.popup:IsShown())
end
assert(f.previewDevice=="ansi" and f.previewPalette.id=="chocolate" and f.previewLayer==1)
click(f.device)
f.scripts.OnKeyDown(f,"ESCAPE")
assert(not f.popup:IsShown() and f:IsShown() and db.appearanceWelcomePending)
click(f.layers[2]); click(caps.expand)
local deviceIndex=0
for _,order in ipairs({H.layoutOrder,H.mouseOrder}) do
    for _,id in ipairs(order) do
        deviceIndex=deviceIndex+1
        choose(f.device,deviceIndex)
        assert(f.previewDevice==id and f.device.caption.text==H.editorDeviceLabel(id))
        for i,card in ipairs(f.cards) do
            local layout=H.layouts[id]
            if layout.mouse and i>=3 then layout=layout.minimal end
            assert(card.art.layoutID==id and card.art.layout==layout)
            for j,tile in ipairs(card.tiles) do
                assert(tile:IsShown()==(j<=#layout.keys))
                if layout.keys[j] then
                    assert(tile.key==layout.keys[j] and tile.displayLayer==2)
                    if tile.key.sector then assert(tile.arrow:IsShown() and not tile.legend:IsShown()) end
                end
            end
        end
    end
end
choose(f.device,1)
assert(outlined.tiles[1].legend.text=="S-1" and outlined.tiles[40]:IsVisible())
for i,palette in ipairs(H.ui.themeOrder) do
    choose(f.flavor,i)
    assert(f.flavor.caption.text==palette.name)
    local chips=f.menuRows[i].swatches
    for _,role in ipairs({"chocolateColor","wrapperColor","accent"}) do
        for channel=1,3 do assert(chips[role].color[channel]==palette[role][channel]) end
    end
    for _,card in ipairs(f.cards) do
        assert(H.ui.paletteFor(card.art.deck)==palette and H.ui.paletteFor(card.tiles[1])==palette)
    end
end
assert(f.previewLayer==2 and f.selected=="classic" and caps.details:IsVisible() and not caps.art.deck:IsVisible())
assert(db.layout=="ansi" and db.theme=="chocolate" and H.ui.palette.id=="chocolate")
click(caps.expand)
choose(f.device,3)
assert(not f.menuRows[3].swatches.accent:IsShown())
f.scripts.OnKeyDown(f,"DOWN")
assert(f.selected=="keycaps")
f.scripts.OnKeyDown(f,"RIGHT")
assert(f.selected=="outlined")
f.scripts.OnKeyDown(f,"ENTER")
assert(not f:IsShown() and not db.appearanceWelcomePending and db.releaseNotesSeenVersion=="1.16.0")
assert(db.layout=="ansi" and db.theme=="chocolate" and H.ui.palette.id=="chocolate")
assert(H.matchStylePreset()=="outlined" and H.live.titleBars=="hover" and not db.wrapperAnimations)
assert(H.buttonStyle("ansi").borderWidth==1 and H.buttonChoice(nil,"labelColor",3)=="64E5FF")
env.event("PLAYER_ENTERING_WORLD",false,true); env.advanceTimers(1)
assert(not f:IsShown() and not ChocolateBarsReleaseNotes)
H.openEditor()
click(H.editor.presets)
assert(f.previewLayer==1 and f.previewDevice==db.layout and f.previewPalette==H.ui.palette)
click(f.cards[2])
click(f.cancel)
assert(db.barArtwork=="outlined" and not f:IsShown())
local hero=H.viewSettings("ansi").widgets[1]
assert(H.put("F",1,{kind="spell",id=810}))
H.setArtwork(nil,nil,"right","ansi")
H.setButtonChoice("ansi","labelColor","BE1234")
H.setButtonChoice(nil,"labelSize",140)
assert(not H.matchStylePreset() and H.apply())
local x,y,scale,layout,theme=hero.x,hero.y,hero.scale,db.layout,db.theme
click(H.editor.presets)
assert(not f.selected and not f.apply:IsEnabled())
for _,id in ipairs({"keycaps","unwrapped","classic","outlined"}) do
    assert(H.openStylePresets())
    for _,card in ipairs(f.cards) do if id==card.id then click(card) end end
    click(f.apply)
    assert(H.matchStylePreset()==id)
    if id=="keycaps" then
        assert(H.artworkValue()=="keycaps" and H.live.titleBars=="hover" and not db.wrapperAnimations)
        assert(not H.buttonChoice(nil,"borderWidth") and not H.buttonChoice(nil,"labelColor",2))
    end
    assert(hero.x==x and hero.y==y and hero.scale==scale and db.layout==layout and db.theme==theme)
    assert(H.record("F")[1].id==810 and H.artworkValue(nil,nil,"ansi")=="right")
    assert(H.buttonStyle("ansi").labelColor=="BE1234" and not H.buttonStyle("ansi").layers[2])
end
local saved=db
H.stopRuntime()
assert(not H.openStylePresets)
H,env=boot(saved,{})
env.advanceTimers(2)
assert(not ChocolateBarsIntroduction and not H.editor.presetWindow and H.matchStylePreset()=="outlined")
H,env=boot({version=1,barArtwork="actions",showAutomaticReleaseNotes=false})
env.advanceTimers(2)
assert(not H.editor.presetWindow and not H.db.appearanceWelcomePending and H.db.barArtwork=="actions")

-- An existing Minimal setup stays in Actions only and appears as Custom.
H,env=boot({version=2,barArtwork="actions",titleBars="hover",wrapperAnimations=false,showAutomaticReleaseNotes=false})
env.advanceTimers(2)
assert(not H.editor.presetWindow and not H.db.appearanceWelcomePending and H.db.barArtwork=="actions")
assert(not H.matchStylePreset() and H.openStylePresets())
f=H.editor.presetWindow
assert(not f.selected and not f.apply:IsEnabled())
click(f.cards[3]); click(f.cancel)
assert(H.db.barArtwork=="actions" and not H.db.wrapperAnimations and H.db.titleBars=="hover")

for _,locale in ipairs({"enUS","deDE","esES","esMX","frFR","itIT","koKR","ptBR","ruRU","zhCN","zhTW"}) do
    H,env=boot(nil,nil,locale)
    QuestTogether={IsWelcomeSetupPending=function() return true end}
    env.advanceTimers(.5); assert(not H.editor.presetWindow)
    QuestTogether=nil
    env.advanceTimers(.6)
    assert(not H.editor.presetWindow)
    local intro=welcomeStage(env)
    ChocolateBarsIntroduction:Hide()
    env.advanceTimers(.5)
    assert(not intro.playing)
    f=assert(H.editor.presetWindow)
    click(f.cards[4])
    f.scripts.OnKeyDown(f,"ESCAPE")
    assert(not f:IsShown() and not H.db.appearanceWelcomePending and H.matchStylePreset()=="classic")
    H.openEditor(); click(H.editor.presets)
    assert(f.cards[3].baseTitle==H.L("Keycaps"))
    choose(f.device,6); choose(f.flavor,8)
    assert(f.previewDevice=="tartarusV2Pro" and f.previewPalette.id=="mint")
    click(f.cards[3].expand); click(f.cards[3]); click(f.apply)
    assert(H.matchStylePreset()=="keycaps")
    click(H.editor.presets)
    assert(f.selected=="keycaps")
    click(f.cards[4]); click(f.apply)
    assert(H.matchStylePreset()=="outlined")
    H.stopRuntime()
end
print("Preset onboarding, preview isolation, editing, cancellation, combat, upgrades and 11 locales passed.")

-- Pending setup is an independent persisted preference, not proof of a new installation.
H,env=boot({version=2,appearanceWelcomePending=true},{})
env.advanceTimers(1)
assert(not ChocolateBarsIntroduction and H.editor.presetWindow:IsVisible())
H,env=boot(nil,{version=1})
env.advanceTimers(1)
assert(not ChocolateBarsIntroduction)
H,env=boot()
env.advanceTimers(.5)
local interrupted=welcomeStage(env)
env.combat=true
env.event("PLAYER_REGEN_DISABLED")
assert(not interrupted.playing and not ChocolateBarsIntroduction:IsShown())
env.combat=false
env.event("PLAYER_REGEN_ENABLED")
env.advanceTimers(.5)
assert(H.editor.presetWindow:IsVisible() and not ChocolateBarsIntroduction:IsShown())
