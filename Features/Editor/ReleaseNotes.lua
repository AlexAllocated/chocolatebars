local addon,H=...
local L=H.L
local ui=H.ui
local width=570
-- Keep the reading area and footer stable when paging through older notes.
local height=H.LibChev.releaseFilm and 656 or 382
local window
local loading=false

-- Older releases shipped English bullet lists. Keep them readable alongside
-- the multilingual releases without changing account-wide acknowledgement.
local history={}
for _,release in ipairs(H.releaseNotes) do
    local locales=H.localizedPatchNotes and H.localizedPatchNotes[release.version]
    if not locales then
        locales={enUS={version=release.version,welcome=release.entries[1],
            sections={{title="",items={unpack(release.entries,2)}}}}}
    end
    history[#history+1]={version=release.version,locales=locales}
end
H.releaseNotesHistory=history
H.releaseNotesByLocale=history[1] and history[1].locales
H.LibChev.UsePatchNotes(H,{
    account=function() return H.db end,
    automatic=function() return H.db and H.db.showAutomaticReleaseNotes end,
    current=function() return H.releaseNotesByLocale and H.releaseNotesByLocale.enUS end,
    locale=function() return GetLocale and GetLocale() or "enUS" end,
    discordURL="https://discord.gg/g47e846uTW",
    canOpenDiscord=function() return H:CanPresentReleaseNotes() end,
    discordFallback=function(_,url) DEFAULT_CHAT_FRAME:AddMessage(H.F("ChocolateBars Discord: {1}",url)) end,
    warning=function(_,reason)
        DEFAULT_CHAT_FRAME:AddMessage(reason=="restricted" and L("ChocolateBars patch notes are available after loading and combat.")
            or L("ChocolateBars could not open patch notes."))
    end,
})
H.GetLoginReleaseContent=H.GetCurrentReleaseNotes

function H:GetAddonVersion()
    return C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addon,"Version")
end

function H:CanPresentReleaseNotes()
    return self.hasLoggedIn and not loading and not H.isUIRestricted() and UIParent:IsVisible()
end

function H:RenderDiscordSupportLink(url)
    if not window or not window:IsVisible() then return false end
    window.version:SetWidth(width-310)
    window.invite:SetText(url)
    window.invite:Show(); window.invite:SetFocus(); window.invite:HighlightText()
    return window.invite:IsVisible()
end

local function createWindow()
    local name="ChocolateBarsReleaseNotes"
    local frame=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    frame:Hide()
    frame:SetSize(width,height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    ui.surfaceFrame(frame,"deep")

    local header=CreateFrame("Frame",nil,frame)
    header:SetPoint("TOPLEFT"); header:SetSize(width-40,54)
    header:EnableMouse(true); header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart",function() frame:StartMoving() end)
    header:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)
    ui.image(header,"AddonIcon.tga",18,10,34,34)
    ui.text(header,62,9,width-120,36,22,"ink",L("ChocolateBars patch notes"))
    local close=CreateFrame("Button",nil,frame,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",-4,-4)
    close:SetScript("OnClick",function() frame:Hide() end)
    ui.rect(frame,18,54,width-36,1,"line")
    frame.version=ui.text(frame,22,63,width-44,28,18,"accent","")

    local scroll=CreateFrame("ScrollFrame",nil,frame,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",22,-100)
    scroll:SetPoint("BOTTOMRIGHT",-42,57)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(width-68,1)
    scroll:SetScrollChild(content)
    local body=content:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    body:SetWidth(width-68)
    body:SetJustifyH("LEFT"); body:SetJustifyV("TOP"); body:SetWordWrap(true)
    body:SetFont(STANDARD_TEXT_FONT,15,""); body:SetSpacing(2)
    ui.paint(body,"SetTextColor","ink")
    frame.scroll,frame.content,frame.body=scroll,content,body

    ui.rect(frame,18,height-48,width-36,1,"line")
    frame.automatic=ui.button(frame,18,height-39,201,28,L("Show notes after updates"),function()
        H.setPreference("showAutomaticReleaseNotes",H.db.showAutomaticReleaseNotes==false)
        ui.toggle(frame.automatic,H.db.showAutomaticReleaseNotes,true)
    end,"quiet",L("Open patch notes once per account on a major or minor update. You can always read them in Global or with /chocolatebars notes."))
    ui.text(frame.automatic,4,0,156,28,12,"ink",L("Show notes after updates"))
    frame.older=ui.button(frame,width-159,height-39,70,28,L("Older"),function() H:ShowReleaseNotesPage(frame.index+1) end,"quiet",L("Read the previous ChocolateBars release."))
    frame.newer=ui.button(frame,width-83,height-39,65,28,L("Newer"),function() H:ShowReleaseNotesPage(frame.index-1) end,"quiet",L("Read the next ChocolateBars release."))
    frame.discord=H:CreatePatchNotesDiscordButton(function(onClick)
        return ui.button(frame,228,height-39,133,28,L("Join our Discord"),onClick,"quiet",L("Copy the ChocolateBars Discord invite for feedback and support."))
    end)
    local invite=CreateFrame("EditBox",nil,frame,"InputBoxTemplate")
    invite:SetPoint("TOPRIGHT",-23,-63); invite:SetSize(240,26)
    invite:SetAutoFocus(false); invite:SetFontObject("GameFontHighlight")
    invite:SetScript("OnEscapePressed",function(self) self:ClearFocus(); self:Hide() end)
    invite:SetScript("OnEnterPressed",function(self) self:ClearFocus(); self:Hide() end)
    invite:SetScript("OnMouseUp",function(self) self:HighlightText() end)
    invite:SetScript("OnHide",function() frame.version:SetWidth(width-44) end)
    invite:Hide()
    frame.invite=invite
    table.insert(UISpecialFrames,name)
    return frame
end

function H:RenderReleaseNotesWindow()
    if not window then window=createWindow() end
    local browser=self.releaseNotesBrowser
    local page=browser.entries[browser.index]
    local accent=ui.paletteFor(window).accent
    local color=("|cff%02x%02x%02x"):format(accent[1]*255,accent[2]*255,accent[3]*255)
    local lines={}
    for _,release in ipairs(page.releases) do
        lines[#lines+1]=color..release.version.."|r"
        lines[#lines+1]=release.notes.welcome
        for _,section in ipairs(release.notes.sections) do
            if section.title~="" then lines[#lines+1]=color..section.title.."|r" end
            for _,item in ipairs(section.items) do lines[#lines+1]=item end
        end
    end
    window.index=browser.index
    window:SetScale(math.min(1,UIParent:GetWidth()/(width+16),UIParent:GetHeight()/(height+16)))
    window.version:SetText(H.F("Version {1}",page.displayVersion))
    local watch=browser.index==1 and not browser.history and H.LibChev.ReleaseFilmLabel(page.version,H.patchNotesPolicy.locale(H))
    window.filmVersion=watch and page.version or nil
    window.invite:Hide()
    if watch and not window.watch then
        window.watch=H:CreateReleaseFilmPoster(window.content,width-68,ui.media,ui.media.."ReleasePlay.tga",function()
            if window.filmVersion and window:IsVisible() and H:CanPresentReleaseNotes() then
                H.LibChev.PlayReleaseFilm(window,window.filmVersion,H.patchNotesPolicy.locale(H))
            end
        end)
        window.watch:SetPoint("TOPLEFT")
    end
    if window.watch then
        H.LibChev.CloseReleaseFilm()
        window.watch:SetShown(not not watch)
    end
    local offset=watch and window.watch:GetHeight()+16 or 0
    window.body:ClearAllPoints()
    window.body:SetPoint("TOPLEFT",window.content,"TOPLEFT",0,-offset)
    -- Some WoW fonts lack the arrow used in the published settings paths.
    local body=table.concat(lines,"\n\n"):gsub("→",">")
    window.body:SetText((body:gsub("%*%*(.-)%*%*",color.."%1|r")))
    window.content:SetHeight(math.max(1,offset+math.ceil(window.body:GetStringHeight())+8))
    window.scroll:SetVerticalScroll(0)
    window.older:SetEnabled(browser.index<#browser.entries)
    window.newer:SetEnabled(browser.index>1)
    ui.toggle(window.automatic,H.db.showAutomaticReleaseNotes~=false,true)
    window:Show()
    return window:IsVisible()
end

function H.openReleaseNotes()
    return H:OpenReleaseNotes(false)
end

function H.setNotesLoadingScreen(value)
    loading=value
end

function H.setNotesInWorld(value)
    H.hasLoggedIn=value
    if value and not H.db.appearanceWelcomePending then H:InitializeReleaseNotes() else H:StopReleaseNotesWakeup() end
    H.wakeStyleWelcome()
end
