local _, H = ...
local L=H.L
-- These are one-time settings transactions. No preset id is saved and no
-- profile, device, mapping, volume or flavor participates in matching.
local choices={
    {id="classic",title=L("Classic"),description=L("Wrapped chocolate with the full unwrapping animation."),artwork="left"},
    {id="unwrapped",title=L("Unwrapped"),description=L("Molded keys on bare chocolate, ready right away."),artwork="unwrapped"},
    {id="keycaps",title=L("Keycaps"),description=L("Individual chocolate keys on a transparent background."),artwork="keycaps"},
    {id="outlined",title=L("Outlined"),description=L("Thin borders and color-coded shortcuts on transparent slots."),artwork="outlined"},
}
local layerColors={"FFFFFF","FFDA54","64E5FF","91F5A6","FFA0D4","FFAA68","C6AEFF","FCFBA5"}
local fields={"borderWidth","borderColor","labelColor","labelOutline","labelSize"}
local bundles={}
for _,entry in ipairs(choices) do
    local outlined=entry.artwork=="outlined"
    local bare=outlined or entry.artwork=="keycaps"
    local values={
        artwork=entry.artwork,titleBars=bare and "hover" or "always",
        wrapperAnimations=entry.id=="classic",
        borderWidth=outlined and 1 or false,borderColor=outlined and "C9A477" or false,
        labelColor=false,labelOutline=outlined and 2 or false,labelSize=outlined and 110 or false,
    }
    for layer=1,#H.layers do values[layer]=outlined and layerColors[layer] or false end
    bundles[entry.id]=values
    entry.values=values
end

local function read(key)
    if key=="artwork" then return H.artworkValue() end
    if key=="titleBars" or key=="wrapperAnimations" then return H.db[key] end
    if type(key)=="number" then return H.buttonChoice(nil,"labelColor",key) or false end
    return H.buttonChoice(nil,key) or false
end

local function write(values)
    H.setArtwork(nil,nil,values.artwork)
    H.setPreference("titleBars",values.titleBars)
    H.setWrapperAnimations(values.wrapperAnimations)
    for _,key in ipairs(fields) do H.setButtonChoice(nil,key,values[key] or nil) end
    for layer=1,#H.layers do H.setButtonChoice(nil,"labelColor",values[layer] or nil,layer) end
end

-- Capture once, after migration and before either saved scope gains defaults.
local intro
function H.captureStyleIntro(account,character)
    intro=H.LibChev.NewAccountIntro(account,character)
end

local function pending()
    return H.db and H.db.appearanceWelcomePending==true
end

local function commit(id)
    local values=bundles[id]
    if not values or H.isUIRestricted() then return false end
    local old,changed={},false
    for key,value in pairs(values) do
        old[key]=read(key)
        if value~=old[key] then changed=true end
    end
    if changed then
        H.runtime:Batch(write,values)
        if not H.apply() then
            H.runtime:Batch(write,old)
            H.apply()
            return false
        end
        H.refreshEditor("style")
    end
    if pending() then
        -- The welcome takes the place of first-install patch notes.
        H.setPreference("appearanceWelcomePending",nil)
        if not H.db.releaseNotesSeenVersion then H.setPreference("releaseNotesSeenVersion",H:GetAddonVersion()) end
        if H.hasLoggedIn then H.revealStartupBars(false) end
    end
    return true
end

H.registerFeature({
    name = "Presets", depends = { "Devices", "ButtonAppearance", "Editor" },
    start = function(f)
        local window
        local function available()
            return not H.isUIRestricted() and UIParent:IsVisible()
        end
        local chooser=H.LibChev.NewPresetChooser({
            definitions=choices,default="classic",custom=L("Custom"),columns=2,allowUnselected=true,
            values=function(id) return bundles[id] end,read=read,commit=commit,pending=pending,
            available=available,
            ready=function(frame) return frame.profile==H.db and frame:IsVisible() and available() end,
            open=function() return H.openStylePresets(true) end,
        })
        function H.matchStylePreset() return chooser:Match() end
        function H.openStylePresets(automatic)
            if not available() then return false end
            if automatic and H.waitForQuestTogetherSetup() then return false end
            if window and window:IsShown() then window:Raise(); return true end
            if automatic and (not H:CanPresentReleaseNotes() or H.editor.panel:IsShown()) then return false end
            if intro and intro.player then
                if automatic then return true end
                intro:Close()
            end
            if automatic and intro and not intro.attempted then
                local started,err=intro:Start({
                    screen=UIParent,locale=H.locale,
                    create=function(kind,parent,template) return CreateFrame(kind,nil,parent,template) end,
                    newWindow=function(parent)
                        local name="ChocolateBarsIntroduction"
                        local frame=CreateFrame("Frame",name,parent)
                        table.insert(UISpecialFrames,name)
                        return frame
                    end,
                },H.wakeStyleWelcome)
                if started then return true end
                if err then H.debug:Append(tostring(err),"LIFECYCLE") end
            end
            if not window then window=H.createStylePresets(chooser) end
            window:Present(chooser:Begin(window,H.db))
            return true
        end
        local function attempt()
            if not H.hasLoggedIn or InCombatLockdown() or not pending() then return end
            if not chooser:Welcome(window) then f:After("welcome",.5,attempt) end
        end
        function H.suspendStylePresets()
            if intro then intro:Close() end
            f:Cancel("welcome")
            if window then window:Hide() end
        end
        function H.wakeStyleWelcome()
            if not H.hasLoggedIn then H.suspendStylePresets()
            elseif pending() and not (intro and intro.player) and not InCombatLockdown() then f:After("welcome",.3,attempt) end
        end
        f:Own(function()
            H.suspendStylePresets()
            H.matchStylePreset,H.openStylePresets,H.suspendStylePresets,H.wakeStyleWelcome=nil,nil,nil,nil
        end)
    end,
})
