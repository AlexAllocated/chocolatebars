local addon,H=...
local ui=H.ui
local width,height=570,382
local window,wake
local inWorld,loading=false,false

local function series(version)
    if type(version)~="string" then return end
    local major,minor=version:match("^(%d+)%.(%d+)%.%d+")
    return tonumber(major),tonumber(minor)
end

local function newerSeries(version,seen)
    local major,minor=series(version)
    local oldMajor,oldMinor=series(seen)
    return major and (not oldMajor or major>oldMajor or major==oldMajor and minor>oldMinor)
end

local function currentVersion()
    return C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addon,"Version")
end

local function canPresent()
    return inWorld and not loading and not H.isUIRestricted() and UIParent:IsVisible()
end

local function showPage(index)
    local release=H.releaseNotes[index]
    if not release then return end
    local entries={}
    local accent=ui.paletteFor(window).accent
    local color=("|cff%02x%02x%02x"):format(accent[1]*255,accent[2]*255,accent[3]*255)
    for _,entry in ipairs(release.entries) do
        entries[#entries+1]=entry:gsub("%*%*(.-)%*%*",color.."%1|r")
    end
    window.index=index
    window.version:SetText("Version "..release.version)
    window.body:SetText(table.concat(entries,"\n\n"))
    window.content:SetHeight(math.max(1,math.ceil(window.body:GetStringHeight())+8))
    window.scroll:SetVerticalScroll(0)
    window.older:SetEnabled(index<#H.releaseNotes)
    window.newer:SetEnabled(index>1)
    ui.toggle(window.automatic,H.db.showAutomaticReleaseNotes~=false,true)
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
    ui.text(header,62,9,width-120,36,22,"ink","ChocolateBars patch notes")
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
    body:SetPoint("TOPLEFT"); body:SetWidth(width-68)
    body:SetJustifyH("LEFT"); body:SetJustifyV("TOP"); body:SetWordWrap(true)
    body:SetFont(STANDARD_TEXT_FONT,15,""); body:SetSpacing(2)
    ui.paint(body,"SetTextColor","ink")
    frame.scroll,frame.content,frame.body=scroll,content,body

    ui.rect(frame,18,height-48,width-36,1,"line")
    frame.automatic=ui.button(frame,18,height-39,253,28,"Show notes after updates",function()
        H.db.showAutomaticReleaseNotes=H.db.showAutomaticReleaseNotes==false
        ui.toggle(frame.automatic,H.db.showAutomaticReleaseNotes,true)
    end,"quiet","Open patch notes once per account on a major or minor update. You can always read them in General or with /chocolatebars notes.")
    ui.text(frame.automatic,4,0,198,28,13,"ink","Show notes after updates")
    frame.older=ui.button(frame,width-201,height-39,92,28,"Older",function() showPage(frame.index+1) end,"quiet","Read the previous ChocolateBars release.")
    frame.newer=ui.button(frame,width-103,height-39,85,28,"Newer",function() showPage(frame.index-1) end,"quiet","Read the next ChocolateBars release.")
    table.insert(UISpecialFrames,name)
    return frame
end

local function stopWake()
    if wake then wake:SetScript("OnUpdate",nil); wake:Hide() end
end

local function present(version)
    if not window then window=createWindow() end
    window:SetScale(math.min(1,UIParent:GetWidth()/(width+16),UIParent:GetHeight()/(height+16)))
    window:Show()
    showPage(1)
    if window:IsVisible() and newerSeries(version,H.db.releaseNotesSeenVersion) then
        H.db.releaseNotesSeenVersion=version
    end
    stopWake()
end

function H.openReleaseNotes()
    if not canPresent() then
        DEFAULT_CHAT_FRAME:AddMessage("ChocolateBars patch notes are available after loading and combat.")
        return
    end
    present(currentVersion())
end

function H.setNotesLoadingScreen(value)
    loading=value
end

function H.setNotesInWorld(value)
    inWorld=value
    stopWake()
    if not value or not H.db or H.db.showAutomaticReleaseNotes==false then return end
    local version=currentVersion()
    if not H.releaseNotes[1] or version~=H.releaseNotes[1].version or not newerSeries(version,H.db.releaseNotesSeenVersion) then return end

    -- World entry can precede the end of the loading screen. Wait until the
    -- window can actually be seen, including when entering the world in combat.
    if not wake then wake=CreateFrame("Frame") end
    local elapsed=0
    wake:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<.5 then return end
        elapsed=0
        if not canPresent() then return end
        stopWake()
        local ok,why=pcall(present,version)
        if not ok then H.debug:Append(H.LibChev.Text(why,"Could not open patch notes"),"UI") end
    end)
    wake:Show()
end
