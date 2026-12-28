-- Two independent add-on sessions, using the real TOC and the normal editor.
local function boot(account,character,locale)
    local env=dofile("tests/runtime.lua")
    HandCasterDB,HandCasterCharacterDB=account,character
    ChocolateBarsReleaseNotes=nil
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
local f=assert(H.editor.presetWindow)
assert(f:IsVisible() and f.selected=="classic" and H.matchStylePreset()=="classic")
local count=#env.frames
for _,card in ipairs(f.cards) do
    assert(#card.tiles==20 and card.art.layoutID=="left")
    local tile=card.tiles[1]
    assert(not tile.cd and not tile.mouseEnabled and tile.icon.tex==f.cards[1].tiles[1].icon.tex)
end
click(f.layers[2])
assert(f.cards[3].tiles[1].legend.text=="S-1" and f.cards[3].tiles[1].buttonStyle.layers[2].labelColor=="FFDA54")
assert(not f.cards[4].tiles[5].legend:IsShown() and f.cards[3].tiles[5].legend:IsShown())
click(f.cards[3].expand)
assert(f.expandedPreset=="outlined" and f.cards[3].details:IsVisible() and not f.cards[3].art.deck:IsVisible())
assert(f.selected=="classic" and db.barArtwork=="wrapped")
click(f.cards[4])
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(not f:IsShown() and db.appearanceWelcomePending and db.barArtwork=="wrapped")
f.apply.scripts.OnClick()
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); env.advanceTimers(.5)
assert(f:IsVisible() and not f.expandedPreset and f.selected=="classic" and #env.frames==count)
f.scripts.OnKeyDown(f,"DOWN")
assert(f.selected=="outlined")
f.scripts.OnKeyDown(f,"ENTER")
assert(not f:IsShown() and not db.appearanceWelcomePending and db.releaseNotesSeenVersion=="1.16.0")
assert(H.matchStylePreset()=="outlined" and H.live.titleBars=="hover" and not db.wrapperAnimations)
assert(H.buttonStyle("ansi").borderWidth==1 and H.buttonChoice(nil,"labelColor",3)=="64E5FF")
env.event("PLAYER_ENTERING_WORLD",false,true); env.advanceTimers(1)
assert(not f:IsShown() and not ChocolateBarsReleaseNotes)
H.openEditor()
click(H.editor.presets)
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
for _,id in ipairs({"minimal","unwrapped","classic","outlined"}) do
    assert(H.openStylePresets())
    for _,card in ipairs(f.cards) do if id==card.id then click(card) end end
    click(f.apply)
    assert(H.matchStylePreset()==id)
    assert(hero.x==x and hero.y==y and hero.scale==scale and db.layout==layout and db.theme==theme)
    assert(H.record("F")[1].id==810 and H.artworkValue(nil,nil,"ansi")=="right")
    assert(H.buttonStyle("ansi").labelColor=="BE1234" and not H.buttonStyle("ansi").layers[2])
end
local saved=db
H.stopRuntime()
assert(not H.openStylePresets)
H,env=boot(saved,{})
env.advanceTimers(2)
assert(not H.editor.presetWindow and H.matchStylePreset()=="outlined")
H,env=boot({version=1,barArtwork="actions",showAutomaticReleaseNotes=false})
env.advanceTimers(2)
assert(not H.editor.presetWindow and not H.db.appearanceWelcomePending and H.db.barArtwork=="actions")

for _,locale in ipairs({"enUS","deDE","esES","esMX","frFR","itIT","koKR","ptBR","ruRU","zhCN","zhTW"}) do
    H,env=boot(nil,nil,locale)
    QuestTogether={IsWelcomeSetupPending=function() return true end}
    env.advanceTimers(.5); assert(not H.editor.presetWindow)
    QuestTogether=nil
    env.advanceTimers(.6)
    f=assert(H.editor.presetWindow)
    click(f.cards[4])
    f.scripts.OnKeyDown(f,"ESCAPE")
    assert(not f:IsShown() and not H.db.appearanceWelcomePending and H.matchStylePreset()=="classic")
    H.openEditor(); click(H.editor.presets)
    click(f.cards[3].expand); click(f.cards[3]); click(f.apply)
    assert(H.matchStylePreset()=="outlined")
    H.stopRuntime()
end
print("Preset onboarding, preview isolation, editing, cancellation, combat, upgrades and 11 locales passed.")
