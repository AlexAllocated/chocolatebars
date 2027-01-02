-- Both settings routes open the same wide reading window. The bar editor
-- never needs to be built, resized or hidden just to browse the catalog.
local _, H = ...
local L, Lib = H.L, H.LibChev
local catalog

function H.openMoreAddons()
    if InCombatLockdown() then H.feedback(L("Open ChocolateBars settings after combat."),false); return false end
    if not catalog then
        local function create(kind,parent,template) return CreateFrame(kind,nil,parent,template) end
        local play,stop
        local name="ChocolateBarsAddonPortfolio"
        local window=CreateFrame("Frame",name,UIParent)
        local escape=CreateFrame("Frame",name.."Escape",window)
        catalog=Lib.NewPortfolioWindow(UIParent,{
            window=window,escape=escape,reduceMotion=InCombatLockdown,
            create=create,host="chocolatebars",locale=H.locale,media=Lib.portfolioMedia,
            title=L("More Addons by Chev"),loaded=L("Loaded"),copy=L("Copy CurseForge URL"),
            hint=L("Select the link, then press Ctrl+C or Command+C to copy it."),
            isLoaded=H.isAddonLoaded,
            play=function(id) catalog.player=play(id) end,
            stop=function() stop() end,
        })
        play,stop=Lib.PortfolioCinema(catalog,{
            create=create,screen=UIParent,locale=H.locale,questPath=H.ui.media.."QuestTogether\\",
        })
        table.insert(UISpecialFrames,name.."Escape")
    end
    catalog:Open()
    return catalog
end
