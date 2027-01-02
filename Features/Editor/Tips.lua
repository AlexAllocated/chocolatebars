local _,H=...
local L=H.L
local linkType="chocolatebarstip"

-- Keep IDs stable across translations, character changes and new tips.
local function catalog()
    return {
        {id="edit", actions={"controls"}, text=L("Unlock the padlock, then right-click a key on your bar to edit its mapping.")},
        {id="unlock", actions={"actions"}, text=L("Unlock the padlock to move spells. Lock it again to cast by clicking.")},
        {id="copy", actions={"controls"}, text=L("Want the same action on two devices? Unlock the padlock, middle-click the original key, then left-click where you want the copy.")},
        {id="modifiers", actions={"bars"}, text=L("Hold Shift, Ctrl or Alt to switch layers. You can combine them for up to eight layers on one bar.")},
        {id="resting", actions={"bars"}, text=L("Want Shift to stay visible? Give it a bar of its own and set Shift as its resting layer.")},
        {id="snap", actions={"actions"}, text=L("Unlock your bars and drag one title to the end of another bar to snap them together.")},
        {id="free", actions={"actions"}, text=L("Hold Alt while moving a bar to place it close to another without snapping.")},
        {id="layouts", actions={"devices"}, text=L("Switching between a keypad and a keyboard? Save a separate Edit Mode layout for each.")},
        {id="power", actions={"devices"}, text=L("Choosing a device only changes which one you edit. Turn off any device you want to set aside.")},
        {id="extra", actions={"devices"}, text=L("The full and right-hand keyboards can show five extra keys. Turn them on in Devices.")},
        {id="move", actions={"controls"}, text=L("Want to replace a keyboard movement command? On Base, use Choose Mapping and confirm the change.")},
        {id="candy", actions={"appearance"}, text=L("Click the candy on a bar to change the shared flavor.")},
        {id="favorites", actions={"appearance"}, text=L("Mark two flavors with hearts, then roll the die beside Random favorite to switch between them.")},
        {id="reroll", actions={"appearance"}, text=L("Want a new flavor when you eat? Choose a random flavor, then select Eat food under Global > Appearance > Reroll flavor.")},
        {id="layer", actions={"bars"}, text=L("Give a single layer its own flavor to spot it at a glance.")},
        {id="crunch", actions={"effects"}, text=L("Want a quieter bite? Turn down the crunch without changing the wrapper volume.")},
        {id="hover", text=L("Hover over a key to find out what its dots, stars and other marks mean.")},
        {id="glow", actions={"cues"}, text=L("Use the glow to find your active bar, or dim the keys on inactive bars.")},
        {id="hud", actions={"actions"}, text=L("At zero HUD opacity your keys still work. Disable the HUD to release the bindings.")},
        {id="spellRanks", actions={"actions"}, text=L("Want a cheaper heal? With Arrange off, right-click the spell to cast a rank once, or scroll over its icon to change the rank on that key.")},
        {id="slot", actions={"controls"}, text=L("A key linked to a Blizzard action slot follows whatever you put in that slot.")},
        {id="notes", actions={"notes"}, text=L("Type /chocolatebars notes to read the patch notes. When a video is available, click the gold Play button to watch it.")},
        {id="alias", text=L("If another addon uses /cb, open settings with /chocolatebars instead.")},
        {id="portfolio", actions={"portfolio"}, text=L("To replay the introduction, open More Addons by Chev in settings and select ChocolateBars.")},
        {id="quiet", actions={"actions"}, text=L("Prefer a quiet login? Turn off startup tips. You can still type /chocolatebars tip anytime.")},
    }
end

-- Only advertise a destination when this client can route our links.
local function navigation()
    if not (LinkUtil and LinkUtil.RegisterLinkHandler and LinkUtil.IsLinkHandlerRegistered)
        or LinkUtil.IsLinkHandlerRegistered(linkType) then return end
    LinkUtil.RegisterLinkHandler(linkType,function(link)
        if IsModifiedClick and IsModifiedClick("CHATLINK") then return end
        local id=H:ParseHintActionLink(link)
        if id then H:HandleHintActionLink(id) end
    end)
    local function page(id,title)
        return {label=function() return title end,run=function() return H.openTipSettings(id) end}
    end
    return {
        actions=page("actions",L("Action bars")),
        effects=page("effects",L("Animation and sound")),
        cues=page("cues",L("Layer activity")),
        appearance=page("appearance",L("Appearance")),
        controls=page("controls",L("Key mappings")),
        devices=page("devices",L("Devices")),
        bars=page("bars",L("Bars")),
        portfolio={label=function() return L("More Addons by Chev") end,run=function() return H.openMoreAddons() end},
        notes={label=function() return L("Patch notes") end,run=function() H.openReleaseNotes() end},
    }
end

H.LibChev.UseTips(H,{
    icon=H.ui.media.."TipIcon",catalog=catalog,label=function() return L("Tip:") end,
    linkType=linkType,actions=navigation(),
    canOpen=function() return not InCombatLockdown() end,
    onError=function(_,reason) H.debug:Append(H.LibChev.Text(reason,"Tip"),"TIPS") end,
    active=function() return H.started and H.db end,
    startup=function() return H.db.enabled and H.db.showStartupTips end,
    store=function() return H.db end,
    schedule=function(_,_,callback,delay)
        H.defer("Editor","tip",delay,callback)
        return true
    end,
    post=function(_,text)
        if not (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage) then return false end
        DEFAULT_CHAT_FRAME:AddMessage(text)
        return true
    end,
})
