local _,H=...
local ui,L=H.ui,H.L

function H.buildRerollOptions(parent,menu,slider)
    local panel=CreateFrame("Frame",nil,parent)
    panel:SetPoint("TOPLEFT",0,-91)
    panel:SetSize(parent:GetWidth(),68)
    local title=L("Reroll flavor")
    local help=L("Select any number of triggers for both random options. Turn off login to keep your last picks across reloads.")
    local label=ui.text(panel,16,0,178,30,14,"ink",title)
    local function caption(button)
        local count,only=0
        for _,choice in ipairs(H.rerollChoices) do
            if H.db.rerollTriggers[choice[1]] then count,only=count+1,choice[2] end
        end
        button:Label(count==0 and L("Manual only") or count==1 and only or H.F("{1} selected",count))
    end
    local function open(button)
        local rows={}
        for _,choice in ipairs(H.rerollChoices) do
            rows[#rows+1]={choice[2],function()
                H.flavorRerolls.toggle(choice)
                panel:Refresh()
                open(button)
            end,H.db.rerollTriggers[choice[1]],help=choice[4] and L("Choose one timer. It restarts after each roll.") or help}
        end
        menu(button,rows,2)
    end
    panel.triggers=ui.button(panel,202,0,256,30,"",open,"dropdown",help)
    panel.triggers.field="reroll"
    ui.fitLine(label,14)
    ui.helpLabel(label,panel.triggers)
    local sync
    sync,panel.minutes=slider(panel,31,L("Minimum time between rerolls"),0,60,1,
        function() return H.db.rerollMinutes end,
        function(value) H.setPreference("rerollMinutes",math.floor(value+.5)) end,
        L("Skip automatic rolls during this time. Clicking the die always works and restarts the wait."),
        {compact=true,format=function(value)
            return value==0 and L("Off") or H.F("{1} min",math.floor(value+.5))
        end})
    function panel:Refresh()
        local all,marked=H.randomFlavorPools()
        local visible=all or marked
        self:SetShown(visible)
        if visible then
            caption(self.triggers)
            sync(H.hasSessionTriggers())
        end
        return visible
    end
    return panel
end
