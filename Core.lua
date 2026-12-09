local addon,H=...
local frame=CreateFrame("Frame")
local repaintQueued,macroQueued
local function message(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff76e6ceHandCaster|r  "..text)
end
local function copyRecords(records)
    local out={}
    for id,record in pairs(records) do
        local r={}
        for k,v in pairs(record) do r[k]=v end
        out[id]=r
    end
    return out
end
local function apply()
    local layout,inputs,records=H.current()
    H.live={layout=layout,inputs=CopyTable(inputs),records=copyRecords(records),inactive=H.db.inactive}
    H.rebind(layout,inputs,records,H.db.enabled)
    H.layoutHUD(layout,H.viewSettings(H.db.layout))
end
function H.apply()
    if not H.db then return end
    if InCombatLockdown() then H.pending=true; return end
    H.pending=false
    local ok,why=pcall(apply)
    if not ok then
        if H.bindingOwner then ClearOverrideBindings(H.bindingOwner) end
        H.boundCount=0
        H.hideHUD(); H.live=nil
        message("Setup failed and bindings were released. "..tostring(why))
        geterrorhandler()(why)
    end
    return ok,why
end
local function refreshSoon()
    if repaintQueued then return end
    repaintQueued=true
    C_Timer.After(0,function()
        repaintQueued=false
        H.refreshHUD(true)
    end)
end
local function slash(msg)
    if msg:lower():match("^%s*status%s*$") then
        local version,build,_,interface=GetBuildInfo()
        message(("%s (%s), interface %s. Layout: %s. Mode: %s. Overrides: %d. Pending edits: %s."):format(
            version,build,interface,H.layouts[H.db.layout].name,H.db.mode,H.boundCount or 0,tostring(not not H.pending)))
    else H.openEditor() end
end
local function registerCommands()
    SLASH_HANDCASTER1="/handcaster"
    local available=not hash_SlashCmdList or not hash_SlashCmdList["/HC"]
    if available then
        for k,v in pairs(_G) do
            if type(k)=="string" and k:match("^SLASH_") and type(v)=="string" and v:lower()=="/hc" then available=false; break end
        end
    end
    if available then SLASH_HANDCASTER2="/hc" end
    SlashCmdList.HANDCASTER=slash
end
local function registerSettings()
    if not Settings or not Settings.RegisterCanvasLayoutCategory then return end
    local panel=CreateFrame("Frame")
    local open=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    open:SetSize(180,26); open:SetPoint("TOPLEFT",16,-20); open:SetText("Open HandCaster")
    open:SetScript("OnClick",function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        H.openEditor()
    end)
    local cat=Settings.RegisterCanvasLayoutCategory(panel,"HandCaster")
    Settings.RegisterAddOnCategory(cat)
end
local function start()
    if not H.db or H.started then return end
    H.started=true
    H.reindexMacros()
    registerCommands()
    registerSettings()
    H.apply()
    if not H.char.welcomed then
        message("Type /handcaster to choose a device and map your first control.")
        H.char.welcomed=true
    end
    H.rangeTimer=C_Timer.NewTicker(.35,function()
        if H.live and UnitExists("target") then H.refreshRange() end
    end)
end
local function onEvent(_,event,name)
    if event=="ADDON_LOADED" then
        if name~=addon then return end
        local a,c=H.openDB(HandCasterDB,HandCasterCharacterDB)
        if not a then message(c); return end
        HandCasterDB,HandCasterCharacterDB=a,c
        if IsLoggedIn() then start() end
    elseif event=="PLAYER_LOGIN" then start()
    elseif H.started then
        if event=="MODIFIER_STATE_CHANGED" then H.refreshHUD(false)
        elseif event=="PLAYER_REGEN_DISABLED" then
            H.stopDragging(); H.cancelCapture()
        elseif event=="PLAYER_REGEN_ENABLED" then
            if H.pending then H.apply(); H.editor.notice="Combat ended. Settings applied."; H.refreshEditor() end
        elseif event=="UPDATE_MACROS" then
            if not macroQueued then
                macroQueued=true
                C_Timer.After(0,function()
                    macroQueued=false; H.reindexMacros(); H.apply(); H.refreshEditor()
                end)
            end
        else refreshSoon() end
    end
end
frame:SetScript("OnEvent",onEvent)
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
    "MODIFIER_STATE_CHANGED","UPDATE_MACROS","SPELLS_CHANGED","SPELL_UPDATE_COOLDOWN","SPELL_UPDATE_CHARGES",
    "SPELL_UPDATE_USABLE","ACTIONBAR_UPDATE_USABLE","BAG_UPDATE_DELAYED","BAG_UPDATE_COOLDOWN","PLAYER_TARGET_CHANGED",
    "GET_ITEM_INFO_RECEIVED","PLAYER_ENTERING_WORLD"}) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then frame:RegisterEvent(event) end
end
