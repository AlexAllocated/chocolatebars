-- An existing install with no acknowledged notes. A fresh install sees
-- the style chooser instead and is covered by presets.lua.
local account={version=2}
local function boot(db)
    local env=dofile("tests/runtime.lua")
    ChocolateBarsReleaseNotes=nil
    ChocolateBarsDB,ChocolateBarsCharacterDB=db,{}
    -- Use the staged data and TOC. The release workflow bumps both together.
    local H,version={}
    for line in io.lines("chocolatebars.toc") do
        if line:match("^## Version:") then version=line:match(": (.+)") end
        if line:match("%.lua$") then assert(loadfile(line))("chocolatebars",H) end
    end
    C_AddOns={GetAddOnMetadata=function(name,key) assert(name=="chocolatebars" and key=="Version"); return version end}
    env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
    return env,H,version
end
local function tick(env)
    for _,frame in ipairs(env.frames) do
        if frame:IsVisible() and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,.6) end
    end
end
local env,H,version=boot(account)
env.event("LOADING_SCREEN_ENABLED"); env.event("PLAYER_ENTERING_WORLD",true,false); tick(env)
assert(not ChocolateBarsReleaseNotes and not account.releaseNotesSeenVersion)
env.event("LOADING_SCREEN_DISABLED"); env.combat=true; tick(env)
assert(not ChocolateBarsReleaseNotes and not account.releaseNotesSeenVersion)
env.combat=false; UIParent:Hide(); tick(env); assert(not account.releaseNotesSeenVersion)
UIParent:Show(); tick(env)
local frame=assert(ChocolateBarsReleaseNotes)
assert(frame:IsVisible() and account.releaseNotesSeenVersion==version)
assert(frame.index==1 and frame.body.text:find(version,1,true))
local film,play=H.LibChev.releaseFilm,H.LibChev.PlayReleaseFilm
local played
H.LibChev.releaseFilm=film and film.version==version and film or {version=version}
H.LibChev.PlayReleaseFilm=function(parent,target,locale)
    assert(parent==frame and target==version and locale=="enUS")
    played=true
end
assert(H:OpenReleaseNotes(false))
assert(frame.watch:IsVisible() and not played)
assert(frame.watch:GetParent()==frame.content and frame.watch:GetWidth()==frame.body:GetWidth())
assert(frame.body.point[5]==-frame.watch:GetHeight()-16 and frame.watch:GetHeight()>250)
assert(frame.content:GetHeight()>=frame.watch:GetHeight()+frame.body:GetStringHeight())
env.combat=true; frame.watch.scripts.OnClick(); assert(not played); env.combat=false
frame.watch.scripts.OnClick()
assert(played)
frame.discord.scripts.OnClick()
assert(frame.watch:IsVisible() and frame.invite:IsVisible())
frame.invite:Hide()
assert(frame.watch:IsVisible())
frame.discord.scripts.OnClick()
assert(frame.invite:IsVisible() and frame.invite.highlightedText=="https://discord.gg/g47e846uTW")
assert(frame.scroll.scrollChild==frame.content and frame.content:GetHeight()>=frame.body:GetStringHeight())
assert(not frame.newer:IsEnabled() and frame.older:IsEnabled())
frame.older.scripts.OnClick(); assert(frame.index==2 and frame.version.text=="Version "..H.releaseNotesBrowser.entries[2].displayVersion)
frame.newer.scripts.OnClick(); assert(frame.index==1 and account.releaseNotesSeenVersion==version)
assert(frame.watch:IsVisible())
frame.older.scripts.OnClick()
assert(not frame.watch:IsVisible() and frame.body.point[5]==0)
played=false; frame.watch.scripts.OnClick(); assert(not played)
H.LibChev.releaseFilm,H.LibChev.PlayReleaseFilm=film,play
frame.newer.scripts.OnClick()
-- The standard in-game font renders Unicode path arrows as missing glyphs.
local originalLocale=GetLocale
for locale in pairs(H.localizedPatchNotes["1.6.0"]) do
    GetLocale=function() return locale end
    assert(H:OpenReleaseNotes(false))
    for i,page in ipairs(H.releaseNotesBrowser.entries) do
        assert(H:ShowReleaseNotesPage(i,true))
        assert(not frame.body.text:find("→",1,true),locale.." "..page.version)
        if locale=="enUS" and page.notes.version=="1.6.0" then
            assert(frame.body.text:find("Global > Action bars > Arrange mode > Abilities only|r",1,true))
        end
    end
end
GetLocale=originalLocale
frame:Hide(); env.event("PLAYER_ENTERING_WORLD",false,false); tick(env); assert(not frame:IsVisible())
-- Same account, another character or patch, and manual access while opted out.
env,H,version=boot(account); env.event("PLAYER_ENTERING_WORLD",false,true); tick(env)
assert(not ChocolateBarsReleaseNotes)
account.releaseNotesSeenVersion=version:gsub("(%d+%.%d+%.)%d+","%10")
H.setNotesInWorld(true); tick(env); assert(not ChocolateBarsReleaseNotes)
account.releaseNotesSeenVersion="0.9.0"; account.showAutomaticReleaseNotes=false
H.setNotesInWorld(true); tick(env); assert(not ChocolateBarsReleaseNotes)
SlashCmdList.CHOCOLATEBARS("notes"); frame=assert(ChocolateBarsReleaseNotes)
assert(frame:IsVisible() and account.releaseNotesSeenVersion==version)
frame.automatic.scripts.OnClick(); assert(account.showAutomaticReleaseNotes)
frame:Hide(); account.releaseNotesSeenVersion="99.3.0"
H.setNotesInWorld(true); tick(env); assert(not frame:IsVisible())
SlashCmdList.CHOCOLATEBARS("patchnotes"); assert(frame:IsVisible() and account.releaseNotesSeenVersion=="99.3.0")
frame:Hide(); env.combat=true; SlashCmdList.CHOCOLATEBARS("notes"); assert(not frame:IsVisible())
print("Verified account-wide release series, deferred login, history, opt-out, manual access and downgrade handling.")
