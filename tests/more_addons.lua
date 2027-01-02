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
click(E.launchMoreAddons)
local page=H.openMoreAddons()
assert(ChocolateBarsAddonPortfolio==page and UISpecialFrames[#UISpecialFrames]=="ChocolateBarsAddonPortfolioEscape")
assert(not SettingsPanel:IsShown() and not E.body)
local reader,escape=page.card.root,ChocolateBarsAddonPortfolioEscape
local clip,edges=page.card.viewport,page.card.edges
assert(reader.scripts.OnUpdate and clip:GetAlpha()==0 and clip.clipsChildren)
reader.scripts.OnUpdate(reader,.17)
assert(edges:IsShown() and clip:GetHeight()<UIParent:GetHeight() and reader:GetHeight()>clip:GetHeight())
reader.scripts.OnUpdate(reader,.18)
assert(not reader.scripts.OnUpdate and not clip.clipsChildren and not edges:IsShown() and escape:IsShown())
escape:Hide()
assert(page:IsVisible() and reader.scripts.OnUpdate)
reader.scripts.OnUpdate(reader,.11)
assert(clip.clipsChildren and edges:IsShown() and clip:GetHeight()<UIParent:GetHeight())
reader.scripts.OnUpdate(reader,.11)
assert(not page:IsShown() and not reader.scripts.OnUpdate and not escape:IsShown())
Settings.OpenToCategory(E.category:GetID())
click(E.launch)
local button=E.sectionButtons.moreAddons
assert(button.caption:GetText()==H.L("More Addons by Chev"))
assert(-button.point[3]+button:GetHeight()<-E.troubleshoot.point[3])
click(button)
local card=assert(page.card)
assert(page:IsVisible() and card.buttons[2].status:IsShown() and not card.buttons[1].status:IsShown())
assert(card.title:GetText()=="QuestTogether" and card.buttons[1].icon.tex==H.LibChev.portfolioMedia.."QuestTogether.tga")
assert(#card.rows==5 and #card.buttons==3 and card.bar:IsShown()==(card.limit>0))
assert(page.allPoints==UIParent and not page.movable and not page.scripts.OnUpdate)
assert(card.poster:GetWidth()>304 and card.buttons[1].tag:IsShown())
assert(not card.buttons[2].tag:IsShown() and card.buttons[2].status:GetText()==H.L("Loaded"))
assert(card.link:GetText()=="https://www.curseforge.com/wow/addons/questtogether")
assert(card.copy.caption:GetText()==H.L("Copy CurseForge URL"))
if locale~="enUS" then
    assert(button.caption:GetText()~="More Addons by Chev")
    assert(card.copy.caption:GetText()~="Copy CurseForge URL")
    assert(card.lead:GetText()~=H.LibChev.Portfolio("enUS")[1].lead)
end
assert(not card.link.focused)
click(card.copy)
assert(card.link.focused and card.link.highlightedText==card.link:GetText())
card.link:SetText("edited")
card.link.scripts.OnTextChanged(card.link,true)
assert(card.link:GetText()=="https://www.curseforge.com/wow/addons/questtogether")
assert(not page.player and card.watch:IsVisible())
assert(card.playLabel:GetText()==H.LibChev.VideoTranslator(locale)("Play") and card.duration:GetText()=="1:31")
local release=H.LibChev.releaseFilm
click(card.watch)
local player=assert(page.player)
local stage=player.stage
local function checkSkin()
    for i=1,3 do
        assert(player.shell.progress.color[i]==H.ui.palette.accent[i])
        assert(player.shell.slices[1].tint[i]==H.ui.palette.deep[i])
        assert(player.shell.caption.textColor[i]==H.ui.palette.ink[i])
    end
end
checkSkin()
local original=H.sharedFlavor()
H.selectTheme("icecream")
checkSkin()
H.selectTheme(original)
checkSkin()
assert(page.player==player and stage.playing)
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
click(card.buttons[3])
assert(not stage.scripts.OnUpdate and not player.frame:IsShown() and env.sounds[#env.sounds].stopFade)
assert(not card.watch:IsVisible() and card.current.id=="NoPoizen" and card.art:IsVisible())
assert(card.link:GetText()==H.LibChev.AddonURL("NoPoizen"))
card.view.scripts.OnMouseWheel(card.view,-3)
assert(card.view.scrollOffset==math.min(card.limit,174))
click(card.buttons[2])
assert(card.watch:IsVisible() and card.view.scrollOffset==0 and card.duration:GetText()=="0:51")
click(card.watch)
assert(page.player~=player and page.player.stage.playing)
page.player.stage.scripts.OnUpdate(page.player.stage,.1)
assert(env.sounds[#env.sounds].path:find("CommercialScore.ogg",1,true))
page:Hide()
assert(not page.player.stage.playing and not card.link.focused)
E.panel:Hide()
local count=0
C_AddOns={IsAddOnLoaded=function(name)
    count=count+1
    return name=="QuestTogether"
end}
Settings.OpenToCategory(E.category:GetID())
click(E.launchMoreAddons)
assert(not SettingsPanel:IsShown() and page:IsVisible() and card==page.card and card.current.id=="chocolatebars")
assert(card.buttons[1].status:IsShown() and not card.buttons[3].status:IsShown())
click(card.buttons[1])
assert(card.command:GetText()=="/questtogether pql")
local calls=count
for _=1,5 do H.refreshEditor() end
assert(count==calls)
click(card.watch)
assert(page.player==player and stage.playing and count==calls)
player.shell.close.scripts.OnClick()
C_AddOns.IsAddOnLoaded=function() error("Cannot inspect addon") end
H.openMoreAddons()
assert(not card.buttons[1].status:IsShown() and card.copy:IsVisible())
print("Portfolio navigation, localization, link, video replay and cleanup passed in "..locale)

-- Exercise a growing catalog, including the last partial page and a short
-- article following a longer one. Scrolling the picker must leave the reader alone.
local lib=H.LibChev
local original=lib.Portfolio
function lib.Portfolio(lang)
    local entries,here,browse=original(lang)
    entries[2].rows[1].text=string.rep("long feature description ",160)
    for n=4,9 do
        local entry=original(lang)[3]
        entry.id,entry.title="extra"..n,"Extra "..n
        entry.rows={entry.rows[1]}
        entries[n]=entry
    end
    return entries,here,browse
end
local window=lib.NewPortfolioWindow(UIParent,{
    create=function(kind,parent) return CreateFrame(kind,nil,parent) end,
    host="QuestTogether",locale=locale,media=lib.portfolioMedia,
    title="Catalog",loaded="Loaded",copy="Copy",hint="Ctrl+C",
    isLoaded=function() return false end,stop=function() end,play=function() end,
})
lib.Portfolio=original
assert(not window:Open(12) and not window:IsVisible())
assert(window:Open())
local large=window.card
assert(large.index==2 and large.first==1 and large.next:IsVisible() and not large.prev:IsVisible())
large.view.scripts.OnMouseWheel(large.view,-1)
local scroll=large.view.scrollOffset
assert(scroll>0)
click(large.next)
assert(large.first==2 and large.view.scrollOffset==scroll and large.index==2)
large.buttons[2].scripts.OnMouseWheel(large.buttons[2],-20)
local last=10-large.capacity
assert(large.first==last and not large.next:IsVisible() and large.buttons[9]:IsVisible())
click(large.buttons[9])
assert(large.index==9 and not large.watch:IsShown() and not large.rows[2].tag:IsShown())
assert(large.view.scrollOffset==0 and not large.rows[2].text:IsShown() and not large.bar:IsShown())
window.scripts.OnSizeChanged(window,1024,768)
assert(large.capacity<4 and large.buttons[9]:IsVisible() and large.index==9)
window.scripts.OnSizeChanged(window,1440,900)
assert(large.first==last and large.buttons[9]:IsVisible())
window:Hide()
assert(window:Open() and large.first==last and large.index==9)
click(large.prev)
assert(large.first==last-1)
assert(large:Select(1) and large.first==1 and large.rows[2].tag:IsShown() and large.watch:IsShown())
window:Hide()
print("Larger catalog paging and article switching passed.")
