local addon,H=...
local L=H.L
local frame=CreateFrame("Frame")
local repaintQueued,editorDirty,bookDirty,macroQueued
local function message(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff76e6ceChocolateBars|r  "..text)
end
-- A mouse also has a compact projection for minimal artwork. It keeps
-- the same controls, bindings and identity when the box is removed.
local function deviceChanged(old,new)
    if old==new then return false end
    return not (old.mouse and old.mouse==new.mouse and old.mirror==new.mirror and old.extras==new.extras)
end
local function apply()
    H.editProfiles.group() -- Resolve the initial device list before building secure routes.
    H.selectMappingScope()
    H.syncSpellRanks()
    local layout,inputs,records=H.current()
    local changed=H.live and deviceChanged(H.live.layout,layout)
    if H.live and (changed or not H.db.enabled) then H.setArranging(false) end
    if changed then H.refreshNativeBindings() end
    local live,plan=H.prepareDevices()
    if not live.enabled then H.setArranging(false) end
    H.closeFlyouts()
    H.layoutHUD(layout,H.viewSettings(H.db.layout))
    H.rebind(layout,H.live.inputs,H.live.records,H.live.enabled,plan)
    H.watchBlizzardBars()
    H.setBlizzardBarMode(H.live.enabled and H.db.blizzardBarMode or "show")
end
function H.apply()
    if not H.db then return end
    if InCombatLockdown() then H.pending=true; return end
    H.pending=false
    local previousDevice=H.live and H.live.layout
    local ok,why=pcall(apply)
    if not ok then
        H.debug:Append(H.LibChev.Text(why,L("Setup failed")),"SETUP")
        H.clearNativeRoutes()
        if H.bindingOwner then ClearOverrideBindings(H.bindingOwner) end
        H.boundCount=0
        H.hideHUD(); H.live=nil
        H.setBlizzardBarMode("show")
        message(H.F("Setup failed and bindings were released. {1}",tostring(why)))
        geterrorhandler()(why)
    elseif previousDevice and deviceChanged(previousDevice,H.live.layout) then
        -- The rebuilt frame pool and snap links now describe the new device.
        -- Queue its HUD and visible settings preview on the same tear clock.
        H.refreshHUDPeels("device")
        H.refreshEditor("device")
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
        H.refreshFlyouts()
        if bookDirty then bookDirty=false; H.refreshSpellBook() end
        if editorDirty then editorDirty=false; H.refreshEditor() end
    end)
end
local routeQueued
local function refreshRoutes()
    if routeQueued then return end
    routeQueued=true
    C_Timer.After(0,function()
        routeQueued=false
        H.apply()
        H.refreshEditor()
    end)
end
local function slash(msg)
    if H.debug:HandleCommand(msg) then return end
    if not H.db then message(L("Settings are unavailable. Use /chocolatebars diag for details.")); return end
    local command=msg:lower():match("^%s*(.-)%s*$")
    if command=="tip" or command=="hint" then H:ShowHint(); return end
    if command=="arrange" then H.setArranging(not H.arranging); return end
    if command=="notes" or command=="patchnotes" then H.openReleaseNotes(); return end
    if msg:lower():match("^%s*status%s*$") then
        local version,build,_,interface=GetBuildInfo()
        message((L("%s (%s), interface %s. Layout: %s. Bars: %d. Overrides: %d. Pending edits: %s.")):format(
            version,build,interface,H.deviceName(H.layouts[H.db.layout]),#H.viewSettings(H.db.layout).widgets,H.boundCount or 0,tostring(not not H.pending)))
    else H.openEditor() end
end
local function registerCommands()
    SLASH_HANDCASTER1="/chocolatebars"
    SLASH_HANDCASTER2="/handcaster"
    local available=not hash_SlashCmdList or not hash_SlashCmdList["/HC"]
    if available then
        for k,v in pairs(_G) do
            if type(k)=="string" and k:match("^SLASH_") and type(v)=="string" and v:lower()=="/hc" then available=false; break end
        end
    end
    if available then SLASH_HANDCASTER3="/hc" end
    SlashCmdList.HANDCASTER=slash
end
local function start()
    if not H.db or H.started then return end
    H.started=true
    H.debug:Append(H.F("Starting {1} keyboard layout.",H.db.layout),"LIFECYCLE")
    H.readAssisted()
    H.indexPetActions()
    H.reindexMacros()
    H.refreshForms()
    H.refreshNativeBindings()
    H.watchPickups()
    H.petFavoritesChanged()
    H.watchMacroRenames()
    H.watchCooldownNumbers()
    CVarCallbackRegistry:RegisterCallback("enableMouseoverCast",H.refreshMouseoverCasting,H)
    CVarCallbackRegistry:RegisterCallback("ActionButtonUseKeyHeldSpell",refreshRoutes,H)
    CVarCallbackRegistry:RegisterCallback("assistedCombatHighlight",function() H.readAssisted(); refreshSoon(true) end,H)
    registerCommands()
    H.registerEditor()
    H.registerEditMode()
    H.attachSpellBook()
    H.apply()
    if not H.char.welcomed then
        message(L("Type /chocolatebars to choose a device and map your first control."))
        H.char.welcomed=true
    end
    H:ScheduleStartupHint()
    H.rangeTimer=C_Timer.NewTicker(.35,function()
        if H.live and H.live.enabled then
            H.refreshRange()
            H.refreshFlyouts()
            if H.assistedChanged() then refreshSoon(true) end
        end
    end)
end
local function onEvent(_,event,name,...)
    if event=="LOADING_SCREEN_ENABLED" or event=="LOADING_SCREEN_DISABLED" then
        H.setPeelLoadingScreen(event=="LOADING_SCREEN_ENABLED")
        H.setNotesLoadingScreen(event=="LOADING_SCREEN_ENABLED")
    elseif event=="ADDON_LOADED" then
        if name=="MaxDps" and H.started then H.refreshHUD() end
        if name=="Blizzard_PlayerSpells" and H.started then H.attachSpellBook() end
        if name=="Blizzard_EditMode" and H.started then H.attachEditManager() end
        if name=="Blizzard_ActionBar" and H.started then H.refreshForms(); H.apply() end
        if name~=addon then return end
        local a,c=H.openDB(HandCasterDB,HandCasterCharacterDB)
        if not a then H.debug:Append(c,"STORAGE"); registerCommands(); message(c); return end
        HandCasterDB,HandCasterCharacterDB=a,c
        if IsLoggedIn() then start() end
    elseif event=="PLAYER_LOGIN" then start()
    elseif H.started then
        if H.castEvents[event] then H.onCastEvent(event,name,...); return
        elseif event=="START_AUTOREPEAT_SPELL" or event=="STOP_AUTOREPEAT_SPELL" then H.setRepeating(event=="START_AUTOREPEAT_SPELL"); return
        elseif event=="SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event=="SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then H.refreshCombatFeedback(); return
        elseif event=="EDIT_MODE_LAYOUTS_UPDATED" then H.queueLayoutRefresh()
        elseif event=="PLAYER_SPECIALIZATION_CHANGED" then
            if name=="player" then H.invalidateSpellRanks(); H.queueLayoutRefresh(); refreshRoutes() end
        elseif event=="TRAIT_CONFIG_UPDATED" or event=="TRAIT_CONFIG_LIST_UPDATED" or event=="ACTIVE_TALENT_GROUP_CHANGED"
            or event=="ACTIVE_PLAYER_SPECIALIZATION_CHANGED" or event=="PLAYER_TALENT_UPDATE" then
            H.invalidateSpellRanks(); refreshRoutes()
        elseif event=="LEARNED_SPELL_IN_SKILL_LINE" then
            H.invalidateSpellRanks(); refreshRoutes()
        elseif event=="SPELL_DATA_LOAD_RESULT" then
            if H.rankDataLoaded(name,...) then refreshRoutes() end
        elseif event=="CURSOR_CHANGED" then
            H.cursorChanged()
            if H.awaitingCursor and not GetCursorInfo() then refreshRoutes() end
        elseif event=="ACTION_RANGE_CHECK_UPDATE" or event=="ACTION_COMBAT_ACTION_RANGE_CHECK_UPDATE" then
            if H.public(name) then H.refreshRange(name,event=="ACTION_COMBAT_ACTION_RANGE_CHECK_UPDATE",...) end
        elseif event=="ACTIONBAR_SLOT_CHANGED" then
            if H.heldSlotChanged(name) then refreshRoutes() else refreshSoon(true,true) end
        elseif event=="ACTIONBAR_PAGE_CHANGED" or event=="UPDATE_BONUS_ACTIONBAR" or event=="UPDATE_OVERRIDE_ACTIONBAR"
            or event=="UPDATE_VEHICLE_ACTIONBAR" or event=="UPDATE_POSSESS_BAR" then refreshSoon(true,true)
        elseif event=="PET_BAR_UPDATE" or event=="UNIT_PET" or event=="PET_SPELL_POWER_UPDATE" or event=="PET_UI_UPDATE" then
            if event~="UNIT_PET" or name=="player" then H.indexPetActions(); refreshSoon(true,true) end
        elseif event=="PET_BAR_UPDATE_COOLDOWN" or event=="PET_BAR_UPDATE_USABLE" then refreshSoon()
        elseif event=="PET_JOURNAL_LIST_UPDATE" then
            if H.petFavoritesChanged() then refreshRoutes() else refreshSoon(true) end
        elseif event=="TRANSMOG_OUTFITS_CHANGED" then refreshRoutes()
        elseif event=="TRANSMOG_DISPLAYED_OUTFIT_CHANGED" or event=="PET_BATTLE_OPENING_START" or event=="PET_BATTLE_CLOSE"
            or event=="UPDATE_SUMMONPETS_ACTION" or event=="COMPANION_UPDATE" then refreshSoon(true)
        elseif event=="EQUIPMENT_SETS_CHANGED" or event=="SPELL_FLYOUT_UPDATE" then
            H.flyoutGeneration=(H.flyoutGeneration or 0)+1; refreshRoutes()
        elseif event=="UNIT_ENTERED_VEHICLE" or event=="UNIT_EXITED_VEHICLE" then
            if name=="player" then refreshSoon(true,true) end
        elseif event=="UPDATE_BINDINGS" then
            H.refreshMouseoverCasting()
            if H.refreshNativeBindings() then H.apply(); H.refreshEditor() end
        elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then H.queueLayoutRefresh()
        elseif event=="MODIFIER_STATE_CHANGED" then H.refreshHUD(true); H.refreshSpellBook(); H.refreshEditor()
        elseif event=="PLAYER_LEAVING_WORLD" then H.setNotesInWorld(false); H.finishWrapperPeels()
        elseif event=="PLAYER_REGEN_DISABLED" then
            H.finishWrapperPeels()
            H.refreshMappingPicker(event); H.setArranging(false); H.cancelCapture(); H.endEditing()
        elseif event=="PLAYER_REGEN_ENABLED" then
            H.refreshMouseoverCasting()
            H.refreshDropTargets(true)
            if H.pending then H.apply(); H.editor.notice=L("Combat ended. Settings applied."); H.refreshEditor() end
        elseif event=="UPDATE_SHAPESHIFT_FORM" or event=="UPDATE_SHAPESHIFT_FORMS" or event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
            if event=="PLAYER_ENTERING_WORLD" then H.indexPetActions(); H.refreshNativeBindings(); H.queueLayoutRefresh() end
            if event=="SPELLS_CHANGED" then H.indexPetActions(); H.flyoutGeneration=(H.flyoutGeneration or 0)+1 end
            if event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then H.invalidateSpellRanks() end
            local rosterChanged=H.refreshForms()
            if rosterChanged or event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then H.apply() end
            refreshSoon(true,true)
            if event=="PLAYER_ENTERING_WORLD" then H.revealStartupBars(name); H.setNotesInWorld(true) end
        elseif event=="SPELL_TEXT_UPDATE" then
            if H.rankTextReady() then H.invalidateSpellRanks(); refreshRoutes() end
            H.refreshKeyTooltip(); H.ui.refreshHelp()
        elseif event=="CURRENT_SPELL_CAST_CHANGED" then H.refreshCurrentSpells()
        elseif event=="LEVEL_LINKED_LEVEL_CHANGED" or event=="PARTY_SYNC_STATE_CHANGED" then refreshSoon(true,true)
        elseif event=="ACTIONBAR_UPDATE_STATE" or event=="SPELL_UPDATE_ICON" or event=="PLAYER_TARGET_CHANGED"
            or event=="UPDATE_MOUSEOVER_UNIT" or event=="PLAYER_EQUIPMENT_CHANGED" then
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
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","LOADING_SCREEN_ENABLED","LOADING_SCREEN_DISABLED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
    "EDIT_MODE_LAYOUTS_UPDATED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_SPECIALIZATION_CHANGED","CURSOR_CHANGED","MODIFIER_STATE_CHANGED","UPDATE_BINDINGS","UPDATE_MACROS","SPELLS_CHANGED","LEARNED_SPELL_IN_SKILL_LINE","SPELL_DATA_LOAD_RESULT","SPELL_TEXT_UPDATE","SPELL_UPDATE_COOLDOWN","SPELL_UPDATE_CHARGES",
    "UPDATE_SHAPESHIFT_FORM","UPDATE_SHAPESHIFT_FORMS","ACTIONBAR_UPDATE_STATE","CURRENT_SPELL_CAST_CHANGED","SPELL_UPDATE_ICON",
    "SPELL_UPDATE_USABLE","ACTIONBAR_UPDATE_USABLE","BAG_UPDATE_DELAYED","BAG_UPDATE_COOLDOWN","PLAYER_TARGET_CHANGED",
    "GET_ITEM_INFO_RECEIVED","PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","LOSS_OF_CONTROL_ADDED","LOSS_OF_CONTROL_UPDATE",
    "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW","SPELL_ACTIVATION_OVERLAY_GLOW_HIDE","START_AUTOREPEAT_SPELL","STOP_AUTOREPEAT_SPELL",
    "PLAYER_ENTER_COMBAT","PLAYER_LEAVE_COMBAT","UPDATE_MOUSEOVER_UNIT","PLAYER_EQUIPMENT_CHANGED","EQUIPMENT_SETS_CHANGED",
    "PET_BAR_UPDATE","PET_BAR_UPDATE_COOLDOWN","PET_BAR_UPDATE_USABLE","UNIT_PET","PET_UI_UPDATE","PET_SPELL_POWER_UPDATE",
    "PET_BATTLE_OPENING_START","PET_BATTLE_CLOSE","TRANSMOG_OUTFITS_CHANGED","TRANSMOG_DISPLAYED_OUTFIT_CHANGED","PET_JOURNAL_LIST_UPDATE","COMPANION_UPDATE","UPDATE_SUMMONPETS_ACTION",
    "LEVEL_LINKED_LEVEL_CHANGED","PARTY_SYNC_STATE_CHANGED","ACTION_RANGE_CHECK_UPDATE","ACTION_COMBAT_ACTION_RANGE_CHECK_UPDATE","SPELL_FLYOUT_UPDATE","TOYS_UPDATED","NEW_TOY_ADDED","NEW_MOUNT_ADDED","ACTIONBAR_SLOT_CHANGED","ACTIONBAR_PAGE_CHANGED",
    "UPDATE_BONUS_ACTIONBAR","UPDATE_OVERRIDE_ACTIONBAR","UPDATE_POSSESS_BAR","UPDATE_VEHICLE_ACTIONBAR",
    "UNIT_ENTERED_VEHICLE","UNIT_EXITED_VEHICLE","TRAIT_CONFIG_UPDATED","TRAIT_CONFIG_LIST_UPDATED","ACTIVE_TALENT_GROUP_CHANGED",
    "ACTIVE_PLAYER_SPECIALIZATION_CHANGED","PLAYER_TALENT_UPDATE"}) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then frame:RegisterEvent(event) end
end

for event in pairs(H.castEvents) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then
        if frame.RegisterUnitEvent then frame:RegisterUnitEvent(event,"player") else frame:RegisterEvent(event) end
    end
end
