-- Both ways into the settings page work with or without the featured addon.
local env=dofile("tests/runtime.lua")
local locale=arg[1] or "enUS"
GetLocale=function() return locale end
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local E=H.editor
local function click(b)
    assert(b:IsVisible() and b:IsEnabled())
    b.scripts.OnClick(b,"LeftButton")
end
Settings.OpenToCategory(E.category:GetID())
assert(not E.body and E.launchMoreAddons.caption:GetText()==H.L("More Addons by Chev"))
SettingsPanel.pendingChanges=true
click(E.launchMoreAddons)
assert(SettingsPanel:IsShown() and not E.body)
SettingsPanel.pendingChanges=nil
env.combat=true
click(E.launchMoreAddons)
assert(SettingsPanel:IsShown() and not E.body)
env.combat=false
click(E.launch)
local page=E.globalPages.moreAddons
assert(not page.card and not page:IsVisible())
local button=E.sectionButtons.moreAddons
assert(button.caption:GetText()==H.L("More Addons by Chev"))
assert(-button.point[3]+button:GetHeight()<-E.troubleshoot.point[3])
assert(-E.troubleshoot.point[3]+E.troubleshoot:GetHeight()<-E.globalStyle.point[5])
click(button)
local card=assert(page.card)
assert(page:IsVisible() and button.selected and not card.status:IsShown())
assert(card.title:GetText()=="QuestTogether" and card.icon.tex==H.ui.media.."QuestTogetherIcon.tga")
assert(#card.rows==3 and -card.copy.point[3]+card.copy:GetHeight()<=page:GetHeight())
assert(card.link:GetText()=="https://www.curseforge.com/wow/addons/questtogether")
assert(card.copy.caption:GetText()==H.L("Copy CurseForge URL"))
if locale~="enUS" then
    assert(button.caption:GetText()~="More Addons by Chev")
    assert(card.copy.caption:GetText()~="Copy CurseForge URL")
end
assert(not card.link.focused)
click(card.copy)
assert(card.link.focused and card.link.highlightedText==card.link:GetText())
card.link:SetText("edited")
card.link.scripts.OnTextChanged(card.link,true)
assert(card.link:GetText()=="https://www.curseforge.com/wow/addons/questtogether")
assert(not page.player and card.watch:IsVisible())
assert(card.watch.caption:GetText()==H.LibChev.VideoTranslator(locale)("Play").."  1:31")
local release=H.LibChev.releaseFilm
click(card.watch)
local player=assert(page.player)
local stage=player.stage
assert(player.frame:IsVisible() and stage.scripts.OnUpdate and not card.link.focused)
assert(env.sounds[#env.sounds].path==H.ui.media.."QuestTogether\\Master.ogg")
stage.scripts.OnUpdate(stage,8)
assert(stage.filmFrame==240)
player.shell.subtitles.scripts.OnClick()
assert(stage.subtitlesEnabled)
player.shell.play.scripts.OnClick()
assert(not stage.scripts.OnUpdate and env.sounds[#env.sounds].stopFade)
player:Seek(14.8)
player.shell.play.scripts.OnClick()
assert(stage.position==14 and env.sounds[#env.sounds].path==H.ui.media.."QuestTogether\\Join14.ogg")
stage.scripts.OnUpdate(stage,2)
assert(env.sounds[#env.sounds].path==H.ui.media.."QuestTogether\\Join16.ogg")
player.shell.mute.scripts.OnClick()
assert(stage.muted and env.sounds[#env.sounds].stopFade)
player.shell.mute.scripts.OnClick()
stage.scripts.OnUpdate(stage,1.01)
assert(not stage.muted and env.sounds[#env.sounds].path==H.ui.media.."QuestTogether\\Join17.ogg")
player.shell.close.scripts.OnClick()
assert(not player.frame:IsVisible() and not stage.scripts.OnUpdate and env.sounds[#env.sounds].stopFade)
click(card.watch)
assert(page.player==player and stage.position==0 and stage.scripts.OnUpdate)
assert(H.LibChev.releaseFilm==release)
click(E.sectionButtons.cues)
assert(not stage.scripts.OnUpdate and not player.frame:IsShown() and env.sounds[#env.sounds].stopFade)
assert(not page:IsVisible() and not card.link.focused)
E.panel:Hide()
local count=0
C_AddOns={IsAddOnLoaded=function(name)
    assert(name=="QuestTogether")
    count=count+1
    return true
end}
Settings.OpenToCategory(E.category:GetID())
click(E.launchMoreAddons)
assert(not SettingsPanel:IsShown() and page:IsVisible() and card==page.card)
assert(card.status:IsShown() and card.status:GetText():find("/qt pql",1,true))
for _=1,5 do H.refreshEditor() end
assert(count==1)
click(card.watch)
assert(page.player==player and stage.playing and count==1)
player.shell.close.scripts.OnClick()
click(E.sectionButtons.appearance)
C_AddOns.IsAddOnLoaded=function() error("Cannot inspect addon") end
click(button)
assert(not card.status:IsShown() and card.copy:IsVisible())
print("More Addons launcher, Global page, missing and loaded QT, selection and handoff passed in "..locale)
