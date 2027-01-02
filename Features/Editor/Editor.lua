local _,H=...
local L=H.L
local ui=H.ui
local E={layer=1,tab="global",globalSection="appearance",widgetIndex=1,keys={},notice=""}
H.editor=E
local refresh
local W,HEIGHT=720,499
local pageTop,sidebarWidth,detailWidth=56,208,442

local deviceHelp=L("Each Edit Mode layout saves the device list, enabled states and bar positions. Copies inherit these settings. Selecting a device only changes what you edit.")
local mouseHelp=L("Use mouse buttons 4 to 6 on small mice. For larger mice, assign numpad 1 to 9, 0, minus and plus in order. Change inputs in Key mappings.")
local modifierHelp=L("Off uses Base with every modifier. Turn on to use separate mappings for Shift, Ctrl, Alt and their combinations.")
local proHelp=L("Import the V2 Pro profile in Synapse 4, then check the three side buttons and the thumbstick press.")
local deviceChoices={
    tartarusV2Pro=proHelp,
    tartarus=L("Show the Tartarus refill and thumb controls. The settings header offers the Synapse 4 download for this model. It sends four keyboard rows, arrows on the stick, B and L on the thumb, and F6, F7 and F8 on the wheel."),
    ansi=L("Show the letters, number row and punctuation of your selected keyboard layout. The letter and number mappings are shared with both half-keyboard views."),
    left=L("Show the left half of your selected keyboard layout. The full keyboard uses the same assignments. Keys on the other half drop out of this HUD and its input overrides."),
    right=L("Show the right half of your selected keyboard layout. The full keyboard uses the same assignments. Keys on the other half drop out of this HUD and its input overrides."),
}
local scopeHelp={
    shared=L("Use one set of assignments for this character across specializations and talent loadouts."),
    spec=L("Keep a separate set of assignments for each specialization. A specialization starts with a copy of this character's Shared mappings and remembers subsequent edits."),
    loadout=L("Keep assignments for each saved talent loadout. A new loadout starts with its specialization's mappings. Switching back restores edits made in that loadout."),
    blizzard=L("Follow the talent loadout's Use Shared Action Bars choice. Shared loadouts use the specialization's mappings. A loadout with its own action bars gets its own ChocolateBars assignments."),
}
local transferHelp={
    copy=L("Pick an empty key or one that inherits its layer default, then choose Apply copy."),
    move=L("Pick an empty key or one that inherits its layer default, then choose Apply move. Moving an override restores the default."),
    swap=L("Pick a destination key and layer, then choose Apply swap. The source ability moves there. If you replace a mapped ability, its ability goes on your cursor. Click another key to place it or press Escape to discard it."),
}
local inputHelp=L("Capture the physical key, wheel direction or extra mouse button that WoW receives for this control. The captured input applies across its modifier layers and is shared across characters for this device family.")
local replaceHelp=L("A displaced ability or shortcut goes on your cursor. Click another key to place it or press Escape. WoW keeps your saved shortcuts.")

local function anchor(f,parent,x,y,w,h)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    if w then f:SetSize(w,h) end
end
local function say(msg)
    E.notice=msg or ""
    if E.status then
        E.status:SetText(E.notice)
        E.assigned:SetShown(E.tab=="controls" and E.notice=="")
    end
end
local function editorVisible()
    return E.panel and E.panel:IsVisible()
end
function H.feedback(msg,ok)
    H.debug:Append(msg,ok and "ARRANGE" or "INPUT")
    if editorVisible() then say(msg); refresh(); return end
    if not E.toast then
        E.toast=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
        E.toast:SetSize(360,34); E.toast:SetPoint("TOP",0,-115); E.toast:SetFrameStrata("DIALOG")
        ui.surfaceFrame(E.toast,"deep")
        E.toastText=ui.text(E.toast,8,0,344,34,14,"ink","","CENTER")
    end
    E.toastText:SetText(msg); ui.paint(E.toastText,"SetTextColor",ok and "accent" or "error")
    E.toast:Show()
    E.toastVersion=(E.toastVersion or 0)+1
    local serial=E.toastVersion
    H.defer("Editor","toast",3,function() if serial==E.toastVersion then E.toast:Hide() end end)
end
local function closePopup()
    if E.popup then E.popup:Hide() end
    if E.review then E.review:Hide() end
    if E.picker then E.picker:Hide() end
    if E.profileGuide then E.profileGuide:Hide() end
end
H.closeEditorPopups=closePopup
local function selected(id)
    local key=H.layouts[H.db.layout].byID[id]
    if key and key.mouse and H.fixedInput(key) then
        E.layer=1; E.fingerLayer=nil
    elseif H.fixedInput(key) then
        E.fingerLayer=E.fingerLayer or E.layer
        E.layer=1
    elseif E.fingerLayer then
        E.layer,E.fingerLayer=E.fingerLayer,nil
    end
    E.id=id; say("")
end
local function saved(ok,why)
    say(ok and H.changed() or why); refresh()
end
function H.editorStance()
    if E.fingerLayer or H.fixedInput(H.layouts[H.db.layout].byID[E.id]) then return 0 end
    if E.stance and E.stance~=0 and not H.stanceNames[E.stance] then E.stance=nil end
    return E.stance or H.currentStance()
end
local function drop(tile)
    local id=tile.key.id
    local ok,msg=H.receiveCursor(id,tile.fixedLayer,tile.displayStance)
    if ok then selected(id) end
    say(msg); refresh()
end
local function selectTab(tab)
    if tab~="controls" then E.mappingOrigin=nil end
    if E.page=="thumb" then E.styleLayer=nil end
    if tab=="devices" then E.studio.focus=true end
    closePopup(); E.page=tab=="devices" and "device" or nil; E.tab=tab; E.transfer=nil; say(""); refresh()
end

local function goHome()
    if E.previewArt then H.clearWrapperPeel(E.previewArt) end
    E.widgetIndex=1; E.styleLayer=nil; E.globalSection="appearance"
    selectTab("global")
end

local function flavorControl(row,item)
    local action=row.flavorAction
    if not item.flavorChoice then
        if action then action:Hide() end
        return 0
    end
    if not action then
        action=CreateFrame("Button",nil,row)
        row.flavorAction=action
        action:SetSize(26,26)
        action:SetPoint("RIGHT",-2,0)
        action.glyph=action:CreateFontString(nil,"OVERLAY")
        action.update=ui.flavorAction(action,action.glyph)
    end
    action:SetScript("OnClick",item.flavorAction)
    ui.help(action,action.update(item.flavorChoice))
    action:Show()
    return 28
end

-- The preset window can open before Settings exists. Give each window
-- its own backdrop, menu rows and dismissal behavior.
local function showMenu(state,host,widthLimit,dismiss,button,items,columns,overrideHeading)
    dismiss()
    if not state.popup then
        state.popup=CreateFrame("Button",nil,host); state.popup:SetAllPoints(); state.popup:SetFrameLevel(host:GetFrameLevel()+45)
        state.popup:SetScript("OnClick",dismiss)
        state.menuBox=ui.box(state.popup,0,0,232,40,"deep"); state.menuBox:SetClampedToScreen(true)
        local sheet=ui.image(state.menuBox,"StudioRail.blp",0,0,1,1,"BORDER")
        sheet:ClearAllPoints(); sheet:SetAllPoints(state.menuBox)
        state.menuRows={}
    end
    local box=state.menuBox
    box:ClearAllPoints()
    local groups=button.menuGroups
    columns=groups and #groups or columns or 1
    -- A cascading setting has one full-width parent choice above its explicit values.
    local firstValue=overrideHeading and 2 or 1
    local gridTop=groups and 28 or overrideHeading and 60 or 4
    local rows=groups and groups.rows or math.ceil((#items-firstValue+1)/columns)
    local h=gridTop+rows*27+4
    -- The device tree is scaled inside the shared canvas. Convert its
    -- coordinates before fitting multi-column and bottom-edge menus.
    local ratio=button:GetEffectiveScale()/host:GetEffectiveScale()
    local buttonWidth=button:GetWidth()*ratio
    local width=button.field=="theme" and 280 or button.field=="reroll" and buttonWidth or overrideHeading and math.max(218,buttonWidth) or 218
    local total=width*columns
    box:SetSize(total,h)
    local left,origin=button:GetLeft(),host:GetLeft()
    local dx=0
    if left and origin then
        left=left*ratio-origin
        local align=left+buttonWidth/2>widthLimit/2 and left+buttonWidth-total or left
        dx=math.max(6,math.min(widthLimit-total-6,align))-left
    end
    local buttonBottom,bodyBottom=button:GetBottom(),host:GetBottom()
    local below=buttonBottom and bodyBottom and buttonBottom*ratio-bodyBottom
    if not below or below>=h+3 then
        box:SetPoint("TOPLEFT",button,"BOTTOMLEFT",dx,-3)
    elseif host:GetHeight()-below-button:GetHeight()*ratio>=h+3 then
        box:SetPoint("BOTTOMLEFT",button,"TOPLEFT",dx,3)
    else
        -- Keep taller flavor menus inside Settings when neither side has room.
        box:SetPoint("BOTTOMLEFT",button,"BOTTOMLEFT",dx,4-below)
    end
    if groups then
        state.columnLabels=state.columnLabels or {}
        for i,name in ipairs(groups) do
            local label=state.columnLabels[i]
            if not label then
                label=ui.text(box,0,0,width-18,20,13,"muted"); state.columnLabels[i]=label
            end
            anchor(label,box,(i-1)*width+10,4,width-18,20)
            label:SetText(name)
        end
    end
    if state.columnLabels then
        for i,label in ipairs(state.columnLabels) do label:SetShown(groups~=nil and groups[i]~=nil) end
    end
    if overrideHeading then
        if not state.menuHeading then state.menuHeading=ui.text(box,10,41,300,18,12,"muted") end
        state.menuHeading:SetText(overrideHeading)
    end
    if state.menuHeading then state.menuHeading:SetShown(overrideHeading~=nil) end
    for i,item in ipairs(items) do
        local b=state.menuRows[i]
        if not b then
            b=ui.button(box,4,4+(i-1)*27,210,26,"",function(self) dismiss(); self.pick() end,"row")
            state.menuRows[i]=b
        end
        b.pick=item[2]; b:Tone(item[3]); ui.help(b,nil,item.help); b:Show()
        b:ClearAllPoints()
        local index=i-firstValue
        if index<0 then
            b:SetPoint("TOPLEFT",4,-4)
            b:SetSize(width*columns-8,36)
        else
            b:SetPoint("TOPLEFT",4+math.floor(index/rows)*width,-gridTop-(index%rows)*27)
            b:SetSize(width-8,26)
        end
        local checked=button.field or button==E.devices
        if checked and not b.check then
            b.check=b:CreateTexture(nil,"OVERLAY")
            b.check:SetTexture(ui.media.."StudioTick.blp")
            b.check:SetSize(13,13); b.check:SetPoint("LEFT",7,0)
        end
        if b.check then b.check:SetShown(checked and item[3] or false) end
        local actionWidth=flavorControl(b,item)
        if item.swatch then
            if not b.colorChip then
                b.colorChip=b:CreateTexture(nil,"ARTWORK")
                b.colorChip:SetSize(14,14); b.colorChip:SetPoint("RIGHT",-10,0)
            end
            b.colorChip:SetColorTexture(unpack(item.swatch))
            actionWidth=actionWidth+22
        end
        if b.colorChip then b.colorChip:SetShown(item.swatch~=nil) end
        local swatchWidth=ui.flavorSwatches(b,item.palette,actionWidth)
        local inset=checked and 25 or 6
        b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",inset,0)
        b.caption:SetPoint("BOTTOMRIGHT",-6-swatchWidth-actionWidth,item.detail and 16 or 0)
        b.caption:SetJustifyH("LEFT")
        b:Label(item[1])
        if item.detail then
            if not b.detail then b.detail=ui.text(b,inset,18,260,16,12,"muted") end
            b.detail:SetWidth(b:GetWidth()-inset-10)
            b.detail:SetText(item.detail)
            ui.fitLine(b.detail,12)
        end
        if b.detail then b.detail:SetShown(item.detail~=nil) end
    end
    for i=#items+1,#state.menuRows do state.menuRows[i]:Hide() end
    state.popup:Show(); ui.refreshHelp()
end
local function menu(...)
    showMenu(E,E.body,W,closePopup,...)
end
function H.showPreviewMenu(frame,button,items)
    showMenu(frame,frame,frame:GetWidth(),frame.closeMenu,button,items,2)
end
local function pickDevice(id,operation)
    if id==H.db.layout and operation~="remove" then
        if id=="tartarus" then H.setPreference("tartarusModel","V2") end
        refresh()
        return
    end
    -- Switching between existing devices chooses a destination. Replacing
    -- or removing a device still cancels any pending transfer.
    local pending
    if not operation and E.tab=="controls" and #H.activeDevices()>1 then pending=E.transfer end
    if not H.changeDevice(id,operation) then return end
    E.transfer=pending; E.widgetIndex=1; E.styleLayer=nil
    if E.page then E.page="device"; E.studio.focus=true end
    selected(H.current().keys[1].id)
    saved(true)
end
local function deviceLabel(id)
    return id=="tartarus" and H.tartarusModels.V2 or id=="tartarusPro" and H.tartarusModels.Pro or H.deviceName(H.layouts[id])
end
H.editorDeviceLabel=deviceLabel
local function deviceMenu(b,operation)
    local items,active={},{}
    local list=H.activeDevices()
    for _,id in ipairs(list) do active[id]=true end
    local function add(id)
        if active[id] and (operation=="add" or (operation=="replace" and id~=H.db.layout)) then return end
        local layout=H.layouts[id]
        items[#items+1]={deviceLabel(id),function() pickDevice(id,operation) end,
            id==H.db.layout,help=layout.mouse and mouseHelp or deviceChoices[layout.compact and "tartarus" or id]}
    end
    if not operation and #list>1 then
        for _,id in ipairs(list) do add(id) end
    else
        for _,id in ipairs(H.layoutOrder) do add(id) end
        if operation or H.current().mouse then
            for _,id in ipairs(H.mouseOrder) do add(id) end
        end
    end
    menu(b,items,#items>8 and 2 or 1)
end
local extendedWarning=L("Limited support. Occasional visual issues are possible.")
local function toggleExtended()
    local g=H.db.views[H.db.layout]
    g.extendedKeys=not g.extendedKeys
    H.useKeyboardLayout(H.db.keyboardLayout)
    E.transfer=nil
    saved(true)
end
local function manageDevices(b)
    local layout=H.current()
    local id=H.db.layout
    local g=H.db.views[id]
    local items={}
    local function toggle(label,field,help)
        items[#items+1]={label,function()
            g[field]=not g[field]
            if field=="extras" and not g.extras and E.id:match("^MX") then E.id=layout.keys[1].id end
            selected(E.id)
            saved(true)
        end,g[field],help=help}
    end
    if #H.activeDevices()<#H.layoutOrder+#H.mouseOrder then
        items[#items+1]={L("Add device"),function() deviceMenu(b,"add") end,help=deviceHelp}
    end
    items[#items+1]={L("Change device"),function() deviceMenu(b,"replace") end,help=deviceHelp}
    local extra=H.outerKeyLabel(id)
    if extra then
        items[#items+1]={extra,toggleExtended,g.extendedKeys,help=extendedWarning}
    elseif layout.mouse then
        toggle(L("Follow modifiers"),"follow",modifierHelp)
        toggle(L("Mirror mouse"),"mirror",mouseHelp)
        toggle(L("Wheel and extras"),"extras",L("Adds three wheel slots and two extra buttons. Use Bind input in Key mappings. Camera zoom stays unchanged unless you bind the wheel."))
    elseif layout.refill then
        toggle(L("Thumb follows modifiers"),"thumbFollow",modifierHelp)
    end
    if #H.activeDevices()>1 then
        items[#items+1]={L("Remove device"),function() pickDevice(id,"remove") end,help=L("Remove the selected device from the HUD. Your bars and mappings are kept for later.")}
    end
    menu(b,items)
end
local function layerMenu(b)
    local items={}
    for n,l in ipairs(H.layers) do
        local gesture=n==1 and L("when no modifier is held") or (H.F("while holding {1}",l.name))
        local purpose=L("Select a control on the diagram to edit its assignment on this layer.")
        items[#items+1]={l.name,function() E.layer=n; say(""); refresh() end,n==E.layer,
            help=H.F("This layer is active {1}. {2}",gesture, purpose)}
    end
    menu(b,items)
end
local function stanceMenu(b)
    local function selectStance(id)
        E.stance=id; say(""); refresh()
    end
    local items={{L("Follow current stance"),function() selectStance(nil) end,E.stance==nil,
        help=L("Switch the editor to your current stance whenever you change form.")},
        {H.F("Default {1}",H.layers[E.layer].name),function() selectStance(0) end,E.stance==0,
        help=L("Edit the defaults for this layer. Each stance inherits them until you override a key.")}}
    for _,form in ipairs(H.stances) do
        items[#items+1]={form.name,function() selectStance(form.id) end,E.stance==form.id,
            help=H.F("Edit this layer for {1} without changing form.",form.name)}
    end
    menu(b,items)
end
local transferLabels={
    copy={action=L("Copy assignment"),apply=L("Apply copy"),cancel=L("Cancel copy")},
    move={action=L("Move assignment"),apply=L("Apply move"),cancel=L("Cancel move")},
    swap={action=L("Swap assignment"),apply=L("Apply swap"),cancel=L("Cancel swap")},
}
local function startTransfer(kind)
    local stance=H.editorStance()
    E.transfer=H.transferSource(E.id,E.layer,stance,E.selectedAction,H.cellBinding(E.drop.cellRecord,E.layer,stance))
    if not E.transfer then say(L("The source mapping changed. Start the transfer again.")); return end
    E.transfer.kind=kind
    say(H.F("Select the destination key and layer, then choose {1}.",transferLabels[kind].apply)); refresh()
end
local function clearGroup(kind,stance)
    local layout,inputs,records=H.current()
    local cells={}
    local device=(layout.refill or layout.mouse) and layout or H.familyLayouts[layout.bank or layout.family]
    if kind=="layer" then
        for _,key in ipairs(device.keys) do
            local r=key.fixedThumb==H.layouts[H.db.layout].byID[E.id].fixedThumb and records[key.id]
            if r then cells[#cells+1]=key.id end
        end
    else cells={E.id} end
    local _,msg=H.commitAssignments(cells,function()
        if kind=="layer" then
            for _,key in ipairs(device.keys) do
                local r=key.fixedThumb==H.layouts[H.db.layout].byID[E.id].fixedThumb and records[key.id]
                if r and stance~=0 then
                    H.writeStance(r,E.layer,stance,nil)
                elseif r then H.resetLayer(r,E.layer) end
            end
        else inputs[E.id]=nil; records[E.id]=nil end
        return true
    end)
    say(msg); refresh()
end
local function temporarySlotMenu(button)
    local record=H.record(E.id)
    record.temporarySlots=record.temporarySlots or {}
    local selected=record.temporarySlots[E.layer]
    local function choose(value)
        record.temporarySlots[E.layer]=value
        saved(true)
    end
    local items={{L("Automatic"),function() choose(nil) end,selected==nil,
        help=L("Use the main action-bar slot this shortcut replaced, or the usual unmodified number-row slot. Other keys keep their normal ability.")},
        {L("Keep normal ability"),function() choose(false) end,selected==false,
        help=L("Use the assigned ability on this layer even when a vehicle, possession or override action page is active.")}}
    for slot=1,12 do
        items[#items+1]={H.F("Temporary slot {1}",slot),function() choose(slot) end,selected==slot,
            help=H.F("While a temporary action page is active, use its slot {1} for this control and layer. Leaving the page returns the key to its normal ability.",slot)}
    end
    menu(button,items)
end
local function more(b)
    local items={}
    if E.transfer then items[#items+1]={transferLabels[E.transfer.kind].cancel,function() E.transfer=nil; say(""); refresh() end,
        help=L("Cancel the pending transfer before applying it. Both key assignments stay as they are.")} end
    local record=H.record(E.id)
    local stance=H.editorStance()
    if stance==0 then
        local overridden=(record.shortcuts and record.shortcuts[E.layer]~=nil)
            or (E.layer==1 and (record.move or record.replacedMovementInput))
        for _,routes in pairs(record.contextShortcuts or {}) do
            if routes[E.layer]~=nil then overridden=true end
        end
        if overridden then
            items[#items+1]={L("Restore inherited binding"),function()
                local _,msg=H.restoreInherited(E.id,E.layer); say(msg); refresh()
            end,help=L("Clear this layer's mapping for this key and follow WoW again. Other layers and stance overrides stay intact.")}
        end
        local shortcut=H.shortcutAt(E.id,E.layer)
        if shortcut then
            items[#items+1]={L("Leave empty on this device"),function()
                local _,msg=H.clearShortcut(E.id,E.layer,shortcut); say(msg); refresh()
            end,help=L("Block this shortcut on this device and layer. Your WoW bindings stay saved.")}
        end
    end
    if E.selectedAction and E.selectedAction.kind=="native" then
        if H.slotAssignment(E.selectedAction.id) then
            for _,kind in ipairs({"copy","move","swap"}) do
                items[#items+1]={transferLabels[kind].action,function() startTransfer(kind) end,help=transferHelp[kind]}
            end
        end
    elseif H.cellAction(record,E.layer,stance) then
        items[#items+1]={L("Vehicle / possession slot"),function() temporarySlotMenu(b) end,
            help=L("Choose what this control and layer do on a temporary action page. Pick a numbered vehicle slot, follow the original shortcut, or keep the assigned ability.")}
        if E.selectedAction then
            for _,kind in ipairs({"copy","move","swap"}) do
                items[#items+1]={transferLabels[kind].action,function() startTransfer(kind) end,help=transferHelp[kind]}
            end
        end
        if stance==0 then
            items[#items+1]={E.selectedAction and L("Remove ability") or L("Remove saved ability"),function()
                local _,msg=H.assignAbility(E.id,E.layer,nil,stance); say(msg); refresh()
            end,help=L("Remove the ability from this layer. Any saved WoW shortcut can take over again.")}
        end
    end
    if stance~=0 then
        local override=H.savedCellValue(record,E.layer,stance)
        if override~=nil then
            items[#items+1]={L("Remove stance override"),function()
                local _,msg=H.assignAbility(E.id,E.layer,nil,stance); say(msg); refresh()
            end,help=L("Use this layer’s default for the key again, including future changes.")}
        end
        local resolved=E.drop.cellRecord
        if override~=false and (override or record[E.layer] or H.cellBinding(resolved,E.layer,0)
            or (resolved and resolved.canReplaceMove and H.cellMovement(resolved,E.layer,0))) then
            items[#items+1]={L("Leave empty in this stance"),function()
                local _,msg=H.assignAbility(E.id,E.layer,false,stance); say(msg); refresh()
            end,help=L("Keep this key empty only on the selected layer and stance.")}
        end
    end
    local layout,inputs=H.current()
    local control=E.keyTitle:GetText()
    local scope=E.scope.caption:GetText()
    local function review(label,target,help,apply)
        items[#items+1]={label,function()
            H.confirmMapping(label,target,help,label,apply)
        end,help=help}
    end
    if layout.family~="tartarus" and (inputs[E.id] or (layout.family=="keyboard" and inputs[E.id]==nil)) then
        review(L("Unbind physical input"),control.."  /  "..(inputs[E.id] or E.id),
            L("Disconnect this input across all characters and layers. Abilities stay clickable. To replace a shortcut instead, use Choose Mapping."),function()
                local _,msg=H.commitAssignments({E.id},function() return H.map(E.id,nil) end)
                say(msg); refresh()
            end)
    end
    review(L("Reset this control"),control.."  /  "..scope,
        L("Clear this control on every layer and stance in this scope. Its physical input also resets for all characters."),
        function() clearGroup("control",stance) end)
    local label=E.fingerLayer and L("Clear thumb mappings") or stance~=0 and H.F("Reset stance on {1}",H.layers[E.layer].name) or L("Clear this layer")
    local help=E.fingerLayer and L("Clear all thumb buttons and joystick assignments. Finger keys keep their mappings.")
        or stance~=0 and L("Restore this layer’s defaults for this stance across the device family. Other layers keep their overrides.")
        or L("Clear this layer across the device family, including both halves of a keyboard. Keep stance overrides.")
    review(label,H.layerName(E.layer,stance).."  /  "..scope,help,function() clearGroup("layer",stance) end)
    menu(b,items)
end

local function cancelCapture()
    E.afterCapture=nil
    if E.capture then E.capture.target=nil; E.capture:EnableKeyboard(false); E.capture:Hide() end
end
H.cancelCapture=cancelCapture
local function capture()
    if H.current().family=="tartarus" then return end
    if InCombatLockdown() then say(L("Capture an input after combat.")); return end
    closePopup()
    E.capture.target=H.mappingSelection()
    E.proposal=nil
    E.captureTitle:SetText(L("Press the physical input"))
    E.captureHint:SetText(L("Use a key, wheel direction, or extra mouse button."))
    E.confirmInput:Hide(); E.retry:Hide(); E.capture:Show()
    E.capture:EnableKeyboard(true); E.capture:SetPropagateKeyboardInput(false)
    return true
end
function H.captureForMapping(after)
    if capture() then E.afterCapture=after end
end
local function propose(token)
    if not token or token=="UNKNOWN" then E.captureHint:SetText(L("WoW could not identify that input. Try another.")); return end
    E.proposal=token:upper()
    E.capture:EnableKeyboard(false)
    E.captureTitle:SetText(E.proposal)
    E.captureHint:SetText(H.F("Use this input for {1} across all characters and layers?",ui.controlName(H.layouts[H.db.layout].byID[E.id],H.layouts[H.db.layout].family)))
    E.confirmInput:Show(); E.retry:Show()
end
local function makeCapture()
    local c=CreateFrame("Frame",nil,E.body); E.capture=c
    c:SetAllPoints(); c:SetFrameLevel(E.body:GetFrameLevel()+55); c:EnableMouse(true); c:EnableMouseWheel(true)
    ui.rect(c,0,0,W,HEIGHT,"scrim")
    local card=ui.dialog(c,402,172)
    E.captureTitle=ui.heading(card,18,4,366,39,""); E.captureTitle:SetJustifyH("CENTER")
    E.captureHint=ui.text(card,18,58,366,52,13,"ink","","CENTER")
    ui.button(card,16,121,98,32,L("Cancel"),cancelCapture,"quiet",L("Close input capture and keep the previous physical input. The proposed key takes effect only after you choose Use this input."))
    E.retry=ui.button(card,121,121,108,32,L("Try again"),capture,nil,L("Discard the proposed signal and listen for another key, wheel direction or extra mouse button for this same control."))
    E.confirmInput=ui.button(card,236,121,150,32,L("Use this input"),function()
        H.checkMappingDialogs()
        if not c:IsShown() or InCombatLockdown() then return end
        local ok,why=H.map(E.id,E.proposal)
        if ok then
            local after=E.afterCapture
            cancelCapture(); saved(true)
            if after then after() end
        else E.captureHint:SetText(why) end
    end,"primary",function() return H.F("Bind {1} to this control across its layers. The abilities already assigned to the control will use that input.",(E.proposal or L("the captured input"))) end)
    c:SetScript("OnKeyDown",function(_,key) if not E.proposal then propose(key) end end)
    c:SetScript("OnMouseDown",function(_,key)
        local n=key=="MiddleButton" and 3 or tonumber(key:match("^Button(%d+)$"))
        if n and n>=3 and not E.proposal then propose("BUTTON"..n) end
    end)
    c:SetScript("OnMouseWheel",function(_,n) if n~=0 and not E.proposal then propose(n>0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end end)
    c:Hide()
end

local function reservedHelp(modifier,move,fixed,replaceMove,id,stance)
    if modifier then return H.F("{1} selects modifier layers across the device. Bind a different physical input to assign abilities to this control.",modifier) end
    if move and replaceMove then return L("An ability temporarily overrides this shortcut. WoW keeps your binding.") end
    if move and H.keyboardKeyIDs[id] and stance and stance~=0 then
        return H.F("Switch to {1} to remap movement.",H.F("Default {1}",H.layers[1].name))
    end
    if move and H.keyboardKeyIDs[id] then return H.F("{1} is protected from drops. Drag it to another key or use Choose Mapping to replace it.",move[2]) end
    if move and fixed then return H.F("{1} is protected on the thumb bar with every modifier. Change movement in WoW Keybindings.",move[2]) end
    if move then return H.F("{1} is protected on Base. Select a modifier layer to assign an ability to this key, or change the movement shortcut in WoW Keybindings.",move[2]) end
end
local function keyHelp(key)
    local a,move=key.displayAction,key.displayMove
    local display=a and H.actionLabel(a) or move and move[2] or key.displayBinding and GetBindingName(key.displayBinding) or L("Empty")
    local subtext=H.keySpellSubtext(key)
    if subtext then display=display.." ("..subtext..")" end
    local detail=key.key.pair and H.diagonalHelp or reservedHelp(H.modKeys[key.input],move,H.fixedInput(key.key),key.canReplaceMove,key.key.id,key.displayStance)
    if H.draggableShortcut(key) then
        local help=L("Drag to move this shortcut. Right-click off the bar to leave the key empty.")
        detail=help.." "..(detail or L("An ability temporarily overrides this shortcut. WoW keeps your binding."))
    elseif not detail then
        detail=a and L("Drag to move this ability. If you replace a mapped ability, click another key to place the ability now on your cursor. Right-click off the layer to remove a dragged ability.")
            or L("Select this key to choose a mapping, or drop an ability here from your spellbook or action bar.")
        if key.displayBinding then detail=detail.." "..L("An ability temporarily overrides this shortcut. WoW keeps your binding.") end
    end
    local status=H.keyIndicatorText(key)
    if status then detail=status.."\n\n"..detail end
    return (H.fixedInput(key.key) and (key.key.mouse and L("All layers") or L("Thumb (all layers)")) or H.layerName(key.displayLayer,key.displayStance)).." / "..display.."\n"..(key.key.pair and H.keypadInputLabel(key.key) or key.input or L("Input unbound")).."\n\n"..detail
end
local bareMappingTitleHeight=20
local function makeMappingTitle(deck)
    local title=ui.text(deck,0,0,1,20,15,"hudInk")
    title:SetWordWrap(false)
    return title
end
local function placeMappingTitle(art,title,name)
    local layout,units,paper=art.layout,art.units,art.paperHeader
    local seam=layout.seam or 0
    local x=(seam+(paper and art.tornLeft and 1.05 or .14))*units
    local right=paper and (art.wrappedRight and layout.wrapWidth or seam+layout.dockPitch) or layout.width
    local room=right*units-x-(paper and art.tornRight and units or 5)
    local y=paper and (H.wrapperHeaderHeight-.36)*units or bareMappingTitleHeight/2
    ui.paint(title,"SetTextColor",paper and "wrapperInk" or "hudInk")
    H.fitWrapperTitle(title,name,math.huge,paper)
    local scale=math.min(1,math.max(1,room)/math.max(1,title:GetStringWidth()))
    title:SetScale(scale)
    title:ClearAllPoints(); title:SetPoint("LEFT",art.deck,"TOPLEFT",x/scale,y/scale)
end

local function updateCanvas(layout,inputs,records,stance)
    local wide=layout.artID=="ansi"
    local width,height=wide and 680 or 400,wide and 199 or 322
    anchor(E.canvas,E.controls,0,0,width,height)
    E.canvasArt:SetSize(width,height)
    local fingerLayer=layout.mouse and H.fixedInput(layout.keys[1]) and 1 or E.fingerLayer or E.layer
    local group=H.viewSettings(H.db.layout)
    local barIndex=H.barIndexForLayer(group,fingerLayer)
    local bar=group.widgets[barIndex]
    local fingerStance=E.fingerLayer and (E.stance or H.currentStance()) or stance
    local label=layout.mouse and not group.follow and L("All layers") or H.layerName(fingerLayer,fingerStance)
    if barIndex and #group.widgets>1 then
        local owner=H.widgetName(barIndex)
        label=fingerLayer==1 and fingerStance==0 and owner or (label.." ("..owner..")")
    end
    local mode,side=H.presentation(H.db.layout,bar,fingerLayer)
    local wrapped=mode=="wrapped"
    local deviceHeight=H.deviceHeight(layout,nil,mode)
    local previewWidth=(wrapped and side~="left") and layout.wrapWidth or layout.width
    local headroom=wrapped and H.wrapperHeaderHeight or 0
    local bareHead=wrapped and 0 or bareMappingTitleHeight
    local units=math.min((width-22)/(previewWidth+((layout.family=="tartarus" or layout.mouse) and H.hasChocolateArtwork(mode) and 2*H.samplerCuff or 0)),(height-18-bareHead)/(deviceHeight+headroom))
    E.deck:ClearAllPoints(); E.deck:SetPoint("CENTER",E.canvas,"CENTER",0,-(headroom*units+bareHead)/2)
    E.deck:SetSize(previewWidth*units,deviceHeight*units)
    local keypad=layout.family=="tartarus"
    E.art.thumbNeighbor,E.thumbArt.refillNeighbor=nil,nil
    ui.showDeviceLayer(E.deck,fingerLayer)
    H.deviceArt(E.deck,E.art,layout.refill or layout,units,bar)
    E.thumbDeck:SetShown(keypad)
    if keypad then
        E.thumbDeck:SetPoint("TOPLEFT",E.deck,"TOPLEFT",layout.refill.width*units,0)
        E.thumbDeck:SetSize(layout.thumbBar.width*units,deviceHeight*units)
        ui.showDeviceLayer(E.thumbDeck,group.thumbFollow and fingerLayer or 0)
        H.deviceArt(E.thumbDeck,E.thumbArt,layout.thumbBar,units,H.viewSettings(H.db.layout).thumb)
        E.art.thumbNeighbor,E.thumbArt.refillNeighbor=E.thumbArt,E.art
        H.setBarJoins(E.art,false,true); H.setBarJoins(E.thumbArt,true,false)
        H.updateJoinedWrapper(E.art); H.updateJoinedWrapper(E.thumbArt)
        placeMappingTitle(E.thumbArt,E.mappingThumbTitle,L("Thumb bar"))
    end
    placeMappingTitle(E.art,E.mappingTitle,label)
    for i,k in ipairs(layout.keys) do
        local deck,pool=E.deck,E.fingerKeys
        local slot=i
        if k.fixedThumb then
            slot=i-#layout.refill.keys
            deck,pool,k=E.thumbDeck,E.thumbKeys,layout.thumbBar.keys[slot]
        end
        local b=pool[slot]
        if not b then
            b=H.makeTile(deck,false); pool[slot]=b
            b.editingGrid=true
            b:SetScript("OnClick",function(self)
                if H.dropAbilityOn(self) then return end
                if H.hasDropPayload() then drop(self) else selected(self.key.id); refresh() end
            end)
            H.registerDragTarget(b,b)
            b:SetScript("OnReceiveDrag",function(self)
                if not H.dropAbilityOn(self) and H.hasDropPayload() then drop(self) end
            end)
            ui.help(b,function(key) return ui.controlName(key.key,H.layouts[H.db.layout].family) end,keyHelp)
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnDragStart",H.startAbilityDrag)
            b:SetScript("OnDragStop",H.finishAbilityDrag)
        end
        E.keys[i]=b
        local page,form=H.mappingPage(k.id,fingerLayer,fingerStance)
        b.input=inputs[k.id]; b.displayLayer=page
        H.placeTile(b,deck,k,units,page,deck==E.thumbDeck and E.thumbArt.artworkMode or E.art.artworkMode)
        local r=records[k.id]
        b.displayStance=form
        H.paintCell(b,r,H.displayCellAction(r,page,form),k.id==E.id,false,true)
    end
    local fingerCount=keypad and #layout.refill.keys or #layout.keys
    for i=keypad and #layout.thumbBar.keys+1 or 1,#E.thumbKeys do E.thumbKeys[i]:Hide() end
    for i=fingerCount+1,#E.fingerKeys do E.fingerKeys[i]:Hide() end
    for i=#layout.keys+1,#E.keys do E.keys[i]=nil end
    -- Keep the full keyboard legible. The inspector moves underneath it,
    -- while shorter devices use the height for a larger interactive preview.
    if wide then
        anchor(E.inspector,E.controls,0,211,680,111)
        anchor(E.keyTitle,E.inspector,16,6,182,28)
        anchor(E.more,E.inspector,211,7,92,26)
        anchor(E.drop,E.inspector,16,39,287,59)
        anchor(E.mappingHint,E.inspector,316,6,171,40)
        anchor(E.choose,E.inspector,316,50,171,35)
        anchor(E.inputInfo,E.inspector,500,20,164,22)
        anchor(E.mapping,E.inspector,500,50,164,35)
    else
        anchor(E.inspector,E.controls,414,0,266,322)
        anchor(E.keyTitle,E.inspector,16,13,141,32)
        anchor(E.more,E.inspector,164,15,86,28)
        anchor(E.drop,E.inspector,16,58,234,76)
        anchor(E.choose,E.inspector,16,147,234,35)
        anchor(E.mappingHint,E.inspector,16,185,234,36)
        anchor(E.inputInfo,E.inspector,16,225,234,21)
        anchor(E.mapping,E.inspector,16,249,234,34)
    end
    E.inputLabel:SetWidth(E.inputInfo:GetWidth())
    local size=wide and 34 or 40
    local dx=24+size
    local room=E.drop:GetWidth()-dx-10
    anchor(E.dropIcon,E.drop,12,(E.drop:GetHeight()-size)/2,size,size)
    anchor(E.dropName,E.drop,dx,wide and 6 or 8,room,wide and 23 or 30)
    anchor(E.dropHint,E.drop,dx,wide and 29 or 39,room,wide and 23 or 29)
end

local function controlBounds(parent)
    return 16,parent:GetWidth()-32
end
local function toggleRow(parent,y,title,fn,help)
    local x,width=controlBounds(parent)
    local button=ui.button(parent,x,y,width,30,"",fn,"quiet")
    ui.fitLine(ui.text(button,0,0,width-48,30,14,"ink",title),14)
    return ui.help(button,title,help)
end
local function slider(f,y,title,min,max,step,get,set,help,options)
    local preview=options and options.preview
    local minimum=options and options.minimum
    local x,width=controlBounds(f)
    local readout=75
    local compact=f.cueEdge or options and options.compact
    local size=compact and 12 or 14
    local label=ui.text(f,x,y,width-readout-8,21,size,compact and "muted" or "ink",title)
    if compact then ui.fitLine(label,size) end
    local value=ui.text(f,x+width-readout,y,readout,21,13,"accent","","RIGHT")
    local s=CreateFrame("Slider",nil,f)
    s:SetPoint("TOPLEFT",x,-y-(compact and 19 or 25)); s:SetSize(width,17); s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(min,max); s:SetValueStep(step); s:SetObeyStepOnDrag(true)
    ui.rect(s,0,7,width,2,"line"):SetAlpha(.65)
    local fill=ui.rect(s,0,7,1,2,"accent","BORDER")
    local thumb=s:CreateTexture(nil,"ARTWORK")
    thumb:SetSize(14,17); thumb:SetTexture(ui.media.."StudioGold.blp"); s:SetThumbTexture(thumb)
    local function paint(v)
        local progress=math.max(0,math.min(1,(v-min)/(max-min)))
        fill:SetWidth(7+(width-14)*progress)
        value:SetText(options and options.format and options.format(v) or ("%d%%"):format(math.floor(v*100+.5)))
    end
    -- Keep the whole track on the same scale as the neighboring sliders,
    -- but stop both the thumb and the saved value at the allowed minimum.
    local correcting=false
    s:SetScript("OnValueChanged",function(_,v)
        if correcting then return end
        if minimum and v<minimum then
            correcting=true
            v=minimum
            s:SetValue(v)
            correcting=false
            if v==get() then paint(v); return end
        end
        paint(v)
        if not E.syncSliders and s:IsEnabled() then set(v) end
    end)
    if preview then
        s:HookScript("OnMouseUp",function(self,button)
            if button=="LeftButton" and self:IsEnabled() then preview() end
        end)
    end
    ui.help(s,title,help)
    ui.helpLabel(label,s); ui.helpLabel(value,s)
    return function(enabled)
        if enabled~=nil then
            s:SetEnabled(enabled)
            local alpha=enabled and 1 or .35
            s:SetAlpha(alpha); label:SetAlpha(alpha); value:SetAlpha(alpha)
        end
        E.syncSliders=true
        local v=get()
        s:SetValue(v); paint(v)
        E.syncSliders=false
    end,s
end
local function scopeMenu(button)
    local rows={}
    for _,id in ipairs({"shared","spec","loadout","blizzard"}) do
        rows[#rows+1]={H.scopeNames[id],function() H.char.mappingScope=id; saved(true) end,
            (H.char.mappingScope or "shared")==id,help=scopeHelp[id]}
    end
    menu(button,rows)
end
local cueLabels={
    matte={L("Matte finish"),L("Soften the color and shine of inactive chocolate, wrapper paper and individual keycaps. Spell icons, cooldown numbers and combat indicators keep their colors. Bars regain their finish while a wrapper peels.")},
    foil={L("Foil tab"),L("Point out the active bar with a folded foil tab. It hooks over the top wrapper even with the title hidden. On a bare bar it sits beside the visible title or points at the first key when the title is hidden. Hold or release a modifier to slide it along a snapped row. On separate bars it moves immediately. It also works with artwork off.")},
    print={L("Printed mark"),L("Print a solid diamond and underline beside the active layer name. Other visible bars have a hollow diamond. The shape works with every flavor and on bare title bars.")},
    glow={L("Bar glow"),L("A steady glow in the active bar's foil color slides between snapped bars. It also works with artwork off.")},
    outline={L("Bar outline"),L("Outline the active keys in the bar's foil color. The line sits below the title and wrapper and slides between snapped bars. It stays visible even with titles and artwork off.")},
    fade={L("Opacity fade"),L("Fade the keys on inactive bars. On snapped bars, the fade slides with the active layer. The title, wrapper and chocolate base keep their usual opacity.")},
}
local nativeBarChoices={
    {"show",L("Show all bars"),L("Use the action bars enabled in WoW's settings.")},
    {"main",L("Hide main bar"),L("Hide Action Bar 1. Extra action bars follow your WoW settings.")},
    {"all",L("Hide all bars"),L("Hide Blizzard action bars 1 through 8.")},
}
local arrangeChoices={
    {"both",L("Bars and abilities"),L("Drag empty space to move the group, an attached bar's title to separate it, or a gold corner to resize.")},
    {"abilities",L("Abilities only"),L("Bar positions and sizes are locked. Use WoW Edit Mode to change them.")},
}
local appearanceChoices={
    {"left",L("Left wrapped"),L("Keep the printed wrapper on the left end of each bar or snapped row.")},
    {"right",L("Right wrapped"),L("Keep the printed wrapper on the right end of each bar or snapped row.")},
    {"both",L("Both ends wrapped"),L("Keep paper on both outer ends of each bar or snapped row, joined by thin folds. The center peels open to reveal the keys.")},
    {"unwrapped",L("Unwrapped"),L("Keep the chocolate bar and its themed keycaps. The wrapper and foil roll come away.")},
    {"keycaps",L("Keycaps only"),L("Show each flavor's molded keycaps on a transparent bar. The chocolate between the caps breaks away with the wrapper.")},
    {"outlined",L("Outlined slots"),L("Trace the flavor's key shape around every slot. Empty slots stay transparent and keep their keybinding label.")},
    {"actions",L("Actions only"),L("Show mapped abilities and shortcuts on a transparent bar. Empty keys appear while arranging or carrying an ability.")},
}
local function selectedArtwork()
    return H.artworkValue()
end
local function selectArtwork(choice)
    H.setArtwork(nil,nil,choice)
end
local titleBarChoices={
    {"always",L("Always show"),L("Keep the layer title and the flavor, settings and Arrange buttons visible on each bar or snapped group.")},
    {"hover",L("Show on hover"),L("Reveal the title when your pointer is over the bar. Hover over any part of a snapped group to reach its shared buttons.")},
    {"hidden",L("Hide always"),L("Hide titles during play. Type /chocolatebars arrange to show them while editing.")},
}
local function modeRow(parent,y,label,choices,get,set,help)
    local title=ui.text(parent,16,y,178,30,14,"ink",label)
    local button=ui.button(parent,202,y,parent:GetWidth()-218,30,"",function(self)
        local rows={}
        for _,choice in ipairs(choices) do
            rows[#rows+1]={choice[2],function() set(choice[1]); saved(true) end,get()==choice[1],help=choice[3]}
        end
        menu(self,rows)
    end,"dropdown",help)
    ui.fitLine(title,14)
    ui.helpLabel(title,button)
    function button:RefreshLabel()
        local value=get()
        for _,choice in ipairs(choices) do
            if choice[1]==value then self:Label(choice[2]); return end
        end
    end
    return button,title
end
local moreAddonsHelp=H.LibChev.PortfolioHint(H.locale)
local function buildGlobal()
    E.globalPages={}; E.sectionButtons={}
    local sections={
        {"appearance",L("Appearance"),L("Choose the default flavor and artwork for your bars, adjust visibility and activity cues, and set animation and sound preferences.")},
        {"buttons",L("Button appearance"),H.buttonAppearanceHelp},
        {"cues",L("Layer activity"),L("Choose how active and inactive layers look when you have multiple bars.")},
        {"actions",L("Action bars"),L("Control ChocolateBars, Blizzard action bars and spell rank upgrades.")},
        {"effects",L("Animation and sound"),L("Adjust wrapper peels, sounds and their volumes.")},
        {"moreAddons",L("More Addons by Chev"),moreAddonsHelp},
    }
    local top,step,height=66,26,24
    for i,section in ipairs(sections) do
        local id,title=section[1],section[2]
        local button=ui.button(E.global,16,top+(i-1)*step,sidebarWidth,height,title,function()
            closePopup()
            if id=="moreAddons" then H.openMoreAddons(); return end
            E.globalSection=id; refresh()
        end,"section",section[3])
        E.sectionButtons[id]=button
        if id~="moreAddons" then
            local page=CreateFrame("Frame",nil,E.global); anchor(page,E.global,244,0,474,400)
            E.globalPages[id]=page
            ui.heading(page,16,2,detailWidth,31,title)
            ui.rect(page,16,40,detailWidth,1,"line"):SetAlpha(.32)
        end
    end
    E.buttonOptions=H.buildButtonOptions(E.globalPages.buttons,16,50,detailWidth,false,slider,menu)
    E.troubleshoot=ui.button(E.global,16,top+#sections*step,sidebarWidth,height,L("Troubleshoot"),function()
        closePopup(); H.openDiagnosticWizard()
    end,"section",L("Check your setup and prepare an anonymous report. Nothing is sent automatically."))
    E.globalStyle=CreateFrame("Frame",nil,E.global); anchor(E.globalStyle,E.global,16,252,sidebarWidth,136)
    local art,effects,general,cues=E.globalPages.appearance,E.globalPages.effects,E.globalPages.actions,E.globalPages.cues
    E.patchNotes=ui.button(E.body,578,466,126,26,L("Patch notes"),function() H.openReleaseNotes() end,"quiet",
        L("Read the latest ChocolateBars update, browse earlier releases and choose whether major or minor updates open at login."))
    E.enabled=toggleRow(general,55,L("ChocolateBars HUD"),function() H.setPreference("enabled",not H.db.enabled); saved(true) end,
        L("Enable ChocolateBars and its input overrides. Turning it off restores Blizzard bar visibility and keeps your saved mappings."))
    E.nativeBars=modeRow(general,103,L("Blizzard action bars"),nativeBarChoices,
        function() return H.db.enabled and H.db.blizzardBarMode or "show" end,
        function(mode) H.setPreference("blizzardBarMode",mode) end,
        L("Choose which Blizzard action bars appear alongside ChocolateBars. Hide main bar keeps your extra bars available. Vehicle and possession controls stay available in every mode. Disabling ChocolateBars restores WoW's visibility settings."))
    E.arrangeMode=modeRow(general,151,L("Arrange mode"),arrangeChoices,
        function() return H.db.arrangeMode end,
        function(mode) H.setPreference("arrangeMode",mode) end,
        L("Choose what the padlock unlocks. Both modes let you drag abilities. Choose Abilities only to keep your bars in place."))
    E.rankUpgrade=toggleRow(general,199,L("Auto-upgrade spell ranks"),function()
        H.setPreference("autoUpgradeRanks",not H.db.autoUpgradeRanks); saved(true)
    end,L("Save the highest learned rank on unpinned keys across layers, stances and loadouts. Turning this off keeps previous upgrades. If WoW retires a rank, the key still casts the highest one you know."))
    E.rankBadges=toggleRow(general,247,L("Show spell rank badges"),function()
        H.setPreference("showRankBadges",not H.db.showRankBadges)
        ui.toggle(E.rankBadges,H.db.showRankBadges,true)
    end,L("Show the rank on spells with multiple learned ranks. Hiding badges keeps rank tooltips, scrolling and the right-click menu."))
    E.startupTips=toggleRow(general,295,L("Startup tips"),function()
        H.setPreference("showStartupTips",not H.db.showStartupTips)
        ui.toggle(E.startupTips,H.db.showStartupTips,true)
    end,L("Show a tip in chat when you log in. You can always type /chocolatebars tip for another."))
    E.nextTip=ui.button(general,16,343,detailWidth,30,L("Show another tip"),function() H:ShowHint() end,"quiet",
        L("Print another ChocolateBars tip in your chat window. Only you can see it."))
    E.rerolls=H.buildRerollOptions(art,menu,slider)
    E.appearanceOptions=CreateFrame("Frame",nil,art)
    E.appearanceOptions:SetSize(art:GetWidth(),336)
    art=E.appearanceOptions
    E.bg=modeRow(art,102,L("Bar artwork"),appearanceChoices,selectedArtwork,selectArtwork,
        L("Devices inherit this artwork unless you choose a different style on a device, bar or layer."))
    E.bg.field="artwork"
    E.bg.menuGroups={L("Chocolate bar"),L("Minimal styles"),rows=4}
    E.keyboardLayout,E.keyboardLayoutTitle=modeRow(art,258,L("Keyboard layout"),
        {{"QWERTY","QWERTY"},{"AZERTY","AZERTY"},{"QWERTZ","QWERTZ"},{"Dvorak","Dvorak"},{"Colemak","Colemak"}},
        function() return H.db.keyboardLayout end,
        function(preset)
            H.setPreference("keyboardLayout",H.useKeyboardLayout(preset))
            E.transfer=nil
        end,
        L("Choose the letter arrangement for the full keyboard and both keyboard halves. Your spells stay on their assigned keys. The Tartarus uses its Synapse profile."))
    E.titleBars=modeRow(art,149,L("Title bars"),titleBarChoices,function() return H.db.titleBars end,
        function(mode) H.setPreference("titleBars",mode) end,
        L("Choose when to show titles and buttons. Wrapped bars keep their paper. Arrange always shows titles."))
    E.hudOpacitySlider=slider(art,202,L("Global HUD opacity"),0,1,.01,function() return H.db.hudOpacity end,H.setHUDOpacity,
        L("Adjust all bars on this account. At 50%, a bar set to 80% appears at 40%. At 0%, clicks and keybindings still work. Global opacity applies from the first frame, even during unwrapping."))
    ui.text(art,16,306,178,30,14,"ink",L("Style presets"))
    E.presets=ui.button(art,202,306,256,30,"",function()
        closePopup()
        H.openStylePresets()
    end,"quiet",L("Compare styles and apply a preset to your global appearance."))
    E.inactiveCues={}
    local cueY=46
    for _,id in ipairs(H.inactiveCueOrder) do
        local option=cueLabels[id]
        local column=id=="foil" and 1 or id=="print" and 2 or nil
        -- One panel per switch. The two cues without sliders share a row.
        local width=column and (detailWidth-6)/2 or detailWidth
        local height=column and 32 or 73
        local panel=CreateFrame("Frame",nil,cues)
        panel:SetPoint("TOPLEFT",column==2 and 16+width+6 or 16,-cueY)
        panel:SetSize(width,height)
        ui.rect(panel,0,0,width,height,"deep"):SetAlpha(.64)
        ui.rect(panel,2,0,width-2,1,"line","BORDER"):SetAlpha(.42)
        panel.cueEdge=ui.rect(panel,0,0,2,height,"accent","BORDER")
        E.inactiveCues[id]=toggleRow(panel,1,option[1],function()
            H.setPreference("inactiveCues",not H.db.inactiveCues[id],id)
            H.refreshInactiveCues(); refresh()
        end,H.F("{1} Applies when two or more HUD bars are visible.",option[2]))
        if column~=1 then cueY=cueY+height+6 end
        if id=="fade" then
            E.inactiveSlider=slider(panel,31,L("Inactive key opacity"),0,1,.01,function() return H.db.inactive end,
                function(v) H.setPreference("inactive",v); H.refreshInactiveCues() end,
                L("At 100%, inactive keys stay as visible as active keys. Lower the value to fade their icons, labels and cooldowns. Your setting is saved when you turn fading off."),{minimum=H.minInactiveOpacity})
        elseif id=="matte" then
            E.matteSlider=slider(panel,31,L("Matte intensity"),0,1,.01,function() return H.db.matteIntensity end,
                function(v) H.setPreference("matteIntensity",v); H.refreshInactiveCues() end,
                L("Choose how much color and shine inactive chocolate and wrapper paper lose. At 0% they keep their original finish. At 100% they look fully desaturated. Spell icons and cooldowns keep their colors. Turning off Matte finish remembers this value."))
        elseif id=="outline" then
            E.outlineSlider=slider(panel,31,L("Outline strength"),0,1,.01,function() return H.db.outlineStrength end,
                function(v) H.setPreference("outlineStrength",v); H.refreshBarLighting() end,
                L("Adjust how visible the active bar's outline is without changing the glow."))
        elseif id=="glow" then
            E.glowSlider=slider(panel,31,L("Glow intensity"),0,1,.01,function() return H.db.glowIntensity end,
                function(v) H.setPreference("glowIntensity",v); H.refreshBarLighting() end,
                L("Adjust the brightness of the active bar's glow. The outline stays the same."))
        end
    end

    E.peelToggle=toggleRow(effects,55,L("Animate wrapper peels"),function()
        H.setWrapperAnimations(not H.db.wrapperAnimations); refresh()
    end,L("Hold the printed cover briefly, then peel it open on login or when its flavor or wrapper changes outside combat. Unwrapped sheds the sleeve. In Keycaps only the backing also breaks away. In Outlined slots and Actions only the chocolate caps go with it. All bars return to their usual opacity after the animation. Turn this off to show the keys immediately."))
    E.biteToggle=toggleRow(effects,97,L("Take a bite"),function()
        H.finishWrapperPeels()
        H.setPreference("bites",not H.db.bites)
        if not H.db.bites then H.stopBarSound("crunch") end
        saved(true)
    end,L("Take one bite from exposed chocolate after unwrapping. Turn this off to keep the edges intact and silence the crunch."))
    E.soundsToggle=toggleRow(effects,139,L("Play bar sounds"),function()
        H.setBarSounds(not H.db.soundEffects); refresh()
    end,L("Play bar sounds through WoW's Sound Effects channel. Turning this off keeps your volume settings."))
    E.tearSlider=slider(effects,191,L("Tear and unbox volume"),0,1,.05,H.tearSliderValue,
        function(v) H.setBarVolume("tear",v) end,
        L("Release to hear a box open for a mouse or a paper tear for a keyboard or keypad. Zero silences both."),
        {preview=function() H.playBarSound(H.current().mouse and "unbox" or "tear") end})
    E.breakSlider=slider(effects,255,L("Break and snap volume"),0,1,.05,function() return H.db.breakVolume end,
        function(v) H.setBarVolume("fracture",v) end,
        L("Set the volume for snapping bars together, breaking them apart, and snapping the spare chocolate off an unwrapped bar. Release the slider to hear the break. Zero silences both sounds. Enable bar sounds to use this control."),
        {preview=function() H.playBarSound("fracture") end})
    E.crunchSlider=slider(effects,319,L("Crunch volume"),0,1,.05,function() return H.db.crunchVolume end,
        function(v) H.setBarVolume("crunch",v) end,
        L("Set the volume of the bite after the wrapper comes off. Release to hear it. Zero mutes just the bite."),
        {preview=function() H.playBarSound("crunch",ui.paletteFor(E.previewDeck).artwork) end})
end

local pageSize=4
local function selectedWidget()
    local group=H.viewSettings(H.db.layout)
    if H.current().mouse and not group.follow then E.widgetIndex=1; E.styleLayer=nil end
    E.widgetIndex=math.min(math.max(E.widgetIndex or 1,1),#group.widgets)
    return group.widgets[E.widgetIndex],group
end
local function chooseBar(index,layer,page)
    E.widgetIndex=index
    E.styleLayer=layer
    E.barPage=page or "style"
    closePopup(); say(""); refresh()
end
local function styleContext()
    local id=H.db.layout
    if E.page=="device" or E.page=="buttons" then return nil,nil,id end
    if E.page=="thumb" then
        local g=H.db.views[id]
        if not g.thumbFollow then E.styleLayer=nil end
        return g.thumb,E.styleLayer
    end
    if E.tab=="global" then return nil,nil end
    local w,g=selectedWidget()
    if E.styleLayer and not H.ownsLayer(g,w,E.styleLayer) then E.styleLayer=nil end
    return w,E.styleLayer
end
local function artworkName(choice)
    for _,entry in ipairs(appearanceChoices) do if entry[1]==choice then return entry[2] end end
end
-- Always offer the immediate parent, even when its current value comes
-- from higher up the tree. A matching explicit choice stays pinned.
local function styleInfo(art)
    local bar,layer,id=styleContext()
    local read=art and H.artworkValue or H.flavorValue
    local name=art and artworkName or ui.flavorName
    local current,source=read(bar,layer,id)
    local scope=layer and "layer" or bar and "bar" or id and "device" or "defaults"
    local info={value=current,name=name(current),scope=scope,pinned=source==scope}
    if scope=="defaults" then
        info.status=L("Global default")
        info.help=art and E.bg.helpText or L("Choose the shared flavor for every bar and layer that inherits it.")
        return info
    end
    local device=deviceLabel(H.db.layout)
    local widget=E.page=="thumb" and L("Thumb bar") or H.widgetName(E.widgetIndex)
    info.parent=layer and widget or bar and device or L("Global")
    local inherited=read(layer and bar or nil,nil,bar and H.db.layout or nil)
    info.detail=name(inherited)
    info.heading=layer and L("Override for this layer") or bar and L("Override for this bar") or L("Override for this device")
    if info.pinned then
        info.status=layer and L("Overridden on this layer") or bar and L("Overridden on this bar") or L("Overridden on this device")
    else
        info.status=id and L("Inherited from Global") or H.F("Inherited from {1}{2}",info.parent,"")
    end
    local owner=source=="defaults" and L("Global") or source=="device" and device or source=="bar" and widget or H.F("{1} layer",H.layers[layer].name)
    info.help=H.F("{1} comes from {2}. Select Inherit from {3} to follow changes there. Choosing a specific value keeps it here, even if it matches the parent today.",info.name,owner,info.parent)
    return info
end
local function styleMenu(button)
    local art=button.field=="artwork"
    local info=styleInfo(art)
    local bar,layer,id=styleContext()
    local rows={}
    local function add(label,value,chosen,help,palette)
        local function pick()
            if art then H.setArtwork(bar,layer,value,id); saved(true)
            else H.setFlavor(bar,layer,value,id); refresh() end
        end
        rows[#rows+1]={label,pick,chosen,help=help,palette=palette}
    end
    if info.parent then
        local parent=info.parent
        local palette
        if not art then palette=ui.flavorPalette(H.flavorValue(layer and bar or nil,nil,bar and H.db.layout or nil)) end
        add(H.F("Inherit from {1}",parent),nil,not info.pinned,H.F("Follow {1} automatically, including future changes.",parent),palette)
        rows[1].detail=info.detail
    end
    if art then
        for _,entry in ipairs(appearanceChoices) do
            add(entry[2],entry[1],info.pinned and info.value==entry[1],entry[3])
        end
    else
        for _,choice in ipairs(ui.flavorChoices) do
            local palette=info.value==choice.id and ui.flavorPalette(info.value) or ui.themes[choice.id]
            add(choice.name,choice.id,info.pinned and info.value==choice.id,choice.description,palette)
            rows[#rows].flavorChoice=choice
            rows[#rows].flavorAction=function()
                if ui.themes[choice.id] then H.toggleFlavorFavorite(choice.id)
                else H.rerollFlavor(choice.id,bar,layer,id) end
                styleMenu(button)
            end
        end
    end
    menu(button,rows,#rows>10 and 2 or 1,info.heading)
end
local function styleTargetMenu(button)
    local w,g=selectedWidget()
    local rows={{L("Whole bar"),function() chooseBar(E.widgetIndex) end,not E.styleLayer,
        help=L("Choose the flavor for this bar and every layer that inherits it.")}}
    for n,l in ipairs(H.layers) do
        if (not H.current().mouse or g.follow) and H.ownsLayer(g,w,n) then
            rows[#rows+1]={H.F("{1} layer",l.name),function() chooseBar(E.widgetIndex,n) end,E.styleLayer==n,
                help=H.F("Choose a flavor for {1}. Its override follows the layer when you move it.",l.name)}
        end
    end
    menu(button,rows)
end
local function ownerMenu(button,page)
    local _,g=selectedWidget()
    local layer=E.styleLayer
    local limit=10
    page=page or math.floor((E.widgetIndex-1)/limit)
    local first=page*limit+1
    local rows={}
    if page>0 then
        rows[#rows+1]={L("Previous bars"),function() ownerMenu(button,page-1) end,false,help=L("Show the preceding ten bars for this device.")}
    end
    for i=first,math.min(#g.widgets,first+limit-1) do
        local w=g.widgets[i]
        rows[#rows+1]={H.widgetName(i),function()
            local message
            if not H.ownsLayer(g,w,layer) then H.toggleWidgetLayer(g,w,layer); message=H.changed() end
            chooseBar(i,layer); say(message)
        end,H.ownsLayer(g,w,layer),help=H.F("Show this layer on {1}. Its mappings and explicit appearance choices follow it.",H.widgetName(i))}
    end
    if first+limit<=#g.widgets then
        rows[#rows+1]={L("More bars"),function() ownerMenu(button,page+1) end,false,help=L("Show the next ten bars for this device.")}
    end
    menu(button,rows)
end
local function previewTitles(over)
    local mode=H.db.titleBars
    local shown=mode=="always" or (mode=="hover" and over)
    H.setBarTitleVisible(E.previewArt,shown)
    H.setBarTitleVisible(E.previewThumb,shown)
end
local function buildStyle(d)
    E.stylePane=CreateFrame("Frame",nil,d); anchor(E.stylePane,d,0,78,470,318)
    local pane=E.stylePane
    E.previewBox=ui.box(pane,14,0,442,104,"panel")
    local stage=ui.image(E.previewBox,"StudioStage.blp",0,0,442,104,"BORDER")
    stage:ClearAllPoints(); stage:SetAllPoints(E.previewBox)
    ui.smoothTexture(stage)
    E.previewBox:SetClipsChildren(true); E.previewBox:SetMouseMotionEnabled(true)
    E.previewBox:SetScript("OnEnter",function() previewTitles(true) end)
    E.previewBox:SetScript("OnLeave",function() previewTitles(false) end)
    E.previewDeck=CreateFrame("Frame",nil,E.previewBox); ui.registerDevice(E.previewDeck)
    E.previewArt=H.makeDeviceArt(E.previewDeck,true); E.previewKeys={}
    E.previewThumbDeck=CreateFrame("Frame",nil,E.previewDeck); ui.registerDevice(E.previewThumbDeck)
    E.previewThumb=H.makeDeviceArt(E.previewThumbDeck,true); E.previewThumbKeys={}
    E.previewThumbTitle=ui.text(E.previewThumb.titleGroup,0,0,92,20,14,"wrapperInk",L("Thumb bar"))
    E.previewArt.root=E.previewDeck
    E.previewArt.isSettingsPreview=true
    local replay=ui.button(E.previewBox,0,0,24,24,"",function()
        if InCombatLockdown() then say(L("Wrapper previews are available after combat.")); return end
        say("")
        H.replayBarPreview(E.previewArt)
    end,"quiet")
    E.previewReplay=replay
    replay:ClearAllPoints(); replay:SetPoint("BOTTOMRIGHT",E.previewBox,"BOTTOMRIGHT",-4,4)
    local arrow=replay:CreateTexture(nil,"ARTWORK")
    arrow:SetSize(22,22); arrow:SetPoint("CENTER")
    H.showBindingIcon(arrow,"RELOADUI","ink")
    ui.help(replay,L("Replay wrapper animation"),function()
        local target=E.tab=="global" and L("the preview and every visible HUD bar") or L("the preview, the selected HUD bar and any snapped neighbors that share its cover")
        return H.F("Replay the wrapper on {1}. Works outside combat, even with automatic peels turned off. Uses your bar sound settings.",target)
    end)
    E.previewDeck:HookScript("OnHide",function() H.clearWrapperPeel(E.previewArt) end)
    E.previewCaption=ui.text(E.previewArt.titleGroup,0,0,180,20,14,"wrapperInk")
    E.previewCaption:SetWordWrap(false); E.previewCaption:SetShadowOffset(0,0)
    E.targetLabel=ui.text(pane,14,112,80,27,13,"muted",L("Editing"))
    E.styleTarget=ui.button(pane,94,112,330,27,"",styleTargetMenu,"dropdown",
        L("Edit the whole bar or choose one of its assigned layers. The flavor follows its parent until you choose one here."))
    ui.helpLabel(E.targetLabel,E.styleTarget)
    E.hostLabel=ui.text(pane,14,145,80,25,13,"muted",L("Shown on"))
    E.styleHost=ui.button(pane,94,145,330,25,"",function(button) ownerMenu(button) end,"dropdown",
        L("Move this layer to another bar on this device. Its spells and flavor override travel with it. An inherited flavor comes from the destination bar. Base always belongs to the Base bar."))
    ui.helpLabel(E.hostLabel,E.styleHost)
    local function styleField(title,field)
        local row=CreateFrame("Frame",nil,pane)
        row.title=ui.text(row,0,0,122,36,14,"ink",title)
        row.choice=ui.button(row,122,0,320,36,"",styleMenu,"dropdown")
        row.choice.field=field
        row.choice.caption:ClearAllPoints(); row.choice.caption:SetPoint("TOPLEFT",9,-1)
        row.choice.caption:SetSize(279,19); row.choice.caption:SetJustifyH("LEFT")
        row.source=ui.text(row.choice,9,19,279,16,12,"muted")
        ui.help(row.choice,title,function() return styleInfo(field=="artwork").help end)
        ui.helpLabel(row.title,row.choice)
        return row
    end
    E.flavorRow=styleField(L("Flavor"),"theme")
    E.artworkRow=styleField(L("Bar artwork"),"artwork")
end
local function paintKeys(inputs,records,keys,parent,pool,keyLayer,keyStance,mode,defaults)
    for i,k in ipairs(keys) do
        local b=pool[i]
        if not b then b=H.makeTile(parent,false); b:EnableMouse(false); pool[i]=b end
        local r=records[k.id]
        b.previewDefaults=defaults
        local options=E.page=="buttons" and E.studio.buttonOptions or (defaults and E.globalSection=="buttons" and E.buttonOptions)
        b.previewDefaultColor=options and not options.layer
        b.input=inputs[k.id]; b.displayLayer=keyLayer; b.displayStance=keyStance
        H.placeTile(b,parent,k,36,keyLayer,mode)
        H.paintCell(b,r,H.displayCellAction(r,keyLayer,keyStance),false,false,true)
    end
    for i=#keys+1,#pool do pool[i]:Hide() end
end

local function refreshStyle(layout,inputs,records,appearanceEdit)
    local bar,layer=styleContext()
    local attached=false
    if layout.family=="tartarus" then
        layout=layout.refill
        if H.thumbMode()=="attached" then
            attached=not bar
            for v in pairs(H.editMode.handles) do
                if v.root:IsShown() and v.settings==bar and v.thumbNeighbor then attached=true; break end
            end
        end
    end
    local artInfo=styleInfo(true)
    local flavorInfo=styleInfo(false)
    local wrapped=H.presentation(nil,bar,layer)=="wrapped"
    local row=E.flavorRow
    E.artworkRow:SetShown(bar~=nil)
    local rowParent=bar and E.stylePane or E.globalPages.appearance
    if row:GetParent()~=rowParent then row:SetParent(rowParent) end
    if bar then
        local extra=layer and 55 or 84
        anchor(E.previewBox,E.stylePane,14,0,442,104+extra)
        anchor(E.targetLabel,E.stylePane,14,112+extra,122,27)
        anchor(E.styleTarget,E.stylePane,136,112+extra,320,27)
        anchor(E.hostLabel,E.stylePane,14,145+extra,122,25)
        anchor(E.styleHost,E.stylePane,136,145+extra,320,25)
        local y=(layer and 179 or 150)+extra
        anchor(row,E.stylePane,14,y,442,36)
        anchor(row.title,row,0,0,122,36); row.title:SetText(L("Flavor"))
        anchor(row.choice,row,122,0,320,36)
        anchor(row.choice.caption,row.choice,9,1,279,19)
        anchor(E.artworkRow,E.stylePane,14,y+40,442,36)
        E.artworkRow.choice:Label(artInfo.name)
        E.artworkRow.source:SetText(artInfo.status)
    else
        anchor(row,rowParent,16,55,detailWidth,30)
        anchor(row.title,row,0,0,178,30); row.title:SetText(L("Default flavor"))
        anchor(row.choice,row,186,0,256,30)
        anchor(row.choice.caption,row.choice,9,0,217,30)
        anchor(E.previewBox,E.stylePane,0,0,E.globalStyle:GetWidth(),E.globalStyle:GetHeight())
    end
    ui.paint(E.previewBox,"SetBackdropBorderColor",bar and "line" or "deep")
    ui.paint(E.previewBox,"SetBackdropColor",bar and "panel" or "deep")
    row.source:SetShown(bar~=nil)
    E.targetLabel:SetShown(bar~=nil); E.styleTarget:SetShown(bar~=nil)
    E.styleTarget:Label(layer and H.F("{1} layer",H.layers[layer].name) or L("Whole bar"))
    E.hostLabel:SetShown(layer~=nil); E.styleHost:SetShown(layer~=nil)
    E.styleHost:Label(H.widgetName(E.widgetIndex)); E.styleHost:SetEnabled(layer~=1)
    row.choice:Label(flavorInfo.name)
    row.source:SetText(flavorInfo.status)
    local deck,art=E.previewDeck,E.previewArt
    art.previewDefaults=not bar
    E.previewThumb.previewDefaults=not bar
    if art.settings~=bar or art.previewLayer~=layer or art.layout~=layout then H.clearWrapperPeel(art) end
    art.settings,art.previewLayer=bar,layer
    -- The preview can replay the full wrapper even when automatic peels are off.
    local w,h=layout.wrapWidth*36,H.deviceHeight(layout,true)*36
    local headroom=H.wrapperHeaderHeight*36
    local head=wrapped and headroom or 0
    if attached then w=w+layout.thumbBar.width*36 end
    local cuffWidth=(layout.family=="tartarus" or layout.mouse) and 2*H.samplerCuff*36 or 0
    local gutter=E.previewReplay:GetWidth()+4
    local scale=math.min((E.previewBox:GetWidth()-gutter-12)/(w+cuffWidth),(E.previewBox:GetHeight()-8)/(headroom+h))
    if layout.mouse then
        scale=math.min(scale,(E.previewBox:GetWidth()-gutter-12)/(12.12*36),(E.previewBox:GetHeight()-8)/((layout.extras and 9.5 or 8.1)*36))
    end
    deck:SetSize(w,h); deck:SetScale(scale)
    H.stopBiteRecoil(art)
    deck:ClearAllPoints(); deck:SetPoint("CENTER",E.previewBox,"CENTER",-gutter/(2*scale),-headroom/2)
    E.previewReplay:SetFrameLevel(E.previewThumbDeck:GetFrameLevel()+14)
    ui.showDeviceLayer(deck,layer)
    art.thumbNeighbor=attached and E.previewThumb or nil
    E.previewThumb.refillNeighbor=attached and art or nil
    H.deviceArt(deck,art,layout,36,bar)
    local thumbDeck=E.previewThumbDeck
    thumbDeck:SetShown(attached)
    if attached then
        thumbDeck:SetPoint("TOPLEFT",deck,"TOPLEFT",layout.width*36,0)
        thumbDeck:SetSize(layout.thumbBar.width*36,h)
        ui.showDeviceLayer(thumbDeck,0)
        H.deviceArt(thumbDeck,E.previewThumb,layout.thumbBar,36,H.viewSettings(H.db.layout).thumb)
        H.setBarJoins(art,false,true); H.setBarJoins(E.previewThumb,true,false)
        H.updateJoinedWrapper(art); H.updateJoinedWrapper(E.previewThumb)
        E.previewThumbTitle:SetShown(E.previewThumb.paperHeader)
        anchor(E.previewThumbTitle,thumbDeck,4,-H.wrapperHeaderHeight*36+3,84,20)
        H.fitWrapperTitle(E.previewThumbTitle,L("Thumb bar"),84,true)
    end
    local sample=not bar and E.globalSection=="buttons" and E.buttonOptions.layer
    local shown=sample or layer or (bar and H.widgetHome(H.viewSettings(H.db.layout),bar)) or 1
    local stance=not H.fixedInput(layout.keys[1]) and H.currentStance() or 0
    E.previewCaption:SetShown(head>0)
    local inset=((layout.seam or .30)+(E.previewArt.tornLeft and 1.05 or .14))*36
    anchor(E.previewCaption,deck,inset,-head+3,180,20)
    local printWidth=(E.previewArt.wrappedRight and layout.wrapWidth or (layout.seam or 0)+(layout.dockPitch or layout.width))*36
    H.fitWrapperTitle(E.previewCaption,H.layerName(shown,stance),printWidth-inset-(E.previewArt.tornRight and 36 or 8),head>0)
    paintKeys(inputs,records,layout.keys,deck,E.previewKeys,shown,stance,art.artworkMode,not bar)
    if attached then paintKeys(inputs,records,layout.thumbBar.keys,thumbDeck,E.previewThumbKeys,H.db.views[H.db.layout].thumbFollow and shown or 1,H.db.views[H.db.layout].thumbFollow and stance or 0,E.previewThumb.artworkMode,not bar) end
    previewTitles(E.previewBox:IsMouseOver())
    H.refreshWrapperPeel(art,appearanceEdit)
end

local function guideOverlay()
    local overlay=CreateFrame("Button",nil,E.body)
    overlay:SetAllPoints(); overlay:SetFrameLevel(E.body:GetFrameLevel()+45)
    overlay:SetScript("OnClick",closePopup)
    return overlay
end

local function v2ProChecks(card)
    local checks=CreateFrame("Frame",nil,card)
    checks:SetPoint("TOPLEFT",16,-180); checks:SetSize(562,266)
    ui.rect(checks,0,0,562,1,"line")
    ui.fitLine(ui.text(checks,0,4,562,26,16,"accent",L("Synapse 4 can skip buttons 28–31 without warning.")),16)
    local function step(n,y,height,body)
        ui.text(checks,0,y,24,height,15,"accent",n,"CENTER")
        ui.text(checks,31,y,531,height,14,"ink",body)
    end
    step("1",30,36,L("In Synapse, select ChocolateBars. Open Customize in Standard mode."))
    step("2",66,52,L("For each missing assignment, click the control, choose Keyboard Function, press the key shown below and click Save."))
    local function line(id,label)
        local y=121+(id-28)*29
        local input=H.layouts.tartarusV2Pro.byID["K"..id].profileInput
        ui.rect(checks,0,y,562,1,"line")
        ui.text(checks,0,y+1,36,28,14,"accent",tostring(id),"CENTER")
        ui.fitLine(ui.text(checks,45,y+1,449,28,14,"ink",label),14)
        ui.text(checks,500,y+1,58,28,16,"accent",input,"CENTER")
    end
    line(28,L("Top side button (may still show Hypershift)"))
    line(29,L("Middle side button"))
    line(30,L("Bottom side button"))
    line(31,L("Press the stick straight down without tilting it"))
    ui.rect(checks,0,237,562,1,"line")
    ui.fitLine(ui.text(checks,0,239,202,27,14,"ink",L("Thumbstick directions")),14)
    ui.fitLine(ui.text(checks,208,239,350,27,14,"accent",L("Rotated, 4-way, arrow keys"),"RIGHT"),14)
    return checks
end

local function profileModel()
    -- The five-row keypad has its own layout. The legacy selection can
    -- still refer to a different, four-row keypad in the same setup.
    return H.db.layout=="tartarusV2Pro" and "V2 Pro" or H.db.tartarusModel
end

local function showProfileGuide()
    local model=profileModel()
    if not model then deviceMenu(E.device); return end
    closePopup()
    if not E.profileGuide then
        local overlay=guideOverlay()
        E.profileGuide=overlay
        local card=ui.dialog(overlay,594,222); E.profileCard=card
        E.profileTitle=ui.heading(card,16,8,562,30,"")
        ui.text(card,16,50,562,41,14,"ink",L("Press Ctrl+C and paste the link into your browser. In Razer Synapse 4, open your keypad, choose Import from the profile menu, then select ChocolateBars."))
        local field=ui.box(card,16,94,562,30,"surface")
        local link=CreateFrame("EditBox",nil,field); E.profileLink=link
        link:SetAutoFocus(false); link:SetFontObject(GameFontHighlight)
        link:SetPoint("TOPLEFT",8,-2); link:SetPoint("BOTTOMRIGHT",-8,2)
        ui.paint(link,"SetTextColor","ink")
        link:SetScript("OnMouseUp",function(self) self:HighlightText() end)
        link:SetScript("OnTextChanged",function(self,typed)
            if typed then self:SetText(self.url); self:HighlightText() end
        end)
        link:SetScript("OnEscapePressed",closePopup)
        overlay:SetScript("OnHide",function() link:ClearFocus() end)
        ui.help(link,L("Synapse 4 profile download"),L("Press Ctrl+C to copy the selected link, then paste it into your browser to download the profile for your keypad."))
        ui.text(card,16,134,562,20,13,"muted",L("You can also import the copy included with the addon."))
        E.profilePath=ui.text(card,16,155,562,20,13,"ink")
        local done=ui.button(card,458,183,120,27,L("Done"),closePopup,"quiet",L("Close the setup guide and return to ChocolateBars settings."))
        done:ClearAllPoints(); done:SetPoint("BOTTOMRIGHT",-16,12)
    end
    local v2Pro=model=="V2 Pro"
    if v2Pro and not E.profileChecks then E.profileChecks=v2ProChecks(E.profileCard) end
    if E.profileChecks then E.profileChecks:SetShown(v2Pro) end
    E.profileCard:SetHeight(v2Pro and 492 or 222)
    local file="ChocolateBars-Tartarus-"..model:gsub(" ","-")..".synapse4"
    E.profileTitle:SetText(H.F("{1} setup",H.deviceName(H.layouts[H.db.layout])))
    E.profilePath:SetText("Interface/AddOns/chocolatebars/profiles/"..file)
    ui.fitLine(E.profileTitle,18,true)
    E.profileLink.url="https://github.com/AlexAllocated/chocolatebars/raw/refs/heads/main/profiles/"..file
    E.profileLink:SetText(E.profileLink.url)
    E.profileGuide:Show(); E.profileLink:SetFocus(); E.profileLink:HighlightText()
end

local function buildWidgets()
    local f=E.widgets
    local list=CreateFrame("Frame",nil,f); anchor(list,f,4,62,232,337)
    local d=CreateFrame("Frame",nil,f); E.widgetDetails=d; anchor(d,f,246,0,470,400)
    ui.text(list,12,3,99,27,14,"accent",L("Your bars"))
    E.widgetAdd=ui.button(list,116,3,104,27,L("Add bar"),function()
        H.addWidget(H.db.layout); local message=H.changed()
        chooseBar(#H.viewSettings(H.db.layout).widgets,nil,"layout"); say(message)
    end,"quiet",L("Add a bar for this device. Choose the layers it should display, then place it in Edit Mode."))
    E.widgetRows={}
    for i=1,pageSize do
        local row=ui.button(list,12,39+(i-1)*45,208,42,"",function(self) chooseBar(self.index) end,"quiet")
        row.caption:ClearAllPoints(); row.caption:SetPoint("TOPLEFT",8,-1); row.caption:SetSize(192,19); row.caption:SetJustifyH("LEFT")
        row.summary=ui.text(row,8,20,192,19,12,"muted"); row.summary:SetWordWrap(false); E.widgetRows[i]=row
    end
    E.widgetPrev=ui.button(list,12,296,100,27,L("Previous"),function()
        chooseBar(math.max(1,E.widgetIndex-pageSize))
    end,nil,L("Show the previous group of bars on this device."))
    E.widgetNext=ui.button(list,120,296,100,27,L("Next"),function()
        local _,g=selectedWidget(); chooseBar(math.min(#g.widgets,E.widgetIndex+pageSize))
    end,nil,L("Show the next group of bars on this device."))
    local modes={{"attached",L("Attached right")},{"detached",L("Detached")},{"hidden",L("Hidden")}}
    E.thumbMode=ui.button(list,12,224,208,28,L("Thumb bar"),function(button)
        local choices={}
        for _,entry in ipairs(modes) do
            choices[#choices+1]={entry[2],function() say(H.setThumbMode(entry[1])); refresh() end,entry[1]==H.thumbMode()}
        end
        menu(button,choices)
    end,"dropdown",L("Attach the thumb bar on the right, move it separately or hide it without disabling its inputs. Position is saved per Edit Mode profile. Choose modifier behavior in Devices."))
    E.wheelToggle=ui.button(list,12,258,208,28,"",function()
        local group=H.viewSettings(H.db.layout)
        group.wheel=group.wheel==false
        saved(true)
    end,"quiet",L("Hide the wheel to narrow the bar and free F6, F7 and F8. Show it again to restore your wheel mappings."))
    ui.text(E.wheelToggle,8,0,152,28,13,"ink",L("Show keypad wheel"))
    E.thumbModeLabels={}
    for _,entry in ipairs(modes) do E.thumbModeLabels[entry[1]]=entry[2] end
    E.widgetTitle=ui.heading(d,14,2,238,31,"")
    E.styleScope=ui.text(d,254,6,202,22,12,"muted","","RIGHT")
    E.stylePage=ui.button(d,14,37,218,30,L("Appearance"),function() chooseBar(E.widgetIndex,E.styleLayer) end,"tab",
        L("Preview this bar and change its appearance or customize a layer."))
    E.layoutPage=ui.button(d,238,37,218,30,L("Layers & placement"),function() chooseBar(E.widgetIndex,nil,"layout") end,"tab",
        L("Assign layers, select the resting layer, adjust size and opacity, or move the bar in Edit Mode."))
    buildStyle(d)
    local layout=CreateFrame("Frame",nil,d); E.layoutPane=layout; anchor(layout,d,0,78,470,318)
    E.widgetLayerLabel=ui.text(layout,14,0,290,21,14,"ink",L("Layers on this bar"))
    E.widgetRemove=ui.button(layout,332,0,124,23,L("Remove bar"),function()
        local _,g=selectedWidget(); H.removeWidget(g,E.widgetIndex); local message=H.changed(); chooseBar(1); say(message)
    end,"quiet",L("Remove this display and return its layers to the Base bar. Their assignments and layer styles are preserved."))
    E.widgetLayers={}
    for n,layer in ipairs(H.layers) do
        local b=ui.button(layout,14+((n-1)%2)*224,28+math.floor((n-1)/2)*26,218,24,layer.name,function()
            local w,g=selectedWidget()
            if H.toggleWidgetLayer(g,w,n) then saved(true) end
        end,"quiet",function()
            local w,g=selectedWidget()
            if n==1 then return L("Base always belongs to the Base bar and appears there without a modifier.") end
            if w==g.widgets[1] then return H.F("Layers without another bar appear here. Select {1} to return it to the Base bar.",layer.name) end
            return H.F("Select {1} to display it here. Deselect it to return it to the Base bar.",layer.name)
        end)
        b.check=b:CreateTexture(nil,"ARTWORK"); b.check:SetTexture(ui.media.."StudioTick.blp")
        b.check:SetSize(13,13); b.check:SetPoint("LEFT",8,0)
        b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",28,0); b.caption:SetPoint("BOTTOMRIGHT",-4,0); b.caption:SetJustifyH("LEFT")
        E.widgetLayers[n]=b
    end
    local label=ui.text(layout,14,139,157,27,14,"ink",L("Resting layer"))
    E.widgetHome=ui.button(layout,180,139,276,27,"",function(button)
        local w,g=selectedWidget()
        local items={}
        for n,l in ipairs(H.layers) do
            if H.ownsLayer(g,w,n) then items[#items+1]={l.name,function() w.home=n; saved(true) end,n==w.home,
                help=H.F("Display {1} when another bar owns the active layer.",l.name)} end
        end
        menu(button,items)
    end,"dropdown",L("Choose the layer shown while another bar owns the active modifier combination. Mouse clicks and drops use the layer shown."))
    ui.helpLabel(label,E.widgetHome)
    E.viewSliders=CreateFrame("Frame",nil,layout); anchor(E.viewSliders,layout,0,177,470,95)
    local syncScale=slider(E.viewSliders,0,L("Bar size"),H.minViewScale,H.maxViewScale,H.viewScaleStep,
        function() local w=selectedWidget(); return H.viewScale(w) end,
        function(v) local w=selectedWidget(); H.setViewScale(w,v) end,
        L("Scale the bar, its icons, key labels and cooldowns in the active Edit Mode profile. Snapped bars resize together."))
    local syncOpacity=slider(E.viewSliders,49,L("Bar opacity"),.3,1,.05,function() local w=selectedWidget(); return w.opacity end,
        function(v) local w=selectedWidget(); w.opacity=v; H.applyAppearance() end,
        L("Adjust this bar on every layer. Global HUD opacity also applies. Inactive keys can fade further. This setting takes effect after unwrapping."))
    E.widgetSliders={syncScale,syncOpacity}
    E.widgetMove=ui.button(layout,14,280,218,30,L("Move in Edit Mode"),function() local w=selectedWidget(); H.openEditMode(w) end,"primary",
        L("Open the current Edit Mode profile and select this bar. Drag to move it or snap it to another bar. Size and position are saved with the profile."))
    ui.button(layout,238,280,218,30,L("Reset bar positions"),function() H.resetEditPositions(); saved(true) end,nil,
        L("Return every bar on this device to its default position in the active Edit Mode profile. Sizes and key mappings are preserved."))
end

local function refreshWidgets(layout,inputs,records,appearanceEdit)
    local w,g=selectedWidget()
    local start=math.floor((E.widgetIndex-1)/pageSize)*pageSize
    local keypad=layout.family=="tartarus"
    local wheel=H.layouts[H.db.layout].compact~=nil
    local fixed=layout.mouse and not g.follow
    E.widgetAdd:SetEnabled(not fixed and #g.widgets<#H.layers)
    E.thumbMode:SetShown(keypad); E.wheelToggle:SetShown(wheel)
    if wheel then ui.toggle(E.wheelToggle,g.wheel~=false,true) end
    for i,row in ipairs(E.widgetRows) do
        local index=start+i
        local item=(not fixed or index==1) and g.widgets[index]
        row:SetShown(item~=nil)
        if item then
            row.index=index; row:Label(H.widgetName(index)); row:Tone(index==E.widgetIndex)
            local brief,help=H.widgetLayers(g,item)
            row.summary:SetText(fixed and L("All layers") or brief); ui.help(row,H.widgetName(index),fixed and modifierHelp or help)
        end
    end
    E.widgetPrev:SetShown(start>0); E.widgetNext:SetShown(not fixed and start+pageSize<#g.widgets)
    E.widgetTitle:SetText(H.widgetName(E.widgetIndex)); ui.fitLine(E.widgetTitle,18,true)
    styleContext()
    E.styleScope:SetText(H.deviceName(layout)); ui.fitLine(E.styleScope,12)
    local manage=E.barPage=="layout"
    E.stylePage:Tone(not manage); E.layoutPage:Tone(manage)
    if E.stylePane:GetParent()~=E.widgetDetails then E.stylePane:SetParent(E.widgetDetails) end
    anchor(E.stylePane,E.widgetDetails,0,78,470,318)
    E.stylePane:SetShown(not manage); E.layoutPane:SetShown(manage)
    if not manage then refreshStyle(layout,inputs,records,appearanceEdit); return end
    local base=w==g.widgets[1]
    E.widgetRemove:SetShown(not base); E.widgetRemove:SetEnabled(not base)
    E.widgetLayerLabel:SetText(base and L("Base and unassigned layers") or L("Layers on this bar"))
    for n,b in ipairs(E.widgetLayers) do
        local owned=H.ownsLayer(g,w,n)
        b:Tone(owned); b:SetEnabled(not fixed and n~=1 and (not base or not owned)); b.check:SetShown(owned)
    end
    local home=H.widgetHome(g,w)
    E.widgetMove:SetEnabled(home~=nil and H.db.enabled)
    E.widgetHome:SetEnabled(not base and home~=nil)
    E.widgetHome:Label(home and H.layers[home].name or L("Choose layers"))
    for _,sync in ipairs(E.widgetSliders) do sync() end
end

-- Keep the editor on one UIParent anchor. Native StartMoving can replace
-- that anchor, leaving a shown but unreachable frame until the next reload.
local function placeWindow(panel,x,y)
    local limitX=math.max(0,(UIParent:GetWidth()-panel:GetWidth())/2-4)
    local limitY=math.max(0,(UIParent:GetHeight()-panel:GetHeight())/2-4)
    panel.offsetX=math.max(-limitX,math.min(limitX,x or 0))
    panel.offsetY=math.max(-limitY,math.min(limitY,y or 0))
    panel:ClearAllPoints()
    panel:SetPoint("CENTER",UIParent,"CENTER",panel.offsetX,panel.offsetY)
end

local function stopWindowDrag(panel)
    panel.grabX,panel.grabY=nil,nil
    panel:SetScript("OnUpdate",nil)
end

local function moveWindow(panel)
    -- A mouse-up outside the client may never reach the initiating handle.
    if not IsMouseButtonDown("LeftButton") then stopWindowDrag(panel); return end
    local x,y=GetCursorPosition()
    local scale=UIParent:GetEffectiveScale()
    placeWindow(panel,x/scale-panel.grabX,y/scale-panel.grabY)
end

local function dragHandle(handle,panel)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart",function()
        local x,y=GetCursorPosition()
        local scale=UIParent:GetEffectiveScale()
        panel.grabX,panel.grabY=x/scale-panel.offsetX,y/scale-panel.offsetY
        panel:SetScript("OnUpdate",moveWindow)
    end)
    handle:SetScript("OnDragStop",function() stopWindowDrag(panel) end)
end

local function build(panel)
    local root=CreateFrame("Frame",nil,panel); E.body=root; E.frame=panel
    root:SetPoint("TOP",panel,"TOP",0,-4); root:SetSize(W,HEIGHT)
    ui.image(root,"StudioCabinet.blp",0,0,W,HEIGHT,"BACKGROUND")
    -- Each page owns only its contents. Navigation, device context and
    -- feedback are anchored once and never reparented when switching tabs.
    ui.image(root,"StudioHead.blp",4,4,W-8,45,"BORDER")
    E.rail=ui.image(root,"StudioRail.blp",4,49,236,411,"BORDER")
    E.paper=ui.image(root,"StudioPanel.blp",240,49,476,411,"BORDER")
    E.divider=ui.rect(root,16,115,sidebarWidth,1,"line")
    E.divider:SetAlpha(.35)
    ui.rect(root,12,460,W-24,1,"line"):SetAlpha(.45)
    E.home=H.settingsBrand(root)
    dragHandle(E.home,panel)
    ui.help(E.home,function() return E.tab~="global" and L("Global") or "ChocolateBars" end,
        function() return E.tab~="global" and E.globalTab.helpText or L("Drag to move the window.") end)
    E.close=ui.button(root,680,12,28,28,"×",function() panel:Hide() end,"quiet")
    ui.fitLine(E.close.caption,18)
    ui.help(E.close,L("Close"),L("Reopen this window with /chocolatebars."))
    E.home:SetScript("OnClick",function()
        if E.tab~="global" then goHome() end
    end)
    E.devices=ui.button(root,194,76,30,30,"",manageDevices,"quiet")
    ui.image(E.devices,"StudioControls.blp",7,7,16,16)
    ui.help(E.devices,L("Devices"),deviceHelp)
    E.profileHint=ui.text(root,262,465,158,28,12,"muted",L("Requires Synapse 4"),"RIGHT")
    E.getProfile=ui.button(root,430,466,138,26,"",showProfileGuide,"quiet",function()
        return H.db.layout=="tartarusV2Pro" and proHelp or L("Tartarus requires its ChocolateBars input profile in Razer Synapse 4. Open the guide to copy the model's download link or find the file included with the addon.")
    end)

    E.device=ui.button(root,16,76,172,30,"",function(b) deviceMenu(b) end,"dropdown")
    ui.help(E.device,L("Input device"),deviceHelp)
    E.globalTab=ui.button(root,232,6,92,42,L("Global"),function() selectTab("global") end,"tab",L("Choose the default flavor and artwork for your bars, adjust visibility and activity cues, and set animation and sound preferences."))
    E.deviceTab=ui.button(root,326,6,105,42,L("Devices"),function()
        -- Return from key mappings to the device or thumb bar that opened
        -- them. The ChocolateBars logo always leads to Global.
        local origin=E.mappingOrigin
        if origin and origin.layout==H.db.layout then
            E.mappingOrigin=nil; E.transfer=nil
            E.studio.go(origin.page,origin.index,origin.layer)
        else
            selectTab("devices")
        end
    end,"tab",deviceHelp)
    E.widgetTab=ui.button(root,433,6,91,42,L("Bars"),function() selectTab("bars") end,"tab",L("Preview individual bars, assign their layers and arrange them for the selected device."))
    E.controlTab=ui.button(root,526,6,146,42,L("Key mappings"),function()
        if E.page=="thumb" or E.page=="device" then E.studio.openMappings()
        else selectTab("controls") end
    end,"tab",L("Select a key, layer and stance to assign spells or WoW bindings. Choose how this character shares assignments across specs and loadouts."))
    local selectors=CreateFrame("Frame",nil,root); E.controlSelectors=selectors
    anchor(selectors,root,0,pageTop,W,52)
    E.deviceLabel=ui.text(root,16,pageTop,172,18,12,"accent",L("Input device"))
    ui.helpLabel(E.deviceLabel,E.device)
    E.scopeLabel=ui.text(selectors,240,0,164,18,12,"accent",L("Mapping scope"))
    E.scope=ui.button(selectors,240,20,164,30,"",scopeMenu,"dropdown")
    ui.help(E.scope,L("Mapping scope"),function()
        local id=H.char.mappingScope or "shared"
        return H.F("{1} is selected. {2} Physical input bindings are shared account-wide.",H.scopeNames[id], scopeHelp[id])
    end)
    ui.helpLabel(E.scopeLabel,E.scope)
    E.layerLabel=ui.text(selectors,416,0,128,18,12,"accent",L("Layer"))
    E.layerChoice=ui.button(selectors,416,20,128,30,"",layerMenu,"dropdown")
    ui.help(E.layerChoice,L("Layer"),function()
        if not E.layerChoice:IsEnabled() then
            local key=H.current().byID[E.id]
            if key and key.pair then return H.diagonalHelp end
            return (key and key.mouse and L("Follow modifiers") or L("Thumb follows modifiers")).." — "..modifierHelp
        end
        return L("Choose the modifier combination to edit. Base uses the unmodified input. For example, assigning Shift+F changes what F does while Shift is held.")
    end)
    ui.helpLabel(E.layerLabel,E.layerChoice)
    E.stanceLabel=ui.text(selectors,556,0,148,18,12,"accent",L("Stance"))
    E.stanceChoice=ui.button(selectors,556,20,148,30,"",stanceMenu,"dropdown")
    ui.help(E.stanceChoice,L("Stance"),L("Choose a stance to override individual keys on this layer. Other keys follow the layer default."))
    ui.helpLabel(E.stanceLabel,E.stanceChoice)
    E.assigned=ui.text(root,16,465,212,28,12,"accent")
    E.controls=CreateFrame("Frame",nil,root); anchor(E.controls,root,20,124,680,322)
    E.widgets=CreateFrame("Frame",nil,root); anchor(E.widgets,root,0,pageTop,W,404)
    E.global=CreateFrame("Frame",nil,root); anchor(E.global,root,0,pageTop,W,404)
    E.canvas=ui.box(E.controls,0,0,400,322,"deep")
    H.registerDragSurface(E.canvas)
    E.canvasArt=ui.image(E.canvas,"StudioStage.blp",0,0,400,322,"BACKGROUND")
    ui.smoothTexture(E.canvasArt)
    E.fingerKeys,E.thumbKeys={},{}
    E.thumbDeck=CreateFrame("Frame",nil,E.canvas); ui.registerDevice(E.thumbDeck); E.thumbArt=H.makeDeviceArt(E.thumbDeck)
    E.deck=CreateFrame("Frame",nil,E.canvas); ui.registerDevice(E.deck); E.art=H.makeDeviceArt(E.deck)
    E.mappingTitle=makeMappingTitle(E.deck)
    E.mappingThumbTitle=makeMappingTitle(E.thumbDeck)
    E.inspector=ui.box(E.controls,414,0,266,322,"deep")
    local paper=ui.image(E.inspector,"StudioRail.blp",0,0,266,322,"BACKGROUND")
    paper:ClearAllPoints(); paper:SetAllPoints(E.inspector); paper:SetAlpha(.90)
    ui.smoothTexture(paper)
    E.keyTitle=ui.text(E.inspector,14,10,175,31,17,"accent")
    E.more=ui.button(E.inspector,190,12,82,25,L("Options"),more,"quiet",L("Manage the selected key. Available actions depend on its assignment and stance. Open this menu to copy, move, swap, remove, reset or choose its temporary vehicle slot."))
    E.drop=CreateFrame("Button",nil,E.inspector,"BackdropTemplate"); ui.surfaceFrame(E.drop,"surface")
    local field=ui.image(E.drop,"StudioField.blp",0,0,234,76,"BORDER")
    field:ClearAllPoints(); field:SetAllPoints(E.drop); field:SetAlpha(.64)
    H.registerDragTarget(E.drop,E.drop)
    H.registerDragSurface(E.drop)
    E.drop:SetScript("OnReceiveDrag",function(self)
        if not H.dropAbilityOn(self) and H.hasDropPayload() then drop(E.drop) end
    end)
    E.drop:RegisterForDrag("LeftButton")
    E.drop:SetScript("OnDragStart",function()
        for _,tile in ipairs(E.keys) do
            if tile.key.id==E.id then H.startAbilityDrag(tile); return end
        end
    end)
    E.drop:SetScript("OnDragStop",H.finishAbilityDrag)
    ui.help(E.drop,L("Selected assignment"),function()
        if E.assignmentBlock then return E.assignmentBlock end
        if InCombatLockdown() then return L("Assign an ability after combat. The selected key keeps its current mapping while you fight.") end
        return H.F("Drop an ability from your spellbook or action bar here, or click to browse mappings for the selected key and layer. {1}",replaceHelp)
    end)
    E.drop:SetScript("OnClick",function(self)
        if H.dropAbilityOn(self) then return end
        if H.hasDropPayload() then drop(E.drop)
        elseif not E.choose:IsEnabled() then say(E.assignmentBlock)
        else H.openMappingPicker() end
    end)
    E.dropIcon=ui.image(E.drop,"Mark",8,8,36,36)
    E.dropName=ui.text(E.drop,52,5,142,26,14,"ink")
    E.dropHint=ui.text(E.drop,52,29,148,19,11,"muted")
    E.choose=ui.button(E.inspector,14,116,256,32,L("Choose Mapping"),function()
        if E.transfer then
            local t=E.transfer
            local _,_,dest=H.current()
            if not H.transferSourceUnchanged(t) then
                E.transfer=nil; say(L("The source mapping changed. Start the transfer again.")); refresh(); return
            end
            if t.records==dest and t.id==E.id and t.layer==E.layer and t.stance==H.editorStance() then
                say(L("Select a different destination.")); return
            end
            local ok,why=H.transferAbility(t.id,t.layer,E.id,E.layer,t.kind,t.stance,H.editorStance(),t.layout,H.db.layout)
            if ok then E.transfer=nil end
            say(why); refresh()
        else H.openMappingPicker() end
    end,"primary",function()
        if InCombatLockdown() then return L("Open Choose Mapping after combat to assign a spell, macro, bag item, collection action or WoW key binding.") end
        if E.assignmentBlock then return E.assignmentBlock end
        if E.transfer then return transferHelp[E.transfer.kind] end
        return H.F("Browse spells, macros, bag items, collection actions and WoW key bindings for the selected key and layer. {1}",replaceHelp)
    end)
    E.mappingHint=ui.text(E.inspector,16,185,234,36,11,"accent","","CENTER")
    E.mappingHint:SetWordWrap(true)
    E.inputInfo=CreateFrame("Frame",nil,E.inspector)
    E.inputInfo:SetMouseMotionEnabled(true)
    E.inputLabel=ui.text(E.inputInfo,0,0,255,19,12,"muted",L("Physical input"))
    E.mapping=ui.button(E.inspector,14,185,256,32,L("Bind input"),capture)
    ui.help(E.mapping,L("Physical input"),function()
        return InCombatLockdown() and H.F("{1} Capture is available after combat.",inputHelp) or inputHelp
    end)
    ui.help(E.inputInfo,L("Physical input"),function()
        return H.current().refill and L("Your keyboard and keypad keep separate mappings. If both use the same key combination, the first enabled device with a mapping for it takes priority.") or inputHelp
    end)
    E.message=CreateFrame("Frame",nil,root)
    anchor(E.message,root,16,465,552,28)
    E.status=ui.text(E.message,0,0,552,28,12,"muted")
    E.status:SetWordWrap(true)
    E.message:SetMouseMotionEnabled(true)
    ui.help(E.message,"ChocolateBars",function() return E.notice~="" and E.notice or nil end)
    buildGlobal(); buildWidgets(); makeCapture()
    E.studio=H.buildStudio(root,{
        menu=menu,close=closePopup,tab=selectTab,saved=saved,paintKeys=paintKeys,slider=slider,
        artworks=appearanceChoices,styleMenu=styleMenu,styleInfo=styleInfo,
        deviceMenu=deviceMenu,name=deviceLabel,
        modifierHelp=modifierHelp,mouseHelp=mouseHelp,deviceHelp=deviceHelp,
        toggleExtended=toggleExtended,extendedWarning=extendedWarning,
        extraHelp=L("Adds three wheel slots and two extra buttons. Use Bind input in Key mappings. Camera zoom stays unchanged unless you bind the wheel."),
        keyboards={{"QWERTY","QWERTY"},{"AZERTY","AZERTY"},{"QWERTZ","QWERTZ"},{"Dvorak","Dvorak"},{"Colemak","Colemak"}},
    })
    E.ready=true
end
local function resizePanel(_,width,height)
    if not E.ready then return end
    E.body:SetScale(math.min(1.18,math.max(.1,(width-8)/W),math.max(.1,(height-8)/HEIGHT)))
end

local function refreshShell(layout)
    local mapping=E.tab=="controls"
    E.home.arrow:SetShown(E.tab~="global")
    E.globalTab:Tone(E.tab=="global")
    E.deviceTab:Tone(E.tab=="devices")
    E.widgetTab:Tone(E.tab=="bars")
    E.controlTab:Tone(mapping)
    E.rail:SetShown(not mapping)
    E.divider:SetShown(not mapping)
    if E.widePaper~=mapping then
        E.widePaper=mapping
        anchor(E.paper,E.body,mapping and 4 or 240,49,mapping and W-8 or W-244,411)
    end
    local keypad=layout.family=="tartarus"
    E.profileHint:SetShown(keypad)
    E.getProfile:SetShown(keypad)
    if keypad then
        local model=profileModel()
        E.getProfile:Label(model and H.F("Get {1} profile",model) or L("Choose model"))
    end
    E.assigned:SetShown(mapping and E.notice=="")
    E.message:SetWidth(keypad and 239 or 552)
    E.status:SetWidth(E.message:GetWidth())
    E.status:SetText(E.notice)
    local name=H.editProfiles.name
    E.deviceLabel:SetText(name and (L("Input device").."  /  "..name) or L("Input device"))
    ui.fitLine(E.deviceLabel,12)
    ui.fitLine(E.profileHint,12)
end

-- Combat can begin while a player is browsing. Update just the inspector
-- without rebuilding the keyboard or changing any live input routes.
function H.refreshMappingAccess()
    if not editorVisible() or not E.ready or E.tab~="controls" then return end
    local combat=InCombatLockdown()
    local hint=combat and L("Choose a mapping after combat.") or E.mappingReason
    E.mappingHint:SetText(hint or "")
    E.mappingHint:SetShown(hint~=nil)
    E.choose:SetEnabled(not combat and E.canChoose)
    E.mapping:SetEnabled(not combat)
end

refresh=function(appearanceEdit)
    if not E.ready or not E.panel:IsShown() then return end
    H.checkMappingDialogs()
    if E.tab=="controls" or E.tab=="bars" and E.barPage=="layout" then H.clearWrapperPeel(E.previewArt) end
    local layout,inputs,records=H.current(nil,not E.page and E.tab=="global" and H.db.barArtwork or nil)
    -- A mouse with every live layer pinned to a minimal style has a
    -- compact hit area. Its parent can still preview a full box.
    if layout.mini and (E.page=="device" or E.page=="buttons" or not E.page and E.tab=="bars" and E.barPage=="style") then
        local bar,layer=styleContext()
        layout=H.current(nil,H.presentation(H.db.layout,bar,layer))
    end
    local k=layout.byID[E.id] or layout.keys[1]; E.id=k.id
    E.controlSelectors:SetShown(E.tab=="controls"); E.controls:SetShown(E.tab=="controls"); E.global:SetShown(E.tab=="global"); E.widgets:SetShown(E.tab=="bars")
    refreshShell(layout)
    E.device:Label(H.deviceName(layout))
    ui.help(E.device,E.deviceLabel:GetText(),layout.mouse and (deviceHelp.." "..mouseHelp) or deviceHelp)
    if H.fixedInput(k) then E.layer=1 end
    E.scope:Label(H.scopeNames[H.char.mappingScope or "shared"])
    E.layerChoice:Label(H.fixedInput(k) and (k.mouse and L("All layers") or L("Thumb (all layers)")) or H.layers[E.layer].name); E.layerChoice:SetEnabled(not H.fixedInput(k))
    local configured=inputs
    inputs=H.effectiveInputs(layout,inputs,records)
    local resolved=H.resolveRecords(layout,inputs,records)
    if E.page then
        H.clearWrapperPeel(E.previewArt)
        E.studio.root:Show()
        E.studio.draw(layout,inputs,resolved,appearanceEdit)
        ui.refreshHelp()
        return
    end
    E.studio.root:Hide()
    local stance=H.editorStance()
    local chooseStance=E.tab=="controls" and not H.fixedInput(k) and #H.stances>0
    E.stanceChoice:SetShown(chooseStance); E.stanceLabel:SetShown(chooseStance)
    E.stanceChoice:Label(H.stanceNames[stance] or H.F("Default {1}",H.layers[E.layer].name))
    local used=0
    for _,key in ipairs(layout.keys) do local r=resolved[key.id]; if r and (H.cellMovement(r,E.layer,stance) or H.cellAction(r,E.layer,stance) or H.cellBinding(r,E.layer,stance)) then used=used+1 end end
    E.assigned:SetText(H.F("{1} / {2} assigned",used, #layout.keys))
    if E.tab=="controls" then
        updateCanvas(layout,inputs,resolved,stance)
        local r=resolved[k.id]
        local a=H.displayCellAction(r,E.layer,stance)
        local move=H.moves[H.cellMovement(r,E.layer,stance)]
        E.drop.key,E.drop.fixedLayer,E.drop.displayStance,E.drop.cellDevice=k,E.layer,stance,H.db.layout
        E.selectedAction,E.drop.cellRecord=a,r
        local binding=H.cellBinding(r,E.layer,stance)
        local modifier=H.modKeys[inputs[k.id]]
        local replaceMove=r and r.canReplaceMove
        local allowed,why,protected=H.canAssign(layout,configured,records,k.id,E.layer)
        local keyboardMove=stance==0 and H.keyboardMovement(k.id,protected)
        local hintText
        if k.pair then hintText=L("Map the two directions separately.")
        elseif modifier then hintText=L("Rebind the modifier first.")
        elseif keyboardMove then
            hintText=E.transfer and L("Move or clear this shortcut first.") or L("Replacing movement requires confirmation.")
        elseif protected and H.keyboardKeyIDs[k.id] then
            hintText=H.F("Switch to {1} to remap movement.",H.F("Default {1}",H.layers[1].name))
        elseif protected then hintText=L("Change movement in WoW Keybindings.")
        elseif not allowed then hintText=L("Rebind to an unused input.")
        elseif inputs[k.id]==false or (layout.mouse and not inputs[k.id]) then
            hintText=L("Click only. Bind input for shortcuts.")
        end
        E.mappingReason=hintText
        E.assignmentBlock=k.pair and H.diagonalHelp or reservedHelp(modifier,move,H.fixedInput(k),replaceMove,k.id,stance) or why
        if keyboardMove and E.transfer then E.assignmentBlock=hintText end
        local name=ui.controlName(k,layout.family)
        E.keyTitle:SetText(name==k.label and H.F("Key {1}",name) or name)
        E.canChoose=not not (allowed or (keyboardMove and not E.transfer))
        H.refreshMappingAccess()
        E.drop:SetEnabled(not not (allowed or keyboardMove))
        ui.fitLine(E.keyTitle,17,true)
        E.dropName:SetText(a and H.actionLabel(a) or move and move[2] or binding and GetBindingName(binding) or modifier and L("Modifier") or k.pair and L("Thumbstick diagonal") or L("Drop an ability"))
        local hint=H.fixedInput(k) and L("Shared by all layers and stances") or a and H.layers[E.layer].name or L("From your bar or spellbook")
        if r and not a and r.shortcuts and r.shortcuts[E.layer]==false then hint=L("Empty on this device") end
        if stance~=0 then
            local variant=H.savedCellValue(r,E.layer,stance)
            hint=variant==false and L("Empty in this stance") or variant and L("Stance override") or H.F("Uses default {1}",H.layers[E.layer].name)
        end
        ui.fitLine(E.dropName,14)
        if k.pair then hint=L("Both arrow directions together")
        elseif modifier then hint=L("All modifier layers")
        elseif move then
            hint=replaceMove and L("Drop to replace movement")
                or stance==0 and H.keyboardKeyIDs[k.id] and L("Drag to remap movement") or L("Movement protected")
        elseif stance==0 and a and a.kind=="native" then hint=L("Linked to WoW action bar")
        elseif stance==0 and binding then hint=L("Drop to replace shortcut") end
        E.dropHint:SetText(hint)
        ui.fitLine(E.dropHint,11)
        if move and move.direction then
            E.dropIcon:SetTexture(ui.media.."Directions"); ui.setDirection(E.dropIcon,move.direction,"secondary")
        elseif binding and not a then H.showBindingIcon(E.dropIcon,binding,"secondary")
        else
            ui.paint(E.dropIcon,"SetVertexColor",a and "white" or "accent")
            E.dropIcon:SetTexture(a and H.actionIcon(a) or ui.media.."Mark"); E.dropIcon:SetTexCoord(0,1,0,1)
        end
        E.choose:Label(E.transfer and transferLabels[E.transfer.kind].apply or L("Choose Mapping"))
        local keypad=layout.family=="tartarus"
        E.mapping:SetShown(not keypad)
        if keypad then
            E.inputLabel:SetText(H.F("Synapse input    {1}",H.keypadInputLabel(k)))
        else
            E.inputLabel:SetText(L("Physical input"))
            E.mapping:Label(inputs[k.id] and (H.F("Rebind / {1}",inputs[k.id])) or L("Bind input"))
        end
    elseif E.tab=="bars" then
        refreshWidgets(layout,inputs,resolved,appearanceEdit=="device" and appearanceEdit or nil)
    else
        if E.stylePane:GetParent()~=E.globalStyle then E.stylePane:SetParent(E.globalStyle) end
        anchor(E.stylePane,E.globalStyle,0,0,sidebarWidth,E.globalStyle:GetHeight())
        for id,page in pairs(E.globalPages) do
            local selected=id==E.globalSection
            if selected then page:Show() elseif page:IsShown() then page:Hide() end
            E.sectionButtons[id]:Tone(selected)
        end
        E.stylePane:Show()
        refreshStyle(layout,inputs,resolved,appearanceEdit)
        if E.globalSection=="appearance" then
            anchor(E.appearanceOptions,E.globalPages.appearance,0,E.rerolls:Refresh() and 59 or 0)
        end
        E.keyboardLayout:SetShown(layout.family=="keyboard")
        E.keyboardLayoutTitle:SetShown(layout.family=="keyboard")
        E.keyboardLayout:RefreshLabel()
        E.bg:RefreshLabel(); E.titleBars:RefreshLabel()
        local _,styleName=H.matchStylePreset()
        E.presets:Label(H.F("Change style ({1})",styleName))
        if E.globalSection=="buttons" then E.buttonOptions.refresh() end
        E.hudOpacitySlider()
        ui.toggle(E.enabled,H.db.enabled,true)
        ui.toggle(E.rankUpgrade,H.db.autoUpgradeRanks,true)
        ui.toggle(E.rankBadges,H.db.showRankBadges,true)
        ui.toggle(E.startupTips,H.db.showStartupTips,true)
        E.nativeBars:SetEnabled(H.db.enabled)
        E.nativeBars:RefreshLabel(); E.arrangeMode:RefreshLabel()
        for _,id in ipairs(H.inactiveCueOrder) do
            local button,on=E.inactiveCues[id],H.db.inactiveCues[id]
            ui.toggle(button,on,true)
            button:GetParent().cueEdge:SetAlpha(on and .88 or .15)
        end
        E.matteSlider(H.db.inactiveCues.matte)
        E.inactiveSlider(H.db.inactiveCues.fade)
        E.outlineSlider(H.db.inactiveCues.outline)
        E.glowSlider(H.db.inactiveCues.glow)
        ui.toggle(E.peelToggle,H.db.wrapperAnimations,true)
        ui.toggle(E.biteToggle,H.db.bites,true)
        ui.toggle(E.soundsToggle,H.db.soundEffects,true)
        E.tearSlider(H.db.soundEffects and H.db.wrapperAnimations)
        E.breakSlider(H.db.soundEffects)
        E.crunchSlider(H.db.soundEffects and H.db.wrapperAnimations and H.db.bites)
    end
    ui.refreshHelp()
end
H.refreshEditor=refresh
-- Keep the editor independent of Blizzard's panel stack. Only the launcher
-- belongs to Settings. Esc closes this frame just like the patch notes.
local function fitWindow(panel)
    local scale=math.max(.1,math.min(1.18,(UIParent:GetWidth()-24)/W,(UIParent:GetHeight()-24)/HEIGHT))
    stopWindowDrag(panel)
    panel:SetSize(W*scale+8,HEIGHT*scale+8)
    placeWindow(panel,panel.offsetX,panel.offsetY)
end
function H.registerEditor()
    local name="ChocolateBarsSettings"
    local panel=CreateFrame("Frame",name,UIParent); E.panel=panel
    panel:Hide()
    panel:SetFrameStrata("DIALOG")
    panel:SetPoint("CENTER")
    panel:SetClampedToScreen(true)
    panel:SetToplevel(true)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    dragHandle(panel,panel)
    table.insert(UISpecialFrames,name)
    panel:RegisterEvent("DISPLAY_SIZE_CHANGED")
    panel:RegisterEvent("UI_SCALE_CHANGED")
    panel:SetScript("OnEvent",function(self) if self:IsShown() then fitWindow(self) end end)
    panel:SetScript("OnShow",function(self)
        fitWindow(self)
        if not E.body then build(self) end
        resizePanel(self,self:GetWidth(),self:GetHeight())
        refresh()
    end)
    panel:SetScript("OnSizeChanged",resizePanel)
    panel:SetScript("OnHide",function()
        stopWindowDrag(panel)
        if E.previewArt then H.clearWrapperPeel(E.previewArt) end
        cancelCapture(); closePopup(); E.transfer=nil
        if not H.displacedAbility(H.cursorPayload()) then H.cancelAbilityDrag() end
    end)

    local launcher=CreateFrame("Frame")
    launcher:Hide()
    local function launch(section)
        if InCombatLockdown() then H.feedback(L("Open ChocolateBars settings after combat."),false); return end
        -- Skip the usual transition back to the game menu. If Blizzard
        -- needs confirmation for unrelated changes, let its dialog win.
        SettingsPanel:Close(true)
        if SettingsPanel:IsShown() then return end
        if section then H.openTipSettings(section) else H.openEditor() end
    end
    E.launch=ui.button(launcher,0,0,310,40,L("Open ChocolateBars settings"),function() launch() end,"primary")
    E.launch:ClearAllPoints()
    E.launch:SetPoint("CENTER",0,20)
    E.launchMoreAddons=ui.button(launcher,0,0,310,32,L("More Addons by Chev"),function()
        launch("moreAddons")
    end,"quiet",moreAddonsHelp)
    E.launchMoreAddons:ClearAllPoints()
    E.launchMoreAddons:SetPoint("TOP",E.launch,"BOTTOM",0,-8)
    E.category=Settings.RegisterCanvasLayoutCategory(launcher,"ChocolateBars")
    Settings.RegisterAddOnCategory(E.category)
end
function H.openEditor(id,layer,bar)
    if not E.panel then return end
    local needsOpen=not editorVisible()
    if needsOpen and InCombatLockdown() then
        H.feedback(L("Open ChocolateBars settings after combat."),false)
        return
    end
    -- A launcher click also repairs a stale anchor and brings an already
    -- shown window forward. Show() alone would skip the OnShow callback.
    if E.panel:IsShown() then fitWindow(E.panel) end
    if not id and not layer and not bar then
        goHome()
        if needsOpen then E.panel:Show() end
        E.panel:Raise()
        return
    end
    if id or layer then E.stance=nil end
    if id then closePopup(); E.page=nil; E.mappingOrigin=nil; selected(id); E.tab="controls" end
    if bar then
        E.page=nil; E.tab="bars"; E.barPage="style"; E.styleLayer=layer; E.mappingOrigin=nil
        E.widgetIndex=1
        local group=H.viewSettings(H.db.layout)
        local owner=H.barForLayer(group,layer)
        for i,w in ipairs(group.widgets) do
            if w==owner then E.widgetIndex=i end
            if w==bar then E.widgetIndex=i; break end
        end
        closePopup()
    elseif layer and not E.fingerLayer then E.layer=layer end
    if needsOpen then E.panel:Show() else refresh() end
    E.panel:Raise()
end
function H.openTipSettings(page)
    if page=="moreAddons" then return H.openMoreAddons() end
    H.openEditor()
    if not editorVisible() then return false end
    if E.globalPages[page] then
        E.globalSection=page
        refresh()
    else
        selectTab(page)
    end
    return true
end
function H.openGlobalSettings()
    H.openEditor()
end
