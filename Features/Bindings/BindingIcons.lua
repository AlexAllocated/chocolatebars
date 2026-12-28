local _,H=...
-- Each row occupies one cell of the atlas built by scripts/binding_icons.py.
-- Related commands share a silhouette and keep their exact Blizzard tooltip.
H.bindingGlyphs={
    {"shortcut",""},
    {"run","TOGGLEAUTORUN STARTAUTORUN"},
    {"stop","STOPAUTORUN STOPCASTING STOPATTACK"},
    {"walk","TOGGLERUN"},
    {"follow","FOLLOWTARGET ASSISTTARGET"},
    {"sheath","TOGGLESHEATH"},
    {"hide","TOGGLEUI"},
    {"bag","TOGGLEBACKPACK OPENALLBAGS TOGGLEBAG1 TOGGLEBAG2 TOGGLEBAG3 TOGGLEBAG4 TOGGLEREAGENTBAG1"},
    {"map","TOGGLEWORLDMAP TOGGLEWORLDMAPSIZE"},
    {"compass","TOGGLEMINIMAP TOGGLEBATTLEFIELDMINIMAP"},
    {"quest","TOGGLEQUESTLOG"},
    {"book","TOGGLESPELLBOOK TOGGLEENCOUNTERJOURNAL"},
    {"talents","TOGGLETALENTS"},
    {"character","TOGGLECHARACTER0 TARGETSELF"},
    {"flag","TOGGLECHARACTER2 TOGGLEGUILDTAB"},
    {"coins","TOGGLECURRENCY"},
    {"tools","TOGGLEPROFESSIONBOOK"},
    {"group","TOGGLESOCIAL TOGGLEFRIENDSTAB TOGGLEWHOTAB TOGGLERAIDTAB TOGGLEQUICKJOINTAB TOGGLEGROUPFINDER TOGGLEDUNGEONSANDRAIDS"},
    {"chat","OPENCHAT OPENCHATSLASH TOGGLECHATTAB CHATBOTTOM CHATPAGEDOWN CHATPAGEUP COMBATLOGBOTTOM COMBATLOGPAGEDOWN COMBATLOGPAGEUP"},
    {"reply","REPLY REPLY2"},
    {"target","TARGETNEARESTENEMY TARGETPREVIOUSENEMY TARGETSCANENEMY VEHICLEAIMUP VEHICLEAIMDOWN VEHICLEAIMINCREMENT VEHICLEAIMDECREMENT TARGETNEARESTENEMYPLAYER TARGETPREVIOUSENEMYPLAYER TARGETLASTHOSTILE TARGETNEAREST TARGETPREVIOUS"},
    {"friendly","TARGETNEARESTFRIEND TARGETPREVIOUSFRIEND TARGETNEARESTFRIENDPLAYER TARGETPREVIOUSFRIENDPLAYER TARGETPARTYMEMBER1 TARGETPARTYMEMBER2 TARGETPARTYMEMBER3 TARGETPARTYMEMBER4"},
    {"focus","FOCUSTARGET TARGETFOCUS TARGETLASTTARGET TARGETMOUSEOVER TARGETTALKER"},
    {"hand","INTERACTTARGET INTERACTMOUSEOVER"},
    {"attack","ATTACKTARGET STARTATTACK PETATTACK"},
    {"paw","TARGETPET TOGGLEPETBOOK TOGGLECOLLECTIONSPETJOURNAL TARGETPARTYPET1 TARGETPARTYPET2 TARGETPARTYPET3 TARGETPARTYPET4"},
    {"plates","NAMEPLATES FRIENDNAMEPLATES ALLNAMEPLATES"},
    {"camera","SCREENSHOT"},
    {"zoomIn","CAMERAZOOMIN MINIMAPZOOMIN"},
    {"zoomOut","CAMERAZOOMOUT MINIMAPZOOMOUT"},
    {"view","NEXTVIEW PREVVIEW CENTERCAMERA FLIPCAMERAYAW"},
    {"gear","TOGGLEGAMEMENU TOGGLEGRAPHICSSETTINGS TOGGLECOOLDOWNVIEWERSETTINGS"},
    {"reload","RELOADUI"},
    {"audio","TOGGLESOUND MASTERVOLUMEUP MASTERVOLUMEDOWN TOGGLE_VOICE_SELF_DEAFEN TOGGLETEXTTOSPEECH TEXT_TO_SPEECH_STOP"},
    {"music","TOGGLEMUSIC"},
    {"mic","TOGGLE_VOICE_SELF_MUTE TOGGLE_VOICE_PUSH_TO_TALK"},
    {"trophy","TOGGLEACHIEVEMENT TOGGLESTATISTICS TOGGLECHARACTER4 TOGGLEWORLDSTATESCORES"},
    {"collection","TOGGLECOLLECTIONS TOGGLECOLLECTIONSTOYBOX TOGGLECOLLECTIONSHEIRLOOM TOGGLECOLLECTIONSWARDROBE"},
    {"mount","TOGGLECOLLECTIONSMOUNTJOURNAL DISMOUNT"},
    {"exit","VEHICLEEXIT VEHICLENEXTSEAT VEHICLEPREVSEAT"},
    {"house","TOGGLEHOUSINGDASHBOARD HOUSING_TOGGLEEDITOR TOGGLEGARRISONLANDINGPAGE"},
    {"bar","PREVIOUSACTIONPAGE NEXTACTIONPAGE"},
    {"lock","TOGGLEACTIONBARLOCK"},
}
local cells={}
local names={}
for i,row in ipairs(H.bindingGlyphs) do
    names[row[1]]=i-1
    for command in row[2]:gmatch("%S+") do cells[command]=i-1 end
end
local numberedBarCommands={ACTIONPAGE=true,ACTIONBUTTON=true,BONUSACTIONBUTTON=true,EXTRAACTIONBUTTON=true,SHAPESHIFTBUTTON=true}
local slotFrames={ActionButton=true,BonusActionButton=true,ExtraActionButton=true,OverrideActionBarButton=true,
    PetActionButton=true,PossessButton=true,StanceButton=true}
function H.isActionBarSlotOrPage(command)
    if cells[command]==names.bar then return true end
    local frame=command:match("^CLICK (%w-)%d+:[^:]+$")
    if frame then return slotFrames[frame] or frame:match("^MultiBar%w+Button$")~=nil end
    return numberedBarCommands[command:match("^([A-Z]+)%d+$")] or command:match("^MULTIACTIONBAR%d+BUTTON%d+$")~=nil
end

-- Keep shortcut families consistent on the HUD and while dragging.
local function bindingCell(command)
    local cell=cells[command]
    if not cell then
        if H.isActionBarSlotOrPage(command) then cell=names.bar
        elseif command:match("^[A-Z]+VIEW%d+$") then cell=names.view
        elseif command:match("^HOUSING_") then cell=names.house
        else cell=names.shortcut end
    end
    return cell
end

-- Hardware cursors can draw Blizzard textures but turn addon images into
-- black squares. Give each HUD glyph a native icon with the same meaning.
local cursorArt={
    shortcut="INV_Misc_Key_01", run="Ability_Rogue_Sprint", stop="Spell_Nature_TimeStop",
    walk="INV_Boots_02", follow="Ability_Tracking", sheath="INV_Sword_04", hide="Ability_Stealth",
    bag="INV_Misc_Bag_08", map="INV_Misc_Map_01", compass="INV_Misc_Spyglass_01",
    quest=[[Cursor\Quest]], book="INV_Misc_Book_09", talents="Spell_Holy_MagicalSentry",
    character="INV_Helmet_03", flag="INV_Banner_01", coins="INV_Misc_Coin_01",
    tools="INV_Hammer_04", group="INV_Misc_GroupLooking", chat=[[WorldMap\ChatBubble_64]],
    reply="INV_Letter_15", target=[[Cursor\Crosshairs]], friendly="Spell_Holy_SealOfProtection",
    focus="Ability_Hunter_SniperShot", hand=[[Cursor\Interact]], attack=[[Cursor\Attack]],
    paw="Ability_Hunter_BeastCall", plates="INV_Misc_Note_01", camera="INV_Misc_Spyglass_02",
    zoomIn=[[Minimap\UI-Minimap-ZoomInButton-Up]], zoomOut=[[Minimap\UI-Minimap-ZoomOutButton-Up]],
    view="Ability_Hunter_EagleEye", gear="INV_Misc_Gear_01", reload="Ability_Vehicle_ReloadAmmo",
    audio=[[Common\VoiceChat-Speaker]], music="INV_Misc_Drum_01", mic=[[Common\VoiceChat-On]],
    trophy="INV_Holiday_Beerfest_BeerfestTrophy", collection="INV_Misc_Toy_07",
    mount="Ability_Mount_RidingHorse", exit=[[Vehicles\UI-Vehicles-Button-Exit-Up]],
    house=[[Cursor\Innkeeper]], bar="INV_Misc_Punchcards_Prismatic", lock=[[Cursor\PickLock]],
    direction0=[[Buttons\Arrow-Up-Up]], direction2=[[Buttons\UI-SpellbookIcon-NextPage-Up]],
    direction4=[[Buttons\Arrow-Down-Up]], direction6=[[Buttons\UI-SpellbookIcon-PrevPage-Up]],
}
function H.bindingCursorTexture(command)
    local marker=command:match("^RAIDTARGET([1-8])$")
    if marker then return [[Interface\TargetingFrame\UI-RaidTargetingIcon_]]..marker..".crosshair" end
    local move=H.moves[command]
    local name=move and move.direction and ("direction"..move.direction) or H.bindingGlyphs[bindingCell(command)+1][1]
    local icon=cursorArt[name]
    if not icon:find("\\",1,true) then icon="Icons\\"..icon end
    return "Interface\\"..icon..".crosshair"
end

function H.showBindingIcon(texture,command,role)
    role=role or "hudAccent"
    local movement=H.moves and H.moves[command]
    if movement and movement.direction then
        texture:SetTexture(H.ui.media.."Directions"); H.ui.setDirection(texture,movement.direction,role); return
    end
    local marker=tonumber(command:match("^RAIDTARGET([1-8])$"))
    if marker then
        H.ui.paint(texture,"SetVertexColor","white")
        local x,y=(marker-1)%4,math.floor((marker-1)/4)
        texture:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        texture:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
        return
    end
    local cell=bindingCell(command)
    local x,y=cell%8,math.floor(cell/8)
    H.ui.paint(texture,"SetVertexColor",role)
    texture:SetTexture(H.ui.media.."Bindings")
    texture:SetTexCoord(x/8,(x+1)/8,y/8,(y+1)/8)
end
