-- The Global page owns its card. No data from a live party or another
-- addon's UI is needed, even when QuestTogether is already running.
local _,H=...
local L,ui=H.L,H.ui

local function build(page)
    local link=CreateFrame("EditBox",nil,page)
    link:SetFontObject(GameFontHighlight)
    link:SetFont(STANDARD_TEXT_FONT,13,"")
    link:SetJustifyH("CENTER")
    ui.paint(link,"SetTextColor","ink")
    local field=ui.rect(link,0,0,442,32,"surface")
    field:ClearAllPoints(); field:SetAllPoints()
    local function label(role,text)
        if role=="title" then return ui.heading(page,0,0,170,28,text) end
        local size=role=="body" and 14 or role=="subtitle" and 13 or 12
        local color=role=="body" and "ink" or role=="status" and "accent" or "muted"
        local t=ui.text(page,0,0,442,46,size,color,text)
        t:SetWordWrap(true)
        return t
    end
    local hint=L("Select the link, then press Ctrl+C or Command+C to copy it.")
    local card=H.LibChev.CreateAddonShowcase(page,{
        id="QuestTogether", icon=ui.media.."QuestTogetherIcon.tga", label=label, link=link,
        isLoaded=H.isAddonLoaded, loaded=L("Loaded"), hint=hint,
        subtitle=L("Quest with friends and see everyone's progress at a glance."),
        features={
            {"Interface\\Icons\\INV_Misc_Book_09",L("Compare quest logs to find quests you can share with your party.")},
            {"Interface\\Icons\\INV_Misc_Map_01",L("Hover over a tracked quest to see who still needs each objective.")},
            {ui.media.."AddonIcon.tga",L("Choose ChocolateBars in QuestTogether's theme settings to match your favorite flavor.")},
        },
    })
    local bottom=54+card:Layout(16,54,442)
    local translate=H.LibChev.VideoTranslator(H.patchNotesPolicy.locale(H))
    card.watch=ui.button(page,16,bottom+10,178,32,translate("Play").."  1:31",function()
        card:ClearFocus()
        H.playQuestTogetherFilm(page)
    end,"primary",L("Watch a short QuestTogether demo with English audio and optional English subtitles. You can watch even if QuestTogether isn't installed."))
    local play=card.watch:CreateTexture(nil,"OVERLAY")
    play:SetTexture(H.LibChev.videoChrome)
    play:SetTexCoord(0,68/256,186/256,254/256)
    play:SetPoint("LEFT",card.watch,"LEFT",6,0)
    play:SetSize(24,24)
    card.watch.caption:ClearAllPoints()
    card.watch.caption:SetPoint("TOPLEFT",32,0)
    card.watch.caption:SetPoint("BOTTOMRIGHT",-6,0)
    ui.fitLine(card.watch.caption,13)
    card.copy=ui.button(page,202,bottom+10,256,32,L("Copy CurseForge URL"),function()
        card:SelectLink()
    end,nil,hint)
    ui.help(link,"CurseForge",hint)
    return card
end

function H.setupMoreAddonsPage(page)
    page:Hide()
    page:SetScript("OnShow",function()
        page.card=page.card or build(page)
        page.card:Refresh()
    end)
    page:SetScript("OnHide",function()
        if page.player then page.player.frame:Hide() end
        if page.card then page.card:ClearFocus() end
    end)
end
