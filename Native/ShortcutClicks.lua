local _,H=...
local L=H.L

-- Clicks belong to the displayed layer, even when a different modifier is
-- held over a separate bar. Never run the command currently under the cursor
-- by simulating a key press or evaluating arbitrary binding text.
local secure={}
local function route(command,kind,attribute,value)
    secure[command]={kind,attribute,value}
end
local function macro(command,text)
    route(command,"macro","macrotext",text)
end

-- These are Blizzard secure button actions, installed alongside spell actions
-- before combat. Only fixed, addon-defined commands become macro text.
for command,unit in pairs({TARGETSELF="player",TARGETPET="pet",TARGETFOCUS="focus",TARGETMOUSEOVER="mouseover"}) do
    route(command,"target","unit",unit)
end
for i=1,4 do
    route("TARGETPARTYMEMBER"..i,"target","unit","party"..i)
    route("TARGETPARTYPET"..i,"target","unit","partypet"..i)
end
for i=1,5 do
    route("TARGETARENA"..i,"target","unit","arena"..i)
    route("FOCUSARENA"..i,"focus","unit","arena"..i)
end
route("FOCUSTARGET","focus","unit","target")
route("ASSISTTARGET","assist","unit","target")
route("VEHICLEEXIT","leavevehicle")
for i=1,8 do route("RAIDTARGET"..i,"raidtarget","marker",i) end
route("RAIDTARGETNONE","raidtarget","action","clear")
for i=1,10 do route("BONUSACTIONBUTTON"..i,"pet","action",i) end
for i=1,6 do macro("ACTIONPAGE"..i,"/changeactionbar "..i) end
for command,text in pairs({
    TARGETNEARESTENEMY="/targetenemy", TARGETPREVIOUSENEMY="/targetenemy 1",
    TARGETNEARESTFRIEND="/targetfriend", TARGETPREVIOUSFRIEND="/targetfriend 1",
    TARGETNEARESTENEMYPLAYER="/targetenemyplayer", TARGETPREVIOUSENEMYPLAYER="/targetenemyplayer 1",
    TARGETNEARESTFRIENDPLAYER="/targetfriendplayer", TARGETPREVIOUSFRIENDPLAYER="/targetfriendplayer 1",
    TARGETLASTHOSTILE="/targetlastenemy", TARGETLASTTARGET="/targetlasttarget",
    STARTATTACK="/startattack", STOPATTACK="/stopattack", PETATTACK="/petattack",
    STOPCASTING="/stopcasting", DISMOUNT="/dismount", FOLLOWTARGET="/follow target",
}) do macro(command,text) end

function H.secureShortcut(command)
    if not command then return end
    local action=secure[command]
    if action then return action[1],action[2],action[3] end
    if H.isNativeSlotBinding(command) then return end -- handled by prepareSlotClick
    local kind,value=command:match("^(%u+) (.+)$")
    if kind=="SPELL" then return "spell","spell",value end
    if kind=="ITEM" then return "item","item",value end
    if kind=="MACRO" then return "macro","macro",value end
    local buttonName=command:match("^CLICK ([%w_]+):LeftButton$")
    local stance=command:match("^SHAPESHIFTBUTTON(%d+)$")
    if stance then buttonName="StanceButton"..stance end
    if not buttonName or buttonName:match("^ChocolateBarsInput%d+$") then return end
    local button=_G[buttonName]
    if type(button)=="table" and not (button.IsForbidden and button:IsForbidden())
        and button.IsObjectType and button:IsObjectType("Button")
        and not (button.HasAccessConstraints and button:HasAccessConstraints())
        and not (button.HasAnyForbiddenAspects and Enum and Enum.ForbiddenAspect and button:HasAnyForbiddenAspects(Enum.ForbiddenAspect.ScriptedInput)) then
        return "click","clickbutton",button
    end
end

-- RunBinding itself is protected on Forever, even for ordinary UI commands.
-- Only look up known, directly callable actions. Lookups happen at use time
-- because panels can load late and the available APIs differ by client.
local actions={
    TOGGLESHEATH="ToggleSheath", TOGGLEBACKPACK="ToggleBackpack", OPENALLBAGS="ToggleAllBags",
    TOGGLEAUTORUN="ToggleAutoRun", TOGGLESOUND="Sound_ToggleSound", TOGGLEMUSIC="Sound_ToggleMusic",
    MASTERVOLUMEUP="Sound_MasterVolumeUp", MASTERVOLUMEDOWN="Sound_MasterVolumeDown",
    TOGGLE_VOICE_SELF_MUTE="VoiceChat_ToggleMutedFromUserAction",
    TOGGLE_VOICE_SELF_DEAFEN="VoiceChat_ToggleDeafenedFromUserAction",
    TEXT_TO_SPEECH_STOP="TextToSpeech_StopAll", MINIMAPZOOMIN="Minimap_ZoomIn", MINIMAPZOOMOUT="Minimap_ZoomOut",
    NEXTVIEW="NextView", PREVVIEW="PrevView", CENTERCAMERA="CenterCamera", SCREENSHOT="Screenshot",
    CAMERAZOOMIN="CameraZoomIn", CAMERAZOOMOUT="CameraZoomOut", FLIPCAMERAYAW="FlipCameraYaw",
}
local args={CAMERAZOOMIN=1,CAMERAZOOMOUT=1,FLIPCAMERAYAW=180}
for i=1,5 do
    for _,api in ipairs({"SetView","SaveView","ResetView"}) do
        local name=api:upper()..i
        actions[name],args[name]=api,i
    end
end
-- Blizzard numbers the bag binding names from the opposite end of the row.
for i=1,4 do
    local command="TOGGLEBAG"..i
    actions[command],args[command]="ToggleBag",5-i
end
actions.TOGGLEREAGENTBAG1,args.TOGGLEREAGENTBAG1="ToggleBag",5

local panels={
    TOGGLEWORLDMAP="ToggleWorldMap", TOGGLEQUESTLOG="ToggleQuestLog", TOGGLEMINIMAP="ToggleMinimap",
    TOGGLEBATTLEFIELDMINIMAP="ToggleBattlefieldMap", TOGGLEWORLDSTATESCORES="TogglePVPScoreboardOrResults",
    TOGGLEPROFESSIONBOOK="ToggleProfessionsBook", TOGGLELEGACYSYSTEM="ToggleLegacySystemUI",
    TOGGLEACHIEVEMENT="ToggleAchievementFrame", TOGGLESTATISTICS="ToggleAchievementFrame",
    TOGGLEENCOUNTERJOURNAL="ToggleEncounterJournal", TOGGLESOCIAL="ToggleFriendsFrame",
    TOGGLERAIDTAB="ToggleRaidFrame", TOGGLEQUICKJOINTAB="ToggleQuickJoinPanel",
    TOGGLEGROUPFINDER="ToggleGroupFinderFrame", TOGGLEDUNGEONSANDRAIDS="ToggleGroupFinderFrame",
    TOGGLEGUILDTAB="ToggleGuildFrame", TOGGLECHATTAB="ToggleChannelFrame", TOGGLECOLLECTIONS="ToggleCollectionsJournal",
    TOGGLETEXTTOSPEECH="ToggleTextToSpeechFrame", TOGGLECHARACTER0="ToggleCharacter", TOGGLECHARACTER2="ToggleCharacter",
    PREVIOUSACTIONPAGE="ActionBar_PageDown", NEXTACTIONPAGE="ActionBar_PageUp",
}
args.TOGGLECHARACTER0,args.TOGGLECHARACTER2="PaperDollFrame","ReputationFrame"
args.TOGGLESTATISTICS,args.TOGGLEDUNGEONSANDRAIDS=1,"GroupFinderFrame"
local collections={
    TOGGLECOLLECTIONSTOYBOX="TOYS", TOGGLECOLLECTIONSHEIRLOOM="HEIRLOOMS", TOGGLECOLLECTIONSWARDROBE="APPEARANCES",
    TOGGLECOLLECTIONSMOUNTJOURNAL="MOUNTS", TOGGLECOLLECTIONSPETJOURNAL="PETS",
}
local chat={OPENCHAT="OpenChat",OPENCHATSLASH="OpenChat",REPLY="ReplyTell",REPLY2="ReplyTell2",
    CHATBOTTOM="ScrollToBottom",CHATPAGEUP="ChatPageUp",CHATPAGEDOWN="ChatPageDown"}
local log={COMBATLOGBOTTOM="ScrollToBottom",COMBATLOGPAGEUP="PageUp",COMBATLOGPAGEDOWN="PageDown"}
local settings={NAMEPLATES="nameplateShowEnemies",FRIENDNAMEPLATES="nameplateShowFriendlyPlayers",
    TOGGLEACTIONBARLOCK="lockActionBars",TOGGLEAUTOSELFCAST="autoSelfCast"}
local function toggleSetting(name)
    Settings.SetValue(name,not Settings.GetValue(name))
end
local function togglePlates()
    local show=not (Settings.GetValue("nameplateShowEnemies") and Settings.GetValue("nameplateShowFriendlyPlayers"))
    Settings.SetValue("nameplateShowEnemies",show)
    Settings.SetValue("nameplateShowFriendlyPlayers",show)
end

-- Mirror QuestTogether/Bindings.xml. Resolve the addon at click time so
-- ChocolateBars remains independent of install and load order.
local questTogetherActions={
    QUESTTOGETHER_PARTY_LOG="party_log", QUESTTOGETHER_MENU="menu",
    QUESTTOGETHER_QUEST_PARTNERS="quest_partners", QUESTTOGETHER_FOLLOW_TARGET="follow_target",
    QUESTTOGETHER_STOP_FOLLOW="stop_follow", QUESTTOGETHER_CHAT="chat", QUESTTOGETHER_SETTINGS="settings",
}
local function questTogetherShortcut(action)
    QuestTogether:HandleKeybinding(action)
end

-- Return a handler, whether it must wait for combat to end, and its
-- optional argument (or the receiver for a frame method).
local function clickRoute(b,command)
    local installed=b.chocolateBarsActions and b.chocolateBarsActions[H.layers[b.displayLayer].prefix.."1"]
    if installed and installed.kind then return "secure" end
    if questTogetherActions[command] and type(QuestTogether)=="table" and type(QuestTogether.HandleKeybinding)=="function" then
        return questTogetherShortcut,true,questTogetherActions[command]
    end
    if actions[command] then return _G[actions[command]],false,args[command] end
    if chat[command] and ChatFrameUtil then
        return ChatFrameUtil[chat[command]],false,command=="OPENCHATSLASH" and "/" or nil
    end
    if log[command] and ChatFrame2 then return ChatFrame2[log[command]],false,ChatFrame2 end
    if command=="TOGGLEFPS" and FramerateFrame then return FramerateFrame.Toggle,false,FramerateFrame end
    if command=="ITEMCOMPARISONCYCLING" then return GameTooltip_CycleSecondaryComparedItem,false,GameTooltip end
    if DISALLOW_FRAME_TOGGLING then return end
    if panels[command] then return _G[panels[command]],true,args[command] end
    if command=="TOGGLEUI" then return SetUIVisibility,true,false end
    if command=="TOGGLECURRENCY" and CharacterFrame then return CharacterFrame.ToggleTokenFrame,true,CharacterFrame end
    if command=="TOGGLECHARACTER4" then
        if TogglePVPUI then return TogglePVPUI,true end
        return ToggleCharacter,true,"PVPRankFrame"
    end
    if command=="TOGGLEFRIENDSTAB" then return ToggleFriendsFrame,true,FRIEND_TAB_FRIENDS end
    if command=="TOGGLEWHOTAB" then
        if LFGVanilla_ToggleFrame then return LFGVanilla_ToggleFrame,true,LFG_TAB_WHO end
        return ToggleFriendsFrame,true,FRIEND_TAB_WHO
    end
    if PlayerSpellsUtil then
        if command=="TOGGLESPELLBOOK" then return PlayerSpellsUtil.ToggleSpellBookFrame,true end
        if command=="TOGGLETALENTS" then return PlayerSpellsUtil.ToggleClassTalentOrSpecFrame,true end
        if command=="TOGGLEPETBOOK" and PlayerSpellsUtil.SpellBookCategories then
            return PlayerSpellsUtil.ToggleSpellBookFrame,true,PlayerSpellsUtil.SpellBookCategories.Pet
        end
    end
    if collections[command] then
        local tab=_G["COLLECTIONS_JOURNAL_TAB_INDEX_"..collections[command]]
        if tab then return ToggleCollectionsJournal,true,tab end
    end
    if command=="TOGGLEGARRISONLANDINGPAGE" and ExpansionLandingPageMinimapButton and ExpansionLandingPageMinimapButton:IsShown() then
        return ExpansionLandingPageMinimapButton.ToggleLandingPage,true,ExpansionLandingPageMinimapButton
    end
    if command=="TOGGLECOOLDOWNVIEWERSETTINGS" and CooldownViewerSettings then
        return CooldownViewerSettings.TogglePanel,true,CooldownViewerSettings
    end
    if HousingFramesUtil then
        if command=="HOUSING_TOGGLEEDITOR" then return HousingFramesUtil.ToggleHouseEditor,true end
        if command=="TOGGLEHOUSINGDASHBOARD" then return HousingFramesUtil.ToggleHousingDashboard,true end
    end
    if Settings and Settings.GetValue and Settings.SetValue then
        if settings[command] then return toggleSetting,true,settings[command] end
        if command=="ALLNAMEPLATES" then return togglePlates,true end
    end
end
local function shortcut(b)
    if b.displayAction or b.displayModifier or b.key.pair or H.isNativeSlotBinding(b.displayBinding) then return end
    return b.displayBinding or (b.displayMove and b.displayMove[1])
end
local function useKey(b,combat)
    local token=(b.widget and b.widget.deviceLive or H.live).inputs[b.key.id]
    if not token then return L("This shortcut cannot be clicked.") end
    local text=GetBindingText(token,1)
    if not text or text=="" then text=token end
    if b.displayLayer~=1 then text=H.layers[b.displayLayer].name.."+"..text end
    if combat then return H.F("In combat, use {1}.",text) end
    return H.F("Keyboard only. Press {1}.",text)
end
function H.shortcutHint(b)
    local command=shortcut(b)
    if not command then return end
    local route,panel=clickRoute(b,command)
    if not route then return useKey(b) end
    if panel and InCombatLockdown() then return useKey(b,true) end
    return L("Left-click to use this shortcut.")
end

function H.clickShortcut(b,down)
    if H.arranging or H.editMode.active or not H.live or not H.live.enabled or H.isDraggingAbility() or GetCursorInfo() then return end
    local command=shortcut(b)
    if not command then return end
    -- The HUD registers both edges for casting. Dispatch UI shortcuts once.
    if down then return end
    local route,panel,arg=clickRoute(b,command)
    if route=="secure" then return end
    local blocked=panel and InCombatLockdown()
    if type(route)=="function" and not blocked then
        -- A toggle can return false to mean that the panel just closed.
        local ok
        if arg~=nil then ok=pcall(route,arg) else ok=pcall(route) end
        if ok then return end
    end
    H.feedback(useKey(b,blocked),false)
end
