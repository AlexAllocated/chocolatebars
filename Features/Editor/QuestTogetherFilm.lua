-- The More Addons film has its own reel, independent of the current release
-- film and of the featured addon's installation or load order.
local _,H=...
local Lib=H.LibChev
local duration,fps=91,30
local width,height=1600,900

local function sceneDriver()
    local reel=H.questTogetherReel()
    local paths,layers,sprites={},{},{}
    local caption,backing,lastCue
    local driver=H.newShowcaseAudio()
    local function sprite(canvas,i)
        local layer=math.floor((i-1)/16)
        local holder=layers[layer]
        if not holder then
            holder=CreateFrame("Frame",nil,canvas)
            holder:SetAllPoints()
            holder:SetFrameLevel(canvas:GetFrameLevel()+layer+1)
            layers[layer]=holder
        end
        local region=holder:CreateTexture(nil,"ARTWORK",nil,(i-1)%16-8)
        H.ui.smoothTexture(region)
        sprites[i]=region
        return region
    end

    function driver.setup(stage)
        local strip=CreateFrame("Frame",nil,stage.canvas)
        strip:SetAllPoints()
        -- Five planes of sixteen ordered sprites, then captions and controls.
        stage.pictureTop=stage.canvas:GetFrameLevel()+6
        strip:SetFrameLevel(stage.pictureTop)
        caption=strip:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
        caption:SetPoint("BOTTOM",strip,"BOTTOM",0,7)
        caption:SetFont(STANDARD_TEXT_FONT,30,"")
        caption:SetTextColor(1,1,1)
        caption:SetWordWrap(false)
        backing=strip:CreateTexture(nil,"BACKGROUND")
        backing:SetColorTexture(.025,.018,.04,.92)
        backing:SetPoint("BOTTOM",strip,"BOTTOM",0,1)
        backing:Hide()
    end

    local function subtitles(stage)
        local text
        if stage.subtitlesEnabled then
            for _,cue in ipairs(reel.captions) do
                if stage.position<cue[1] then break end
                if stage.position<cue[2] then text=cue[3]; break end
            end
        end
        if text==lastCue then return end
        lastCue=text
        caption:SetText(text or "")
        if text then
            backing:SetSize(caption:GetStringWidth()+32,43)
            backing:Show()
        else backing:Hide() end
    end

    -- Each frame is independently seekable. Six base-90 pairs encode atlas
    -- entry, center, size and angle, followed by a single opacity digit.
    local function pair(a,b) return (a-35)*90+b-35 end
    function driver.draw(stage,frame)
        local row=reel.frames[frame+1]
        local i=0
        for at=1,#row,13 do
            i=i+1
            local a,b,c,d,e,f,g,h,j,k,l,m,n=row:byte(at,at+12)
            local rect=reel.atlas[pair(a,b)+1]
            local region=sprites[i] or sprite(stage.canvas,i)
            if region.sceneRect~=rect then
                local sheet=rect[1]
                if region.sceneSheet~=sheet then
                    paths[sheet]=paths[sheet] or H.ui.media.."QuestTogether\\Scene"..sheet..".blp"
                    region:SetTexture(paths[sheet])
                    region.sceneSheet=sheet
                end
                region:SetTexCoord(rect[2],rect[3],rect[4],rect[5])
                region.sceneRect=rect
                region.sceneAngle=nil
            end
            region:SetSize(pair(g,h)*.5,pair(j,k)*.5)
            region:SetPoint("CENTER",stage.canvas,"TOPLEFT",pair(c,d)*.5-1024,1024-pair(e,f)*.5)
            local angle=pair(l,m)-1800
            if region.sceneAngle~=angle then
                region:SetRotation(angle*math.pi/1800)
                region.sceneAngle=angle
            end
            region:SetAlpha((n-35)/89)
            region:Show()
        end
        for extra=i+1,#sprites do sprites[extra]:Hide() end
        subtitles(stage)
    end
    return driver
end

local function build(parent)
    local window=CreateFrame("Frame",nil,parent)
    window:Hide()
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:SetFrameLevel(parent:GetFrameLevel()+50)
    window:SetPoint("CENTER",UIParent,"CENTER")
    window:EnableMouse(true)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart",function() window:StartMoving() end)
    window:SetScript("OnDragStop",function() window:StopMovingOrSizing() end)
    local player=Lib.NewVideoPlayer({
        title="QuestTogether  -  Everybody Got the Quest?",width=width,height=height,
        duration=duration,fps=fps,sound=true,hasSubtitles=true,subtitles=false,
        translate=Lib.VideoTranslator(H.patchNotesPolicy.locale(H)),driver=sceneDriver(),
    })
    local shell=player:Build(window)
    window:SetSize(980,player:DefaultHeight(980))
    player:Fit(window:GetWidth(),window:GetHeight())
    if window.SetResizeBounds and window.StartSizing then
        local grip=CreateFrame("Button",nil,shell)
        grip:SetAllPoints(shell.gripArt)
        window:SetResizable(true)
        window:SetResizeBounds(480,player:DefaultHeight(480),1600,player:DefaultHeight(1600))
        grip:SetScript("OnMouseDown",function(_,button)
            if button=="LeftButton" then window:StartSizing("BOTTOMRIGHT") end
        end)
        grip:SetScript("OnMouseUp",function() window:StopMovingOrSizing() end)
        window:SetScript("OnSizeChanged",function(_,w,h) player:Fit(w,h) end)
    else shell.gripArt:Hide() end
    window:SetScript("OnHide",function()
        player:Stop()
        player.stage.scrubbing,player.stage.resumeAfterScrub=false,false
    end)
    return player
end

function H.playQuestTogetherFilm(page)
    local player=page.player or build(page)
    page.player=player
    local window=player.frame
    window:SetScale(math.min(1,UIParent:GetWidth()*.94/window:GetWidth(),
        UIParent:GetHeight()*.94/window:GetHeight())*UIParent:GetEffectiveScale()/page:GetEffectiveScale())
    window:Show()
    player:Play()
end
