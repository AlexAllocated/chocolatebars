local _, H = ...
local L=H.L
H.layers = {
    {name=L("Base"),prefix=""}, {name=L("Shift"),prefix="shift-"}, {name=L("Ctrl"),prefix="ctrl-"},
    {name=L("Ctrl+Shift"),prefix="ctrl-shift-"}, {name=L("Alt"),prefix="alt-"},
    {name=L("Alt+Shift"),prefix="alt-shift-"}, {name=L("Alt+Ctrl"),prefix="alt-ctrl-"},
    {name=L("Alt+Ctrl+Shift"),prefix="alt-ctrl-shift-"},
}
H.modKeys = {LSHIFT="SHIFT",RSHIFT="SHIFT",SHIFT="SHIFT",LCTRL="CTRL",RCTRL="CTRL",
    CTRL="CTRL",LALT="ALT",RALT="ALT",ALT="ALT"}
function H.layerNow()
    return 1 + (IsShiftKeyDown() and 1 or 0) + (IsControlKeyDown() and 2 or 0) + (IsAltKeyDown() and 4 or 0)
end
local function tableAt(parent,key)
    if type(parent[key]) ~= "table" then parent[key] = {} end
    return parent[key]
end
local function migrateArtwork(account,previousLayout)
    if type(account.artwork)=="boolean" then return end
    local active=account.views[previousLayout] or account.views[account.layout]
    local source=type(active)=="table" and active.dynamic
    if account.mode=="fixed" and type(active)=="table" and type(active.fixed)=="table" then
        source=active.fixed[1] or source
        for layer=1,#H.layers do
            if type(active.shown)=="table" and active.shown[layer] and active.fixed[layer] then
                source=active.fixed[layer]; break
            end
        end
    end
    account.artwork=not (type(source)=="table" and source.background==false)
    for _,device in pairs(account.views) do
        if type(device)=="table" then
            if type(device.dynamic)=="table" then device.dynamic.background=nil end
            if type(device.fixed)=="table" then
                for _,layer in pairs(device.fixed) do
                    if type(layer)=="table" then layer.background=nil end
                end
            end
        end
    end
end
H.inactiveCueOrder={"fade","matte","foil","print","outline","glow"}
H.minInactiveOpacity=.10
function H.snapshotBarLighting(live)
    live.glowIntensity=H.db.glowIntensity
    live.outlineStrength=H.db.outlineStrength
end
function H.snapshotInactiveCues(live)
    local cues=H.db.inactiveCues
    live.matte,live.foil,live.printMark=cues.matte,cues.foil,cues.print
    live.barOutline,live.barGlow=cues.outline,cues.glow
    H.snapshotBarLighting(live)
    live.matteIntensity=H.db.matteIntensity
    H.ui.setMatteIntensity(live.matteIntensity)
    live.inactive=cues.fade and H.db.inactive or 1
end

-- Both models used to store their placements under "tartarus". Migrate
-- account and character profiles independently on each owner's first load.
local function splitTartarusPositions(owner)
    if owner.splitTartarus then return end
    for _,group in pairs(owner.positions or {}) do
        local additions={}
        for id,position in pairs(group) do
            local suffix=type(id)=="string" and id:match("^tartarus:(.+)$")
            if suffix and not group["tartarusPro:"..suffix] then
                additions["tartarusPro:"..suffix]=CopyTable(position)
            end
        end
        for id,position in pairs(additions) do group[id]=position end
    end
    owner.splitTartarus=true
end

local function bounded(value,limit,default)
    if type(value)~="number" or value~=value then return default end
    return math.max(0,math.min(limit,value))
end

local spellEdits=0
function H.openDB(account, character)
    account = type(account) == "table" and account or {}
    character = type(character) == "table" and character or {}
    if (account.version~=nil and account.version~=1 and account.version~=2)
        or (character.version~=nil and character.version~=1) then
        return nil,L("Unknown settings version. ChocolateBars is paused.")
    end
    -- Only a genuinely blank install gets setup. A missing flag on an old
    -- account (including the first login on an alt) means leave it alone.
    if not next(account) and not next(character) then account.appearanceWelcomePending=true end
    if not H.tartarusModels[account.tartarusModel] then account.tartarusModel=nil end
    account.keyboardLayout=H.useKeyboardLayout(account.keyboardLayout,tableAt(account,"views"))
    local previousLayout=account.layout
    if not H.layouts[previousLayout] then account.layout=H.layoutOrder[1] end
    if type(account.autoUpgradeRanks)~="boolean" then account.autoUpgradeRanks=true end
    if type(account.showRankBadges)~="boolean" then account.showRankBadges=true end
    if account.arrangeMode~="abilities" then account.arrangeMode="both" end
    if account.enabled == nil then account.enabled = true end
    if type(account.showStartupTips)~="boolean" then account.showStartupTips=true end
    if type(account.bites)~="boolean" then account.bites=true end
    if type(account.wrapperAnimations)~="boolean" then account.wrapperAnimations=true end
    if type(account.soundEffects)~="boolean" then account.soundEffects=true end
    account.tearVolume=H.roundSoundVolume(type(account.tearVolume)=="number" and account.tearVolume or .25,"tear")
    account.breakVolume=H.roundSoundVolume(type(account.breakVolume)=="number" and account.breakVolume or 1)
    account.crunchVolume=H.roundSoundVolume(type(account.crunchVolume)=="number" and account.crunchVolume or .80)
    account.movementLayers=nil
    account.allowModifiedMovement=nil
    local mode=account.blizzardBarMode
    if mode~="show" and mode~="main" and mode~="all" then
        account.blizzardBarMode=account.hideBlizzardBars==false and "show" or "all"
    end
    account.hideBlizzardBars=nil
    if account.titleBars~="hover" and account.titleBars~="hidden" then account.titleBars="always" end
    account.keypadPreset=nil
    character.keypadInputDefaults=nil
    account.palm=nil -- Retire the optional Tartarus extension on existing saves.
    account.locked = nil -- Retire the old HUD header drag preference.
    account.hudOpacity=bounded(account.hudOpacity,1,1)
    -- Older saves used the inactive opacity before there were individual cue switches.
    local legacyFade = account.inactiveCues == nil and type(account.inactive) == "number"
    account.inactive=math.max(H.minInactiveOpacity,bounded(account.inactive,1,.80))
    account.matteIntensity=bounded(account.matteIntensity,1,.67)
    account.outlineStrength=bounded(account.outlineStrength,1,1)
    account.glowIntensity=bounded(account.glowIntensity,1,.5)
    account.pulseSpeed=nil -- Retired with the animated glow.
    local cues=tableAt(account,"inactiveCues")
    local predatesGlow = cues.glow == nil and next(cues) ~= nil
    local companionCue = (legacyFade or predatesGlow) and "fade" or "glow"
    for _,id in ipairs(H.inactiveCueOrder) do
        if type(cues[id])~="boolean" then cues[id]=id=="foil" or id==companionCue end
    end
    for family in pairs(H.familyLayouts) do
        tableAt(tableAt(account,"inputs"),family)
        tableAt(tableAt(character,"assignments"),family)
    end
    -- Finger and thumb assignments keep their physical IDs when upgrading a preview.
    -- Previous custom inputs no longer participate in binding discovery.
    wipe(account.inputs.tartarus)
    H.loadRerollSettings(account)
    H.loadFlavorFavorites(account)
    local layerThemes=tableAt(account,"layerThemes")
    for layer,id in pairs(layerThemes) do
        if not H.layers[layer] or not H.ui.isFlavorChoice(id) then layerThemes[layer]=nil end
    end
    local modes={wrapped=true,unwrapped=true,keycaps=true,outlined=true,actions=true}
    if not modes[account.barArtwork] then
        migrateArtwork(account,previousLayout)
        if account.artwork then
            local wrapped=account.wrapped
            if type(wrapped)~="boolean" then
                wrapped=type(account.theme)~="string" or H.ui.isFlavorChoice(account.theme)
            end
            account.barArtwork=wrapped and "wrapped" or "unwrapped"
        else
            local bare=account.bareKeyStyle
            account.barArtwork=(bare=="outlined" or bare=="actions") and bare or "keycaps"
        end
    end
    account.artwork,account.wrapped,account.bareKeyStyle=nil,nil,nil
    account.layerWrappers,account.layerEnds=nil,nil
    if account.wrapSide~="left" and account.wrapSide~="right" and account.wrapSide~="both" then account.wrapSide=nil end
    if account.layout=="tartarus" and account.tartarusModel=="Pro" then account.layout="tartarusPro" end
    if account.layout=="tartarusPro" then account.tartarusModel="Pro" end
    splitTartarusPositions(account)
    splitTartarusPositions(character)
    -- Carry the old fixed-layer positions forward before retiring account.mode.
    for _,layoutID in ipairs(H.layoutOrder) do
        if layoutID=="tartarusPro" and not account.views[layoutID] then
            account.views[layoutID]=CopyTable(account.views.tartarus)
        end
        H.migrateWidgets(account,layoutID,account.mode=="fixed")
        local group=account.views[layoutID]
        if H.layouts[layoutID].compact and account.tartarusWheel==false and group.wheel==nil then group.wheel=false end
        for _,bar in ipairs(group.widgets) do bar.wrapped,bar.wrapSide=nil,nil end
        if group.thumb then group.thumb.wrapped,group.thumb.wrapSide=nil,nil end
    end
    account.mode,account.tartarusWheel=nil,nil
    account.version,character.version=2,1
    H.db, H.char = account, character
    spellEdits=spellEdits+1
    H.initDevices(account)
    H.loadButtonStyles(account)
    H.scopedAssignments,H.scopeKey=nil,nil
    H.selectTheme(H.sharedFlavor())
    return account,character
end
function H.hasChocolateArtwork(mode)
    mode=mode or H.presentation(H.db.layout)
    return mode=="wrapped" or mode=="unwrapped"
end
function H.defaultPosition(slot)
    -- A free Base bar follows the bottom edge until it is moved or resized.
    -- Numbered slots keep their staggered positions, including legacy fixed bars.
    if not slot then return .5,"BOTTOM" end
    return slot%2==1 and .29 or .71, .2+.19*(math.floor((slot-1)/2)%4)
end
local function makeWidget(id,slot,home,old)
    local x,y=H.defaultPosition(slot)
    local widget={id=id,slot=slot,home=home,x=x,y=y,
        scale=1,opacity=1}
    for _,key in ipairs({"x","y","scale","opacity"}) do
        if old and type(old[key])=="number" then widget[key]=old[key] end
    end
    return widget
end
function H.migrateWidgets(account,layoutID,separate)
    local old=account.views[layoutID] or {}
    if H.layouts[layoutID].thumbBar then old.thumb=old.thumb or {id="thumb",x=.76,y=.24,scale=1,opacity=1} end
    local group=old.widgets and old or {widgets={},owners={},nextID=1,thumb=old.thumb}
    if layoutID=="ansi" or layoutID=="right" then group.extendedKeys=old.extendedKeys==true end
    if type(group.mappedKeyLabels)~="boolean" then group.mappedKeyLabels=H.layouts[layoutID].family~="tartarus" end
    if type(group.emptyKeyLabels)~="boolean" then group.emptyKeyLabels=true end
    if old.widgets then return end
    if separate then
        local shown=old.shown or {true,true}
        for n=1,#H.layers do
            if n==1 or shown[n] then
                group.widgets[#group.widgets+1]=makeWidget(n,n,n,old.fixed and old.fixed[n])
                if n~=1 then group.owners[n]=n end
            end
        end
    else
        group.widgets[1]=makeWidget("dynamic",nil,1,old.dynamic)
    end
    -- Preserve the placement keys already saved in account, character and preset profiles.
    account.views[layoutID]=group
end
function H.viewSettings(layoutID)
    return H.db.views[layoutID]
end
function H.addWidget(layoutID)
    local group=H.viewSettings(layoutID)
    local id=group.nextID
    group.nextID=id+1
    local occupied={}
    for _,widget in ipairs(group.widgets) do occupied[widget.slot or 1]=true end
    local slot=2
    while occupied[slot] do slot=slot+1 end
    local widget=makeWidget("widget"..id,slot)
    group.widgets[#group.widgets+1]=widget
    H.indexDevice(layoutID)
    return widget
end
function H.ownsLayer(group,w,n)
    return (group.owners[n] or group.widgets[1].id)==w.id
end
function H.widgetHome(group,w)
    if w==group.widgets[1] then return 1 end
    if w.home and H.ownsLayer(group,w,w.home) then return w.home end
    for n=2,#H.layers do if H.ownsLayer(group,w,n) then return n end end
end
-- Both style controls share the same inheritance path. A normal layer
-- belongs to its device, so its overrides go with it when it changes bars.
-- The thumb bar has independent layers and never steals a finger override.
local wrappedChoices={left=true,right=true,both=true}
local function validArtwork(value)
    return wrappedChoices[value] or value=="unwrapped" or value=="keycaps" or value=="outlined" or value=="actions"
end
function H.validateStyles(group,legacy)
    local function clean(owner,layers)
        if not validArtwork(owner.artwork) then owner.artwork=nil end
        if not H.ui.isFlavorChoice(owner.theme) then owner.theme=nil end
        if not layers then return end
        local art=tableAt(owner,"layerArtwork")
        local flavors=tableAt(owner,"flavors")
        for n,value in pairs(art) do if not H.layers[n] or not validArtwork(value) then art[n]=nil end end
        for n,value in pairs(flavors) do if not H.layers[n] or not H.ui.isFlavorChoice(value) then flavors[n]=nil end end
    end
    if not group.flavors then group.flavors=CopyTable(legacy) end
    clean(group,true)
    for _,w in ipairs(group.widgets) do clean(w) end
    if group.thumb then clean(group.thumb,true) end
end
local function styleValue(bar,layer,id,field,layers,default)
    if bar or layer then id=id or H.deviceOf(bar) end
    local g=id and H.db.views[id]
    if g and layer and layer~=0 then
        local owner=bar==g.thumb and bar or g
        local value=owner[layers] and owner[layers][layer]
        if value then return value,"layer" end
    end
    if bar and bar[field] then return bar[field],"bar" end
    if g and g[field] then return g[field],"device" end
    return default,"defaults"
end
function H.flavorValue(bar,layer,id)
    return styleValue(bar,layer,id,"theme","flavors",H.sharedFlavor())
end
function H.pinFavoriteFlavors(choice,id)
    local function pin(owner)
        if owner.theme==choice then owner.theme=id end
        for layer,value in pairs(owner.flavors or {}) do
            if value==choice then owner.flavors[layer]=id end
        end
    end
    for device,g in pairs(H.db.views) do
        if H.layouts[device] then
            pin(g)
            for _,bar in ipairs(g.widgets) do pin(bar) end
            if g.thumb then pin(g.thumb) end
        end
    end
end
function H.artworkValue(bar,layer,id)
    local mode=H.db.barArtwork
    return styleValue(bar,layer,id,"artwork","layerArtwork",mode=="wrapped" and H.wrapSide() or mode)
end
function H.wrapSide()
    return H.db.wrapSide or "left"
end
function H.presentation(id,bar,layer)
    local choice=H.artworkValue(bar,layer,id)
    if wrappedChoices[choice] then return "wrapped",choice end
    return choice,"left"
end
function H.writeStyle(bar,layer,id,field,layers,value)
    local g=H.db.views[id or H.deviceOf(bar)]
    if layer then
        local owner=bar==g.thumb and bar or g
        tableAt(owner,layers)[layer]=value
    else
        (bar or g)[field]=value
    end
end
function H.setArtwork(bar,layer,choice,id)
    if choice and not validArtwork(choice) then return end
    if bar or layer or id then
        H.writeStyle(bar,layer,id,"artwork","layerArtwork",choice)
    elseif wrappedChoices[choice] then
        H.db.barArtwork,H.db.wrapSide="wrapped",choice
    elseif choice then
        H.db.barArtwork,H.db.wrapSide=choice,nil
    end
end
function H.barIndexForLayer(group,layer)
    for index,bar in ipairs(group.widgets) do
        if H.ownsLayer(group,bar,layer) then return index end
    end
end
function H.barForLayer(group,layer)
    return group.widgets[H.barIndexForLayer(group,layer)]
end
function H.widgetName(index)
    return index==1 and L("Base bar") or H.F("Bar {1}",index)
end
local summaryOrder={1,2,3,5,4,6,7,8}
function H.widgetLayers(group,w)
    local names={}
    for _,n in ipairs(summaryOrder) do
        if H.ownsLayer(group,w,n) then names[#names+1]=H.layers[n].name end
    end
    if #names==0 then return L("Choose layers"),L("Assign a modifier layer to show this bar on the HUD.") end
    local full=table.concat(names,", ")
    local brief=#names<=2 and full or (H.F("{1}, {2} + {3} more",names[1], names[2], (#names-2)))
    return brief,H.F("Displays {1}.",full)
end
function H.toggleWidgetLayer(group,w,n)
    if n==1 then return false end
    local former=group.owners[n]
    if w==group.widgets[1] or former==w.id then group.owners[n]=nil
    else group.owners[n]=w.id end
    for _,widget in ipairs(group.widgets) do widget.home=H.widgetHome(group,widget) end
    return true
end
function H.removeWidget(group,index)
    if index<=1 or not group.widgets[index] then return end
    local id=table.remove(group.widgets,index).id
    for _,w in ipairs(group.widgets) do
        if w.dockTo==id then w.dockTo,w.dockSide=nil,nil end
    end
    for layoutID,g in pairs(H.db.views) do
        if g==group then H.editProfiles.removeBar(layoutID,id); break end
    end
    for n,owner in pairs(group.owners) do if owner==id then group.owners[n]=nil end end
end
function H.resetPositions()
    for _,w in ipairs(H.viewSettings(H.db.layout).widgets) do w.x,w.y=H.defaultPosition(w.slot) end
end
-- Secure mouse buttons cannot move on modifier changes. Keep one footprint
-- for all reachable layers, shrinking it only when every layer is minimal.
function H.artworkFootprint(id)
    local group=H.db.views[id]
    local fixed=H.layouts[id].mouse and not group.follow
    local mode="actions"
    local function include(bar,n)
        local value=H.presentation(id,bar,n)
        if value=="wrapped" or value=="unwrapped" and mode~="wrapped" then mode=value end
    end
    for n=1,fixed and 1 or #H.layers do
        include(H.barForLayer(group,n),n)
        if group.thumb and H.thumbMode(id)~="hidden" then
            include(group.thumb,group.thumbFollow and n or 0)
        end
        if mode=="wrapped" then break end
    end
    return mode
end
function H.current(id,footprint)
    if not H.layouts[H.db.layout] then H.db.layout=H.layoutOrder[1] end
    id=id or H.db.layout
    local layout = H.layouts[id]
    local group=H.viewSettings(id)
    if layout.compact and group.wheel==false then layout=layout.compact end
    if layout.mouse then
        if group.mirror then layout=layout.reverse end
        if not H.hasChocolateArtwork(footprint or H.artworkFootprint(id)) then layout=layout.minimal end
        if group.extras then layout=layout.expanded end
    end
    local bank=layout.bank or layout.family
    return layout,H.db.inputs[bank],tableAt(H.scopedAssignments or H.char.assignments,bank)
end
-- Some changes concern the saved action even when its device, modifier,
-- form or talent loadout is not displayed by the current HUD.
function H.forEachSavedAction(visit)
    local function bankActions(banks)
        for _,records in pairs(banks or {}) do
            for _,record in pairs(records) do
                for n=1,#H.layers do
                    if record[n] then visit(record[n],record,n) end
                    local cells=H.stanceActions(record,n)
                    if cells then
                        for stance,action in pairs(cells) do
                            if action then visit(action,cells,stance) end
                        end
                    end
                end
                if record.underMovement then visit(record.underMovement,record,"underMovement") end
            end
        end
    end
    bankActions(H.char.assignments)
    for _,banks in pairs(H.char.scopes or {}) do bankActions(banks) end
end
-- A spellbook change can update hidden devices and loadouts as well.
-- Leave live, dragged and cached actions intact by replacing the saved cell.
function H.upgradeSavedSpells(resolve,revision)
    if revision==spellEdits then return revision end
    H.forEachSavedAction(function(action,cells,key)
        if action.kind~="spell" or action.pinnedRank then return end
        local upgraded=resolve(action)
        if upgraded.id~=action.id then
            local saved=CopyTable(action)
            saved.id=upgraded.id
            cells[key]=saved
        end
    end)
    return spellEdits
end
function H.mappingPage(id,layer,stance,deviceID)
    local layout=H.layouts[deviceID or H.db.layout]
    local key=(layout.expanded or layout).byID[id]
    if H.fixedInput(key,layout,deviceID) then return 1,0 end
    return layer,stance
end
function H.record(id,deviceID)
    local _,_,records = H.current(deviceID)
    return tableAt(records,id)
end
-- Keep existing Base saves intact. Modifier overrides are sparse and use
-- the same stable form spell IDs, never the current stance bar slot.
function H.stanceActions(record,layer)
    if not record then return end
    if layer==1 then return record.stances end
    return record.layerStances and record.layerStances[layer]
end
function H.writeStance(record,layer,stance,value)
    local cells=H.stanceActions(record,layer)
    if not cells then
        if value==nil then return end
        cells=layer==1 and tableAt(record,"stances") or tableAt(tableAt(record,"layerStances"),layer)
    end
    cells[stance]=value
    if layer~=1 and value==nil and not next(cells) then
        record.layerStances[layer]=nil
        if not next(record.layerStances) then record.layerStances=nil end
    end
end
-- Missing means inherit this exact layer. False means intentionally empty.
function H.savedCellValue(record,layer,stance)
    if not record then return end
    if stance and stance~=0 then
        local cells=H.stanceActions(record,layer)
        return cells and cells[stance]
    end
    return record[layer]
end
function H.cellAction(record,layer,stance)
    if not record then return end
    if record.fixedThumb then return record[1] end
    local saved=H.savedCellValue(record,layer,stance)
    if saved==nil then return record[layer] end
    if saved and saved.kind~="binding" then return saved end
end
-- Moving an inherited ability hides it only here. Moving an override
-- restores the current default for this layer.
function H.vacatedCellValue(record,layer,stance)
    if record and stance and stance~=0 and record[layer]
        and H.savedCellValue(record,layer,stance)==nil then return false end
    return nil
end
local function hasStanceAction(record,layer)
    local cells=H.stanceActions(record,layer)
    if cells then
        for stance,action in pairs(cells) do
            if action and H.stanceNames[stance] then return true end
        end
    end
    return false
end
function H.hasActions(record)
    if record then
        for n=1,#H.layers do
            if record[n] or hasStanceAction(record,n) then return true end
        end
    end
    return false
end
-- Physical inputs are shared across the full keyboard, hand views and presets.
-- Include saved keys that are only visible in another arrangement.
local function inputOwner(inputs, token, except)
    for id, input in pairs(inputs) do
        if id~=except and input==token and (H.keyboardKeyIDs[id] or id:match("^MX?%d+$")) then return id end
    end
end
local function conflictMessage(token, owner)
    return H.F("{1} is already mapped to {2} in ChocolateBars. Rebind or clear that input first.",token, owner)
end

function H.controlInput(layout,configured,id)
    if layout.family=="tartarus" then
        local key=layout.byID[id]
        return key and key.profileInput
    end
    return configured[id]
end
H.diagonalHelp=L("The thumbstick sends two arrow keys together here. This corner lights while you hold both directions.")
function H.keypadInputLabel(key)
    if key.profileInput then return key.profileInput end
    local pieces=H.layouts[H.db.layout].byID
    return pieces[key.pair[1]].profileInput.." + "..pieces[key.pair[2]].profileInput
end

-- Captured inputs are account-wide. Keyboard movement and abilities default
-- to the physical key printed on the cap. An explicitly cleared input is false (click only).
function H.effectiveInputs(layout, configured, records)
    local inputs = layout.family=="tartarus" and {} or CopyTable(configured)
    if layout.family == "keyboard" then
        local keyboard = H.familyLayouts.keyboard
        for _, key in ipairs(keyboard.keys) do
            local id = key.id
            local r=records[id]
            local used=H.nativeBindings[id] or (r and r.move) or H.hasActions(r) or H.hasShortcuts(r)
            if configured[id] == nil and used and not inputOwner(configured, id) then
                inputs[id] = id
            end
        end
    elseif layout.family=="tartarus" then
        for _,key in ipairs(layout.keys) do inputs[key.id]=key.profileInput end
    end
    return inputs
end

local function writeCell(record,layer,action,stance)
    if action and action.kind=="spell" then spellEdits=spellEdits+1 end
    if stance and stance~=0 then
        H.writeStance(record,layer,stance,action)
    else
        if layer==1 then
            record.replacedMovementInput=nil
            if action and H.moves[record.move] and H.moves[record.move].utility then record.move=nil end
        end
        record[layer]=action
    end
    return true
end

-- Validate within this device's mapping bank. A different device can
-- intentionally use the same input, even for a completely different action.
function H.canAssign(layout,inputs,records,id,layer,deviceID,command)
    local key=layout.byID[id]
    if layout.refill and not key then return nil,L("Enable the Tartarus wheel to map this control.") end
    if key and key.pair then return nil,H.diagonalHelp end
    local token=H.controlInput(layout,inputs,id)
    if layout.family=="keyboard" and token==nil then
        local owner=inputOwner(inputs,id)
        if owner then return nil,conflictMessage(id,owner) end
        token=id
    end
    if H.modKeys[token] then return nil,L("This control is reserved for modifiers.") end
    if H.fixedInput(key,layout,deviceID) then layer=1 end
    local move=layer==1 and H.baseMovement(records[id],token)
    if move and not H.canReplaceMovement(key,records[id]) and not H.keyboardMovement(id,command) then
        return nil,H.F("{1} is protected on {2}.",H.moves[move][2], H.layers[layer].name),move
    end
    return true
end
function H.continuousWheel(input,command,id)
    return (input=="MOUSEWHEELUP" or input=="MOUSEWHEELDOWN" or id=="WU" or id=="WD") and command
        and command~="TOGGLEAUTORUN" and command~="TOGGLERUN" and command~="FOLLOWTARGET" and command~="JUMP"
end
function H.map(id,input)
    local layout,inputs,records = H.current()
    if not layout.byID[id] then return nil,L("Unknown control.") end
    if layout.family=="tartarus" then return nil,L("Tartarus inputs follow the ChocolateBars Synapse profile.") end
    if input then
        if input == "BUTTON1" or input == "BUTTON2" then return nil,L("Primary mouse buttons are reserved for interacting with WoW.") end
        if H.continuousWheel(input,H.record(id).move) then return nil,L("Held movement needs a key or button with a release event.") end
        for _,command in pairs(H.record(id).shortcuts or {}) do
            if H.continuousWheel(input,H.moves[command] and command,id) then return nil,L("Held movement needs a key or button with a release event.") end
        end
        if input=="MOUSEWHEELUP" or input=="MOUSEWHEELDOWN" then
            for n=1,#H.layers do
                for _,a in pairs(H.stanceActions(records[id],n) or {}) do
                    if a and a.kind=="binding" and H.moves[a.id] and H.continuousWheel(input,a.id,id) then
                        return nil,L("Held movement needs a key or button with a release event.")
                    end
                end
            end
        end
        local mod = H.modKeys[input]
        if mod and (H.hasActions(records[id]) or H.hasShortcuts(records[id]) or H.record(id).move) then return nil,L("Clear assignments before choosing a modifier input.") end
        if not mod then
            local effective = H.effectiveInputs(layout, inputs, records)
            local owner = inputOwner(effective, input, id)
            if owner then
                local record=records[owner]
                -- A displayed native arrow alone does not constitute a captured input.
                if inputs[owner] or H.hasActions(record) or H.hasShortcuts(record) or (record and record.move) then
                    return nil,conflictMessage(input,owner)
                end
            end
        end
    else
        input = false
    end
    inputs[id] = input
    H.refreshNativeBindings()
    return true
end
function H.put(id,layer,action,stance,deviceID)
    local layout,inputs,records = H.current(deviceID)
    local device=H.familyLayouts[layout.bank or layout.family]
    if not device.byID[id] or not H.layers[layer] then return nil,L("Unknown control or layer.") end
    layer,stance=H.mappingPage(id,layer,stance,deviceID)
    if action then
        local ok, why = H.canAssign(layout,inputs,records,id,layer,deviceID)
        if not ok then return nil, why end
    end
    local scoped=stance and stance~=0
    if scoped and not H.stanceNames[stance] then return nil,L("This stance is no longer available.") end
    if action==false and not scoped then return nil,L("Only a stance can hide an inherited ability.") end
    return writeCell(tableAt(records,id),layer,action,stance)
end
function H.setMovement(id,command)
    local layout,inputs,records=H.current()
    if not layout.byID[id] or (command and not H.moves[command]) then return nil,L("Unknown movement command.") end
    local r = H.record(id)
    if layout.byID[id].pair and command then return nil,H.diagonalHelp end
    local token=H.controlInput(layout,inputs,id)
    if H.continuousWheel(token,command,id) then return nil,L("Held movement needs a key or button with a release event.") end
    if command then
        if (not H.fixedInput(layout.byID[id]) and hasStanceAction(r,1)) or H.modKeys[token] then return nil,L("Clear stance abilities or choose a non-modifier input first.") end
        if r[1] then return nil,L("Clear the ability on Base before assigning movement.") end
    end
    r.replacedMovementInput=nil
    H.writeShortcut(r,1,nil)
    r.move = command
    return true
end
function H.transfer(from,fromLayer,to,toLayer,kind,fromStance,toStance,linked,fromDevice,toDevice)
    local layout,inputs,records=H.current(fromDevice)
    local target,_,dest=H.current(toDevice)
    local bank=layout.bank or layout.family
    if not H.familyLayouts[bank].byID[from] or not H.familyLayouts[target.bank or target.family].byID[to]
        or not H.layers[fromLayer] or not H.layers[toLayer] then
        return nil,L("Unknown source or destination.")
    end
    fromLayer,fromStance=H.mappingPage(from,fromLayer,fromStance,fromDevice)
    toLayer,toStance=H.mappingPage(to,toLayer,toStance,toDevice)
    fromStance,toStance=fromStance or 0,toStance or 0
    if (fromStance~=0 and not H.stanceNames[fromStance]) or (toStance~=0 and not H.stanceNames[toStance]) then
        return nil,L("This stance is no longer available.")
    end
    if records==dest and from == to and fromLayer == toLayer and fromStance==toStance then return true end
    local a=linked or H.cellAction(records[from],fromLayer,fromStance)
    if not a then return nil,L("The source cell is empty.") end
    if kind~="swap" and H.savedCellValue(dest[to],toLayer,toStance) then
        return nil,L("The destination is occupied. Choose Swap or clear it first.")
    end
    if kind == "swap" then
        local ok, why = H.canAssign(layout,inputs,records,from,fromLayer,fromDevice)
        if not ok then return nil, why end
    end
    local replacement=H.vacatedCellValue(records[from],fromLayer,fromStance)
    local ok, why = H.put(to,toLayer,a,toStance,toDevice)
    if not ok then return nil,why end
    if kind ~= "copy" and not linked then return H.put(from,fromLayer,replacement,fromStance,fromDevice) end
    return true
end

-- Plans contain only visible controls on the selected device. Unclaimed keys produce no overrides.
function H.bindingPlan(layout,inputs,records)
    local plan = {}
    for _, k in ipairs(layout.keys) do
        local token,r = inputs[k.id],records[k.id]
        if token and not H.modKeys[token] and r then
            local native=r.native
            local hasActions=H.hasActions(r)
            for n,layer in ipairs(H.layers) do
                local page=r.fixedThumb and 1 or n
                local stances=H.stanceActions(r,page)
                local move=page==1 and (r.move or (not r[1] and not stances and r.utility)) or nil
                local nativeCommand=native and native[n]
                local shortcut=r.shortcuts and r.shortcuts[page]
                local explicit=shortcut~=nil and not r[page] and not stances
                if explicit then move=shortcut or nil
                elseif r.fixedThumb and not move and not r[1] then move=native and native[1] end
                -- Leave empty movement chords to WoW. Ordinary ability keys
                -- still consume their empty layers so Base casts cannot leak through.
                local bindAbility=not move and (r[page] or stances
                    or (hasActions and not r.move and not r.inheritedMove and not nativeCommand))
                if explicit or (move and move~=nativeCommand) or bindAbility or (r.emptyMovement and (page==1 or not nativeCommand)) then
                    plan[#plan+1]={
                        key=layer.prefix:upper()..token,id=k.id,layer=n,move=move,explicit=explicit,action=r[page],
                        baseCommand=stances and ((page==1 and r.inheritedMove) or H.cellBinding(r,page,0)) or nil,
                        temporaryKey=r.fixedThumb and token or nil,temporarySlot=r.temporarySlots and r.temporarySlots[page],
                        stances=stances,
                    }
                end
            end
        end
    end
    return plan
end
-- The editor commits related fields together before H.changed applies secure routes.
function H.setPreference(key,value,subkey)
    local options=H.db
    if subkey then options,key=options[key],subkey end
    if options[key]==value then return false end
    options[key]=value
    H.signal("Devices",key)
    return true
end

function H.changed()
    if InCombatLockdown() then
        H.pending = true
        return L("Saved. Applies when combat ends.")
    end
    local ok,why=H.apply()
    if ok then H.resetArrangeTimeout() end
    return ok and L("Saved.") or (H.F("Unable to apply: {1}",tostring(why)))
end
