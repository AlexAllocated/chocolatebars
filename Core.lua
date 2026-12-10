local addon,H=...
local frame=CreateFrame("Frame")
local repaintQueued,editorDirty,bookDirty,macroQueued
local function message(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff76e6ceHandCaster|r  "..text)
end
local function apply()
    local layout,inputs,records=H.current()
    if H.live and (layout~=H.live.layout or not H.db.enabled) then H.setArranging(false) end
    local effective=H.effectiveInputs(layout,inputs,records)
    H.live={stanceBySlot=H.stanceBySlot,enabled=H.db.enabled,layout=layout,inputs=effective,records=H.resolveRecords(layout,effective,records),
        inactive=H.db.inactive}
    H.rebind(layout,H.live.inputs,H.live.records,H.db.enabled)
    H.layoutHUD(layout,H.viewSettings(H.db.layout))
    H.watchBlizzardBars()
    H.showBlizzardBars(not (H.db.enabled and H.db.hideBlizzardBars))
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
        H.showBlizzardBars(true)
        message("Setup failed and bindings were released. "..tostring(why))
        geterrorhandler()(why)
    end
    H.refreshSpellBook()
    return ok,why
end
local function refreshSoon(refreshSettings,refreshBook)
    bookDirty=bookDirty or refreshBook
    editorDirty=editorDirty or refreshSettings
    if repaintQueued then return end
    repaintQueued=true
    C_Timer.After(0,function()
        repaintQueued=false
        H.refreshHUD(true)
        if bookDirty then bookDirty=false; H.refreshSpellBook() end
        if editorDirty then editorDirty=false; H.refreshEditor() end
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
local function start()
    if not H.db or H.started then return end
    H.started=true
    H.reindexMacros()
    H.refreshForms()
    H.refreshNativeBindings()
    H.watchPickups()
    H.watchCooldownNumbers()
    CVarCallbackRegistry:RegisterCallback("enableMouseoverCast",H.refreshMouseoverCasting,H)
    registerCommands()
    H.registerEditor()
    H.registerEditMode()
    H.attachSpellBook()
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
        if name=="Blizzard_PlayerSpells" and H.started then H.attachSpellBook() end
        if name=="Blizzard_EditMode" and H.started then H.attachEditManager() end
        if name=="Blizzard_ActionBar" and H.started then H.refreshForms(); H.apply() end
        if name~=addon then return end
        local a,c=H.openDB(HandCasterDB,HandCasterCharacterDB)
        if not a then message(c); return end
        HandCasterDB,HandCasterCharacterDB=a,c
        if IsLoggedIn() then start() end
    elseif event=="PLAYER_LOGIN" then start()
    elseif H.started then
        if event=="EDIT_MODE_LAYOUTS_UPDATED" then H.queueLayoutRefresh()
        elseif event=="PLAYER_SPECIALIZATION_CHANGED" then
            if name=="player" then H.queueLayoutRefresh() end
        elseif event=="CURSOR_CHANGED" then H.cursorChanged()
        elseif event=="UPDATE_BINDINGS" then
            H.refreshMouseoverCasting()
            if H.refreshNativeBindings() then H.apply(); H.refreshEditor() end
        elseif event=="MODIFIER_STATE_CHANGED" then H.refreshHUD(false); H.refreshSpellBook()
        elseif event=="PLAYER_REGEN_DISABLED" then
            H.refreshMappingPicker(event); H.setArranging(false); H.cancelCapture(); H.endEditing()
        elseif event=="PLAYER_REGEN_ENABLED" then
            H.refreshMouseoverCasting()
            H.refreshDropTargets(true)
            if H.pending then H.apply(); H.editor.notice="Combat ended. Settings applied."; H.refreshEditor() end
        elseif event=="UPDATE_SHAPESHIFT_FORM" or event=="UPDATE_SHAPESHIFT_FORMS" or event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
            if event=="PLAYER_ENTERING_WORLD" then H.refreshNativeBindings(); H.queueLayoutRefresh() end
            local rosterChanged=H.refreshForms()
            if rosterChanged or event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then H.apply() end
            refreshSoon(true,true)
        elseif event=="CURRENT_SPELL_CAST_CHANGED" then H.refreshCurrentSpells()
        elseif event=="ACTIONBAR_UPDATE_STATE" or event=="SPELL_UPDATE_ICON" then
            refreshSoon(true)
        elseif event=="UPDATE_MACROS" then
            if not macroQueued then
                macroQueued=true
                C_Timer.After(0,function()
                    macroQueued=false; H.reindexMacros(); H.apply(); H.refreshEditor(); H.refreshMappingPicker("UPDATE_MACROS")
                end)
            end
        else refreshSoon() end
        if event~="UPDATE_MACROS" and event~="PLAYER_REGEN_DISABLED" then H.refreshMappingPicker(event) end
    end
end
frame:SetScript("OnEvent",onEvent)
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
    "EDIT_MODE_LAYOUTS_UPDATED","PLAYER_SPECIALIZATION_CHANGED","CURSOR_CHANGED","MODIFIER_STATE_CHANGED","UPDATE_BINDINGS","UPDATE_MACROS","SPELLS_CHANGED","SPELL_UPDATE_COOLDOWN","SPELL_UPDATE_CHARGES",
    "UPDATE_SHAPESHIFT_FORM","UPDATE_SHAPESHIFT_FORMS","ACTIONBAR_UPDATE_STATE","CURRENT_SPELL_CAST_CHANGED","SPELL_UPDATE_ICON",
    "SPELL_UPDATE_USABLE","ACTIONBAR_UPDATE_USABLE","BAG_UPDATE_DELAYED","BAG_UPDATE_COOLDOWN","PLAYER_TARGET_CHANGED",
    "GET_ITEM_INFO_RECEIVED","PLAYER_ENTERING_WORLD"}) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then frame:RegisterEvent(event) end
end
