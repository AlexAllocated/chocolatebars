local _,H=...
local L=H.L
local ui=H.ui
local E={layer=1,tab="global",globalSection="appearance",widgetIndex=1,keys={},notice=""}
H.editor=E
local refresh
local pageTop=92
local sidebarWidth,detailWidth=258,390
local W,HEIGHT=720,pageTop+407

local deviceHelp=L("Choose a device for all bars. The keyboard views share mappings. Tartarus V2 and Pro share another set. Tartarus V2 Pro has its own mappings.")
local proHelp=L("Show 27 keys and a separate thumb bar. Open Setup guide for the V2 Pro bindings in Synapse 4.")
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
    copy=L("Pick an empty key or a stance key that inherits Default Base, then choose Apply copy. Both keys will have the source ability."),
    move=L("Pick an empty key or a stance key that inherits Default Base, then choose Apply move. Moving a stance override away restores Default Base on its source key."),
    swap=L("Pick a destination key and layer, then choose Apply swap. The source ability moves there. If you replace a mapped ability, its ability goes on your cursor. Click another key to place it or press Escape to discard it."),
}
local inputHelp=L("Capture the physical key, wheel direction or extra mouse button that WoW receives for this control. The captured input applies across its modifier layers and is shared across characters for this device family.")
local replaceHelp=L("Replacing a mapped ability puts it on your cursor, including an ability inherited from Default Base. Click another key to place it, right-click off the bar to discard it, or press Escape. Editing a stance keeps its Base mapping intact. Assigning an ability permanently clears the WoW shortcut on the same key and modifier combination. Restore that shortcut in WoW Keybindings if you want it back.")

local function anchor(f,parent,x,y,w,h)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    if w then f:SetSize(w,h) end
end
local function say(msg)
    E.notice=msg or ""
    if E.status then E.status:SetText(E.notice) end
end
local function editorVisible()
    return E.panel and E.panel:IsVisible() and SettingsPanel and SettingsPanel:IsVisible()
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
    C_Timer.After(3,function() if serial==E.toastVersion then E.toast:Hide() end end)
end
local function closePopup()
    if E.popup then E.popup:Hide() end
    if E.picker then E.picker:Hide() end
    if E.profileGuide then E.profileGuide:Hide() end
    if E.proGuide then E.proGuide:Hide() end
end
local function selected(id)
    local key=H.layouts[H.db.layout].byID[id]
    if key and key.fixedThumb then
        E.fingerLayer=E.fingerLayer or E.layer
        E.layer=1
    elseif E.fingerLayer then
        E.layer,E.fingerLayer=E.fingerLayer,nil
    end
    E.id=id; E.confirm=nil; say("")
end
local function saved(ok,why)
    say(ok and H.changed() or why); refresh()
end
function H.editorStance()
    if E.layer~=1 or E.fingerLayer then return 0 end
    if E.stance and E.stance~=0 and not H.stanceNames[E.stance] then E.stance=nil end
    return E.stance or H.currentStance()
end
local function drop(id)
    local ok,msg=H.receiveCursor(id,E.layer,H.editorStance())
    if ok then selected(id) end
    say(msg); refresh()
end
local function selectTab(tab)
    closePopup(); E.tab=tab; E.confirm=nil; E.transfer=nil; say(""); refresh()
end

local function themeSwatches(button,palette)
    if palette and not button.swatches then
        button.swatches={}
        for i,role in ipairs({"chocolateColor","wrapperColor","accent"}) do
            local chip=button:CreateTexture(nil,"ARTWORK")
            chip:SetSize(11,12)
            chip:SetPoint("RIGHT",-9-(3-i)*13,0)
            button.swatches[role]=chip
        end
    end
    if not button.swatches then return end
    for role,chip in pairs(button.swatches) do
        chip:SetShown(palette~=nil)
        if palette then chip:SetColorTexture(unpack(palette[role])) end
    end
end

local function menu(button,items,columns,overrideHeading)
    closePopup()
    if not E.popup then
        E.popup=CreateFrame("Button",nil,E.body); E.popup:SetAllPoints(); E.popup:SetFrameLevel(E.body:GetFrameLevel()+45)
        E.popup:SetScript("OnClick",closePopup)
        E.menuBox=ui.box(E.popup,0,0,232,40,"deep"); E.menuBox:SetClampedToScreen(true)
        E.menuRows={}
    end
    local box=E.menuBox
    box:ClearAllPoints()
    local groups=button.menuGroups
    columns=groups and #groups or columns or 1
    -- A cascading setting has one full-width parent choice above its explicit values.
    local firstValue=overrideHeading and 2 or 1
    local gridTop=groups and 28 or overrideHeading and 60 or 4
    local rows=groups and groups.rows or math.ceil((#items-firstValue+1)/columns)
    local h=gridTop+rows*27+4
    local side=(button.field or button==E.styleTarget or button==E.styleHost or button==E.widgetHome or button==E.stanceChoice) and "RIGHT" or "LEFT"
    local buttonBottom,bodyBottom=button:GetBottom(),E.body:GetBottom()
    local below=buttonBottom and bodyBottom and buttonBottom-bodyBottom
    if not below or below>=h+3 then
        box:SetPoint("TOP"..side,button,"BOTTOM"..side,0,-3)
    elseif E.body:GetHeight()-below-button:GetHeight()>=h+3 then
        box:SetPoint("BOTTOM"..side,button,"TOP"..side,0,3)
    else
        -- Keep taller flavor menus inside Settings when neither side has room.
        box:SetPoint("BOTTOM"..side,button,"BOTTOM"..side,0,4-below)
    end
    local width=button.field=="theme" and 252 or overrideHeading and button:GetWidth() or 218
    box:SetSize(width*columns,h)
    if groups then
        E.columnLabels=E.columnLabels or {}
        for i,name in ipairs(groups) do
            local label=E.columnLabels[i]
            if not label then
                label=ui.text(box,0,0,width-18,20,13,"muted"); E.columnLabels[i]=label
            end
            anchor(label,box,(i-1)*width+10,4,width-18,20)
            label:SetText(name)
        end
    end
    if E.columnLabels then
        for i,label in ipairs(E.columnLabels) do label:SetShown(groups~=nil and groups[i]~=nil) end
    end
    if overrideHeading then
        if not E.menuHeading then E.menuHeading=ui.text(box,10,41,300,18,12,"muted") end
        E.menuHeading:SetText(overrideHeading)
    end
    if E.menuHeading then E.menuHeading:SetShown(overrideHeading~=nil) end
    for i,item in ipairs(items) do
        local b=E.menuRows[i]
        if not b then
            b=ui.button(box,4,4+(i-1)*27,210,26,"",function(self) closePopup(); self.pick() end,"quiet")
            E.menuRows[i]=b
        end
        b:Label(item[1]); b.pick=item[2]; b:Tone(item[3]); ui.help(b,nil,item.help); b:Show()
        b:ClearAllPoints()
        local index=i-firstValue
        if index<0 then
            b:SetPoint("TOPLEFT",4,-4)
            b:SetSize(width*columns-8,36)
        else
            b:SetPoint("TOPLEFT",4+math.floor(index/rows)*width,-gridTop-(index%rows)*27)
            b:SetSize(width-8,26)
        end
        if button.field and not b.check then
            b.check=b:CreateTexture(nil,"OVERLAY")
            b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            b.check:SetSize(19,19); b.check:SetPoint("LEFT",3,0)
        end
        if b.check then b.check:SetShown(button.field~=nil and item[3]) end
        local inset=button.field and 25 or 6
        b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",inset,0)
        b.caption:SetPoint("BOTTOMRIGHT",item.palette and -52 or -6,item.detail and 16 or 0)
        b.caption:SetJustifyH((button.field or item.palette) and "LEFT" or "CENTER")
        if item.detail then
            if not b.detail then b.detail=ui.text(b,inset,18,260,16,12,"muted") end
            b.detail:SetText(item.detail)
        end
        if b.detail then b.detail:SetShown(item.detail~=nil) end
        themeSwatches(b,item.palette)
    end
    for i=#items+1,#E.menuRows do E.menuRows[i]:Hide() end
    E.popup:Show(); ui.refreshHelp()
end
local function deviceMenu(b)
    local items={}
    local function add(id,model)
        local layout=H.layouts[id]
        items[#items+1]={H.tartarusModels[model] or layout.name,function()
            if model then H.db.tartarusModel=model end
            if id==H.db.layout then refresh(); return end
            if H.layouts[H.db.layout].refill or layout.refill then E.transfer=nil end
            E.widgetIndex=1; E.styleLayer=nil
            H.db.layout=id; selected(layout.keys[1].id); saved(true)
        end,id==H.db.layout and (not model or model==H.db.tartarusModel),help=deviceChoices[layout.compact and "tartarus" or id]}
    end
    for _,id in ipairs(H.layoutOrder) do
        add(id,id=="tartarus" and "V2" or id=="tartarusPro" and "Pro" or nil)
    end
    menu(b,items)
end
local function layerMenu(b)
    local items={}
    for n,l in ipairs(H.layers) do
        local gesture=n==1 and L("when no modifier is held") or (H.F("while holding {1}",l.name))
        local purpose=L("Select a control on the diagram to edit its assignment on this layer.")
        items[#items+1]={l.name,function() E.layer=n; E.confirm=nil; say(""); refresh() end,n==E.layer,
            help=H.F("This layer is active {1}. {2}",gesture, purpose)}
    end
    menu(b,items)
end
local function stanceMenu(b)
    local function selectStance(id)
        E.stance=id; E.confirm=nil; say(""); refresh()
    end
    local items={{L("Follow current stance"),function() selectStance(nil) end,E.stance==nil,
        help=L("Edit the Base mappings for the stance or form you are currently in. The editor follows you when you change form.")},
        {L("Default Base"),function() selectStance(0) end,E.stance==0,
        help=L("Edit the Base abilities used outside a stance and inherited by any stance without its own assignment for that key.")}}
    for _,form in ipairs(H.stances) do
        items[#items+1]={form.name,function() selectStance(form.id) end,E.stance==form.id,
            help=H.F("Edit Base overrides for {1} without entering that stance. Unedited keys inherit Default Base. Modifier layers are shared across stances.",form.name)}
    end
    menu(b,items)
end
local transferLabels={
    copy={action=L("Copy assignment"),apply=L("Apply copy"),cancel=L("Cancel copy")},
    move={action=L("Move assignment"),apply=L("Apply move"),cancel=L("Cancel move")},
    swap={action=L("Swap assignment"),apply=L("Apply swap"),cancel=L("Cancel swap")},
}
local function startTransfer(kind)
    E.transfer={kind=kind,id=E.id,layer=E.layer,stance=H.editorStance()}
    say(H.F("Select the destination key and layer, then choose {1}.",transferLabels[kind].apply)); refresh()
end
local function assignedCells(id,r)
    if H.layouts[H.db.layout].byID[id].fixedThumb then return {{id,r and r[1] and 1}} end
    local cells={{id}}
    if r then
        local hasBase=r[1]
        for _,action in pairs(r.stances or {}) do if action then hasBase=true; break end end
        for n=1,#H.layers do
            if r[n] or (n==1 and hasBase) then cells[#cells+1]={id,n} end
        end
    end
    return cells
end
local function clearGroup(kind,stance)
    local confirm=kind..":"..E.layer..":"..stance
    if E.confirm~=confirm then E.confirm=confirm; say(L("Choose the same command again to confirm.")); return end
    E.confirm=nil
    local layout,inputs,records=H.current()
    local cells={}
    local device=layout.refill and layout or H.familyLayouts[layout.family]
    if kind=="layer" then
        for _,key in ipairs(device.keys) do
            local r=key.fixedThumb==H.layouts[H.db.layout].byID[E.id].fixedThumb and records[key.id]
            if r and stance==0 and r[E.layer] then cells[#cells+1]={key.id,E.layer}
            elseif r and r.stances and r.stances[stance]~=nil then
                cells[#cells+1]={key.id,r.stances[stance] and E.layer or nil}
            end
        end
    else cells=assignedCells(E.id,records[E.id]) end
    local _,msg=H.commitAssignments(cells,function()
        if kind=="layer" then
            for _,key in ipairs(device.keys) do
                local r=key.fixedThumb==H.layouts[H.db.layout].byID[E.id].fixedThumb and records[key.id]
                if r and stance~=0 then
                    if r.stances then r.stances[stance]=nil end
                elseif r then r[E.layer]=nil end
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
    if E.layer==1 and (record.move or record.replacedMovementInput and not record[1]) then
        items[#items+1]={L("Use WoW binding"),function() saved(H.setMovement(E.id,nil)) end,
            help=L("Release the saved ChocolateBars movement override on this control. The movement command currently assigned in WoW then controls the key.")}
    end
    if E.selectedAction and E.selectedAction.kind=="native" then
        if H.slotAssignment(E.selectedAction.id) then
            for _,kind in ipairs({"copy","move","swap"}) do
                items[#items+1]={transferLabels[kind].action,function() startTransfer(kind) end,help=transferHelp[kind]}
            end
        end
        items[#items+1]={L("Unbind WoW shortcut"),function()
            local _,msg=H.unbindLinkedCell(E.id,E.layer,stance); say(msg); refresh()
        end,help=L("Remove this key from WoW Keybindings. The action stays in its Blizzard bar slot.")}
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
            end,help=L("Remove the saved ability from this key on the selected layer. A previously cleared WoW shortcut must be reassigned in Keybindings to use it again.")}
        end
    end
    if stance~=0 then
        local override=record.stances and record.stances[stance]
        if override~=nil then
            items[#items+1]={L("Remove stance override"),function()
                local _,msg=H.assignAbility(E.id,1,nil,stance); say(msg); refresh()
            end,help=L("Restore the ability on Default Base for this key. The stance follows future changes to Default Base. If Base is empty, the key becomes empty.")}
        end
        if record[1] and override~=false then
            items[#items+1]={L("Leave empty in this stance"),function()
                local _,msg=H.assignAbility(E.id,1,false,stance); say(msg); refresh()
            end,help=L("Hide the Default Base ability on this key in the selected stance. Remove the stance override to use Default Base again.")}
        end
    end
    local layout=H.current()
    if layout.family=="keyboard" then
        items[#items+1]={L("Clear input binding"),function()
            local _,msg=H.commitAssignments(assignedCells(E.id,record),function() return H.map(E.id,nil) end)
            say(msg); refresh()
        end,help=L("Clear the account-wide physical input for this control across its layers. Its abilities stay assigned and can be clicked on the HUD. Capture an input to use them from the device again.")}
    end
    items[#items+1]={L("Reset this control"),function() clearGroup("control",stance) end,
        help=L("Choose twice to clear this control's assignments on every layer and stance in the current mapping scope, and remove any custom keyboard input. Other controls keep their assignments.")}
    items[#items+1]={E.fingerLayer and L("Clear thumb mappings") or stance~=0 and L("Reset this stance to Base") or L("Clear this layer"),function() clearGroup("layer",stance) end,
        help=E.fingerLayer and L("Choose twice to clear the thumb buttons and joystick assignments. Finger keys keep their mappings.") or stance~=0 and L("Choose twice to remove all overrides for this stance in the current device family and mapping scope. Its keys will inherit Default Base again.")
            or L("Choose twice to clear this layer's assignments across the current device family and mapping scope. For a keyboard, this includes both halves. Separate stance overrides are kept.")}
    menu(b,items)
end

local function cancelCapture()
    E.afterCapture=nil
    if E.capture then E.capture:EnableKeyboard(false); E.capture:Hide() end
end
H.cancelCapture=cancelCapture
local function capture()
    if H.current().family~="keyboard" then return end
    if InCombatLockdown() then say(L("Capture an input after combat.")); return end
    closePopup()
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
    E.captureHint:SetText(H.F("Use this input for {1}?",ui.controlName(H.layouts[H.db.layout].byID[E.id],H.layouts[H.db.layout].family)))
    E.confirmInput:Show(); E.retry:Show()
end
local function makeCapture()
    local c=CreateFrame("Frame",nil,E.body); E.capture=c
    c:SetAllPoints(); c:SetFrameLevel(E.body:GetFrameLevel()+55); c:EnableMouse(true); c:EnableMouseWheel(true)
    ui.rect(c,0,0,W,HEIGHT,"scrim")
    local card=ui.box(c,170,150,380,172,"deep")
    E.captureTitle=ui.text(card,18,18,344,37,21,"accent","","CENTER")
    E.captureHint=ui.text(card,18,60,344,40,13,"ink","","CENTER")
    ui.button(card,16,121,98,32,L("Cancel"),cancelCapture,"quiet",L("Close input capture and keep the previous physical input. The proposed key takes effect only after you choose Use this input."))
    E.retry=ui.button(card,121,121,108,32,L("Try again"),capture,nil,L("Discard the proposed signal and listen for another key, wheel direction or extra mouse button for this same control."))
    E.confirmInput=ui.button(card,236,121,128,32,L("Use this input"),function()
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

local function reservedHelp(modifier,move,fixed,replaceMove)
    if modifier then return H.F("{1} selects modifier layers across the device. Bind a different physical input to assign abilities to this control.",modifier) end
    if move and replaceMove then return L("Dropping an ability clears this key from the movement command in WoW. Your regular keyboard sends the same key. Any other shortcut for this movement stays bound.") end
    if move and fixed then return H.F("{1} is protected on the thumb bar with every modifier. Change movement in WoW Keybindings.",move[2]) end
    if move then return H.F("{1} is protected on Base. Select a modifier layer to assign an ability to this key, or change the movement shortcut in WoW Keybindings.",move[2]) end
end
local function keyHelp(key)
    local a,move=key.displayAction,key.displayMove
    local display=a and H.actionLabel(a) or move and move[2] or key.displayBinding and GetBindingName(key.displayBinding) or L("Empty")
    local subtext=H.keySpellSubtext(key)
    if subtext then display=display.." ("..subtext..")" end
    local detail=key.key.pair and H.diagonalHelp or reservedHelp(H.modKeys[key.input],move,key.key.fixedThumb,key.canReplaceMove)
    if H.draggableShortcut(key) then
        local help=L("Drag to move this WoW shortcut. Right-click off the bar to unbind it.")
        detail=detail and (help.." "..detail) or H.F("{1} Dropping an ability clears this WoW shortcut.",help)
    elseif not detail then
        detail=a and L("Drag to move this ability. If you replace a mapped ability, click another key to place the ability now on your cursor. Right-click off the layer to remove a dragged ability.")
            or L("Select this key to choose a mapping, or drop an ability here from your spellbook or action bar.")
        if key.displayBinding then detail=H.F("{1} Dropping an ability clears this WoW shortcut.",detail) end
    end
    local status=H.keyIndicatorText(key)
    if status then detail=status.."\n\n"..detail end
    return (key.key.fixedThumb and L("Thumb (all layers)") or H.layerName(key.displayLayer,key.displayStance)).." / "..display.."\n"..(key.key.pair and H.keypadInputLabel(key.key) or key.input or L("Input unbound")).."\n\n"..detail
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
    local wide=layout==H.layouts.ansi
    local width,height=wide and 704 or 408,wide and 217 or 295
    anchor(E.canvas,E.controls,0,0,width,height)
    E.canvasArt:SetSize(width,height)
    local deviceHeight=H.deviceHeight(layout)
    local fingerLayer=E.fingerLayer or E.layer
    local group=H.viewSettings(H.db.layout)
    local barIndex=H.barIndexForLayer(group,fingerLayer)
    local bar=group.widgets[barIndex]
    local fingerStance=E.fingerLayer and fingerLayer==1 and (E.stance or H.currentStance()) or stance
    local label=H.layerName(fingerLayer,fingerStance)
    if barIndex and #group.widgets>1 then
        local owner=H.widgetName(barIndex)
        label=fingerLayer==1 and fingerStance==0 and owner or (label.." ("..owner..")")
    end
    local side=H.wrapSide()
    local wrapped=H.db.barArtwork=="wrapped"
    local previewWidth=(wrapped and side~="left") and layout.wrapWidth or layout.width
    local headroom=wrapped and H.wrapperHeaderHeight or 0
    local bareHead=wrapped and 0 or bareMappingTitleHeight
    local units=math.min((width-22)/(previewWidth+(layout.family=="tartarus" and H.hasChocolateArtwork() and 2*H.samplerCuff or 0)),(height-18-bareHead)/(deviceHeight+headroom))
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
        ui.showDeviceLayer(E.thumbDeck,0)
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
                if H.hasDropPayload() then drop(self.key.id) else selected(self.key.id); refresh() end
            end)
            H.registerDragTarget(b,b)
            b:SetScript("OnReceiveDrag",function(self)
                if not H.dropAbilityOn(self) and H.hasDropPayload() then drop(self.key.id) end
            end)
            ui.help(b,function(key) return ui.controlName(key.key,H.layouts[H.db.layout].family) end,keyHelp)
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnDragStart",H.startAbilityDrag)
            b:SetScript("OnDragStop",H.finishAbilityDrag)
        end
        E.keys[i]=b
        local page,form=H.mappingPage(k.id,fingerLayer,fingerStance)
        b.input=inputs[k.id]; b.displayLayer=page; b.baked=H.hasChocolateArtwork()
        H.placeTile(b,deck,k,units,page)
        local r=records[k.id]
        b.displayStance=form
        b.displayAction=H.displayCellAction(r,page,form)
        H.paintAction(b,b.displayAction)
        H.styleTile(b,b.displayAction,H.cellMovement(r,page,form),k.id==E.id,false,H.cellBinding(r,page),r and r.canReplaceMove)
    end
    local fingerCount=keypad and #layout.refill.keys or #layout.keys
    for i=keypad and #layout.thumbBar.keys+1 or 1,#E.thumbKeys do E.thumbKeys[i]:Hide() end
    for i=fingerCount+1,#E.fingerKeys do E.fingerKeys[i]:Hide() end
    for i=#layout.keys+1,#E.keys do E.keys[i]=nil end
    if wide then
        anchor(E.inspector,E.controls,0,225,704,110)
        anchor(E.keyTitle,E.inspector,12,4,180,28)
        anchor(E.drop,E.inspector,12,38,284,54)
        anchor(E.choose,E.inspector,308,49,182,32)
        anchor(E.mapping,E.inspector,502,49,186,32)
        anchor(E.more,E.inspector,555,4,128,26)
        E.inputInfo:Hide()
    else
        anchor(E.inspector,E.controls,420,0,284,239)
        anchor(E.keyTitle,E.inspector,14,10,176,31)
        anchor(E.more,E.inspector,190,12,82,25)
        anchor(E.drop,E.inspector,14,53,256,54)
        anchor(E.choose,E.inspector,14,116,256,32)
        E.inputInfo:Show(); anchor(E.inputInfo,E.inspector,14,163,255,19)
        anchor(E.mapping,E.inspector,14,185,256,32)
    end
end

local function toggleRow(parent,y,title,fn,help)
    local width=parent:GetWidth()-32
    local button=ui.button(parent,16,y,width,30,"",fn,"quiet")
    ui.text(button,0,0,width-48,30,14,"ink",title)
    return ui.help(button,title,help)
end
local function slider(f,y,title,min,max,step,get,set,help,preview)
    local width=f:GetWidth()-32
    local label=ui.text(f,16,y,width-83,21,14,"ink",title)
    local value=ui.text(f,16+width-75,y,75,21,13,"accent","","RIGHT")
    local s=CreateFrame("Slider",nil,f)
    s:SetPoint("TOPLEFT",16,-y-25); s:SetSize(width,17); s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(min,max); s:SetValueStep(step); s:SetObeyStepOnDrag(true)
    ui.rect(s,0,7,width,2,"line"):SetAlpha(.65)
    local thumb=s:CreateTexture(nil,"ARTWORK"); thumb:SetSize(12,15); ui.paint(thumb,"SetColorTexture","accent"); s:SetThumbTexture(thumb)
    s:SetScript("OnValueChanged",function(_,v)
        value:SetText(("%d%%"):format(math.floor(v*100+.5)))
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
        s:SetValue(v); value:SetText(("%d%%"):format(math.floor(v*100+.5)))
        E.syncSliders=false
    end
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
    foil={L("Foil tab"),L("Point out the active bar with a folded silver tab. It hooks over the top wrapper even with the title hidden. On a bare bar it sits beside the visible title or points at the first key when the title is hidden. Hold or release a modifier to slide it along a snapped row. On separate bars it moves immediately. It also works with artwork off.")},
    print={L("Printed mark"),L("Print a solid diamond and underline beside the active layer name. Other visible bars have a hollow diamond. The shape works with every flavor and on bare title bars.")},
    glow={L("Animated bar glow"),L("A soft halo in the bar's flavor color follows the active key rows, with its upper edge just above the first row. Its brightness varies subtly. The halo slides between snapped bars as focus changes. It also works with minimal artwork. Enable Bar outline as well for a crisp border around the keys.")},
    outline={L("Bar outline"),L("Trace the active key rows in the bar's flavor color. The top edge runs just above the first playable row, below the wrapper and title. In a snapped group the outline slides to the active segment and fits its edges. It also works with titles hidden or artwork turned off.")},
    fade={L("Opacity fade"),L("Set inactive bars to the opacity chosen below. This combines with Global HUD opacity and each bar's own opacity. Fading resumes after the last HUD peel. Switching it off remembers the slider value.")},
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
    {"left",L("Left wrapped"),L("The default for every device. Keep the printed wrapper on the left end of each bar or snapped row.")},
    {"right",L("Right wrapped"),L("Keep the printed wrapper on the right end of each bar or snapped row, on every device.")},
    {"both",L("Both ends wrapped"),L("Keep paper on both outer ends of each bar or snapped row, joined by thin folds. The center peels open to reveal the keys.")},
    {"unwrapped",L("Unwrapped"),L("Keep the chocolate bar and its themed keycaps. The wrapper and foil roll come away.")},
    {"keycaps",L("Keycaps only"),L("Show each flavor's molded keycaps on a transparent bar. The chocolate between the caps breaks away with the wrapper.")},
    {"outlined",L("Outlined slots"),L("Trace the flavor's key shape around every slot. Empty slots stay transparent and keep their keybinding label.")},
    {"actions",L("Actions only"),L("Show mapped abilities and shortcuts on a transparent bar. Empty keys appear while arranging or carrying an ability.")},
}
-- Read and write the existing saved artwork and orientation together so older layouts keep their look.
local function selectedArtwork()
    if H.db.barArtwork=="wrapped" then return H.wrapSide() end
    return H.db.barArtwork
end
local function selectArtwork(choice)
    if choice=="left" or choice=="right" or choice=="both" then
        H.db.barArtwork,H.db.wrapSide="wrapped",choice
    else
        H.db.barArtwork,H.db.wrapSide=choice,nil
    end
end
local titleBarChoices={
    {"always",L("Always show"),L("Keep the layer title and the flavor, settings and Arrange buttons visible on each bar or snapped group.")},
    {"hover",L("Show on hover"),L("Reveal the title when your pointer is over the bar. Hover over any part of a snapped group to reach its shared buttons.")},
    {"hidden",L("Hide always"),L("Hide titles during play. Type /chocolatebars arrange to show them while editing.")},
}
local function modeRow(parent,y,label,choices,get,set,help)
    local title=ui.text(parent,16,y,166,30,14,"ink",label)
    local button=ui.button(parent,190,y,parent:GetWidth()-206,30,"",function(self)
        local rows={}
        for _,choice in ipairs(choices) do
            rows[#rows+1]={choice[2],function() set(choice[1]); saved(true) end,get()==choice[1],help=choice[3]}
        end
        menu(self,rows)
    end,"dropdown",help)
    ui.helpLabel(title,button)
    function button:RefreshLabel()
        local value=get()
        for _,choice in ipairs(choices) do
            if choice[1]==value then self:Label(choice[2]); return end
        end
    end
    return button,title
end
local function buildGlobal()
    E.globalPages={}; E.sectionButtons={}
    local sections={
        {"appearance",L("Appearance"),L("Choose the default flavor, artwork, title visibility and opacity for all bars.")},
        {"cues",L("Layer activity"),L("Choose how active and inactive layers look when you have multiple bars.")},
        {"actions",L("Action bars"),L("Control ChocolateBars, Blizzard action bars and spell rank upgrades.")},
        {"effects",L("Animation and sound"),L("Adjust wrapper peels, sounds and their volumes.")},
    }
    for i,section in ipairs(sections) do
        local id,title=section[1],section[2]
        local button=ui.button(E.global,4,4+(i-1)*37,sidebarWidth,32,title,function()
            closePopup(); E.globalSection=id; refresh()
        end,"section",section[3])
        E.sectionButtons[id]=button
        local page=CreateFrame("Frame",nil,E.global); anchor(page,E.global,282,0,422,366)
        E.globalPages[id]=page
        ui.text(page,16,2,detailWidth,31,19,"ink",title)
        ui.rect(page,16,40,detailWidth,1,"line"):SetAlpha(.32)
    end
    ui.rect(E.global,273,2,1,359,"line"):SetAlpha(.30)
    E.globalStyle=CreateFrame("Frame",nil,E.global); anchor(E.globalStyle,E.global,4,157,sidebarWidth,204)
    local art,effects,general,cues=E.globalPages.appearance,E.globalPages.effects,E.globalPages.actions,E.globalPages.cues
    E.patchNotes=ui.button(E.body,556,HEIGHT-36,152,30,L("Patch notes"),function() H.openReleaseNotes() end,"quiet",
        L("Read the latest ChocolateBars update, browse earlier releases and choose whether major or minor updates open at login."))
    E.enabled=toggleRow(general,55,L("ChocolateBars HUD"),function() H.db.enabled=not H.db.enabled; saved(true) end,
        L("Enable ChocolateBars and its input overrides. Turning it off restores Blizzard bar visibility and keeps your saved mappings."))
    E.nativeBars=modeRow(general,103,L("Blizzard action bars"),nativeBarChoices,
        function() return H.db.enabled and H.db.blizzardBarMode or "show" end,
        function(mode) H.db.blizzardBarMode=mode end,
        L("Choose which Blizzard action bars appear alongside ChocolateBars. Hide main bar keeps your extra bars available. Vehicle and possession controls stay available in every mode. Disabling ChocolateBars restores WoW's visibility settings."))
    E.arrangeMode=modeRow(general,151,L("Arrange mode"),arrangeChoices,
        function() return H.db.arrangeMode end,
        function(mode) H.db.arrangeMode=mode end,
        L("Choose what the padlock unlocks. Both modes let you drag abilities. Choose Abilities only to keep your bars in place."))
    E.rankUpgrade=toggleRow(general,199,L("Auto-upgrade spell ranks"),function()
        H.db.autoUpgradeRanks=not H.db.autoUpgradeRanks; saved(true)
    end,L("Use the highest rank you have learned on every ChocolateBars spell key. Turn this off to use the rank you originally mapped, such as a cheaper heal. If WoW replaces that rank entirely, the key always uses the highest learned rank. Applies across characters, layers and stances."))
    E.bg=modeRow(art,102,L("Bar artwork"),appearanceChoices,selectedArtwork,selectArtwork,
        L("Choose the finished look for every bar and layer. The chocolate bar styles show the full bar with your choice of wrapper. Minimal styles keep individual keycaps, outlined slots, or just mapped actions."))
    E.bg.field="artwork"
    E.bg.menuGroups={L("Chocolate bar"),L("Minimal styles"),rows=4}
    E.keyboardLayout,E.keyboardLayoutTitle=modeRow(art,258,L("Keyboard layout"),
        {{"QWERTY","QWERTY"},{"AZERTY","AZERTY"},{"QWERTZ","QWERTZ"},{"Dvorak","Dvorak"},{"Colemak","Colemak"}},
        function() return H.db.keyboardLayout end,
        function(preset)
            H.db.keyboardLayout=H.useKeyboardLayout(preset)
            E.transfer=nil
        end,
        L("Choose the letter arrangement for the full keyboard and both keyboard halves. Your spells stay on their assigned keys. The Tartarus uses its Synapse profile."))
    E.titleBars=modeRow(art,149,L("Title bars"),titleBarChoices,function() return H.db.titleBars end,
        function(mode) H.db.titleBars=mode end,
        L("Choose when to show titles and buttons. Wrapped bars keep their paper. Arrange always shows titles."))
    E.hudOpacitySlider=slider(art,202,L("Global HUD opacity"),0,1,.01,function() return H.db.hudOpacity end,H.setHUDOpacity,
        L("Adjust all ChocolateBars on this account. At 50%, a bar set to 80% appears at 40%, and inactive fading can dim it further. At 0%, bars still respond to clicks and keybindings. Wrapper peels briefly show the bars at full opacity."))
    E.inactiveCues={}
    local cueY=51
    for _,id in ipairs(H.inactiveCueOrder) do
        local option=cueLabels[id]
        E.inactiveCues[id]=toggleRow(cues,cueY,option[1],function()
            H.db.inactiveCues[id]=not H.db.inactiveCues[id]
            H.refreshInactiveCues(); refresh()
        end,H.F("{1} Applies when two or more HUD bars are visible.",option[2]))
        cueY=cueY+34
        if id=="fade" then
            E.inactiveSlider=slider(cues,cueY,L("Inactive bar opacity"),.2,1,.05,function() return H.db.inactive end,
                function(v) H.db.inactive=v; H.refreshInactiveCues() end,
                L("Choose how visible inactive bars are with Opacity fade enabled. At 100% they keep their usual opacity. Wrapper labels fade more gently so layer names stay readable."))
            cueY=cueY+56
        elseif id=="matte" then
            E.matteSlider=slider(cues,cueY,L("Matte intensity"),0,1,.01,function() return H.db.matteIntensity end,
                function(v) H.db.matteIntensity=v; H.refreshInactiveCues() end,
                L("Choose how much color and shine inactive chocolate and wrapper paper lose. At 0% they keep their original finish. At 100% they look fully desaturated. Spell icons and cooldowns keep their colors. Turning off Matte finish remembers this value."))
            cueY=cueY+56
        end
    end

    E.peelToggle=toggleRow(effects,55,L("Animate wrapper peels"),function()
        H.setWrapperAnimations(not H.db.wrapperAnimations); refresh()
    end,L("Hold the printed cover briefly, then peel it open on login or when its flavor or wrapper changes outside combat. Unwrapped sheds the sleeve. In Keycaps only the backing also breaks away. In Outlined slots and Actions only the chocolate caps go with it. All bars return to their usual opacity after the animation. Turn this off to show the keys immediately."))
    E.soundsToggle=toggleRow(effects,100,L("Play bar sounds"),function()
        H.setBarSounds(not H.db.soundEffects); refresh()
    end,L("Play the paper tear and the chocolate break and snap sounds through WoW's Sound Effects channel. Turning this off remembers both volume levels."))
    E.tearSlider=slider(effects,161,L("Wrapper tear volume"),0,1,.05,H.tearSliderValue,
        function(v) H.setBarVolume("tear",v) end,
        L("Set how loud the paper sounds as a wrapper begins to peel. The default is 50%. The lower half of the slider gives you finer control over quiet tears. Release the slider to listen. Zero silences the tear. Enable wrapper peels and bar sounds to use this control."),
        function() H.playBarSound("tear") end)
    E.breakSlider=slider(effects,231,L("Break and snap volume"),0,1,.05,function() return H.db.breakVolume end,
        function(v) H.setBarVolume("fracture",v) end,
        L("Set the volume for snapping bars together, breaking them apart, and snapping the spare chocolate off an unwrapped bar. Release the slider to hear the break. Zero silences both sounds. Enable bar sounds to use this control."),
        function() H.playBarSound("fracture") end)
end

local pageSize=4
local function selectedWidget()
    local group=H.viewSettings(H.db.layout)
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
    if E.tab=="global" then return nil,nil end
    local w,g=selectedWidget()
    if E.styleLayer and not H.ownsLayer(g,w,E.styleLayer) then E.styleLayer=nil end
    return w,E.styleLayer
end
local function styleMenu(button)
    local bar,layer=styleContext()
    local current,source=H.flavorValue(bar,layer)
    local scope=layer and "layer" or bar and "bar" or "defaults"
    local rows={}
    local function add(label,value,chosen,help,palette)
        rows[#rows+1]={label,function() H.setFlavor(bar,layer,value); refresh() end,
            chosen,help=help,palette=palette}
    end
    if bar then
        local parentBar
        if layer then parentBar=bar end
        local inherited,parentSource=H.flavorValue(parentBar,nil)
        local parent=layer and H.widgetName(E.widgetIndex) or L("Global")
        add(H.F("Inherit from {1}",parent),nil,source~=scope,H.F("Follow {1} automatically, including future changes.",parent),
            ui.flavorPalette(inherited))
        rows[1].detail=ui.flavorName(inherited)..(layer and parentSource=="defaults" and L(" (Global)") or "")
    end
    for _,choice in ipairs(ui.flavorChoices) do
        local palette=ui.themes[choice.id]
        if current==choice.id then palette=ui.flavorPalette(current) end
        add(choice.name,choice.id,source==scope and current==choice.id,choice.description,palette)
    end
    menu(button,rows,#rows>10 and 2 or 1,bar and (layer and L("Override for this layer") or L("Override for this bar")))
end
local function styleTargetMenu(button)
    local w,g=selectedWidget()
    local rows={{L("Whole bar"),function() chooseBar(E.widgetIndex) end,not E.styleLayer,
        help=L("Choose the flavor for this bar and every layer that inherits it.")}}
    for n,l in ipairs(H.layers) do
        if H.ownsLayer(g,w,n) then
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
    E.stylePane=CreateFrame("Frame",nil,d); anchor(E.stylePane,d,0,65,438,301)
    local pane=E.stylePane
    E.previewBox=ui.box(pane,14,0,410,104,"panel")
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
    local row=CreateFrame("Frame",nil,pane)
    local title=ui.text(row,0,0,80,36,14,"ink",L("Flavor"))
    row.title=title
    row.choice=ui.button(row,80,0,330,36,"",styleMenu,"dropdown")
    row.choice.field="theme"
    row.choice.caption:ClearAllPoints(); row.choice.caption:SetPoint("TOPLEFT",9,-1)
    row.choice.caption:SetSize(289,19); row.choice.caption:SetJustifyH("LEFT")
    row.source=ui.text(row.choice,9,19,289,16,12,"muted")
    ui.help(row.choice,L("Flavor"),function()
        local bar,layer=styleContext()
        local value,source=H.flavorValue(bar,layer)
        if not bar then return L("Choose the shared flavor for every bar and layer that inherits it.") end
        local parent=layer and H.widgetName(E.widgetIndex) or L("Global")
        local owner=source=="defaults" and "Global" or source=="bar" and H.widgetName(E.widgetIndex) or H.F("{1} layer",H.layers[layer].name)
        return H.F("{1} comes from {2}. Select Inherit from {3} to follow changes there. Choosing a specific value keeps it here, even if it matches the parent today.",ui.flavorName(value), owner, parent)
    end)
    ui.helpLabel(title,row.choice)
    E.flavorRow=row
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
    local wrapped=H.db.barArtwork=="wrapped"
    local row=E.flavorRow
    local value,source=H.flavorValue(bar,layer)
    local rowParent=bar and E.stylePane or E.globalPages.appearance
    if row:GetParent()~=rowParent then row:SetParent(rowParent) end
    if bar then
        local extra=layer and 58 or 86
        anchor(E.previewBox,E.stylePane,14,0,410,104+extra)
        anchor(E.targetLabel,E.stylePane,14,112+extra,80,27)
        anchor(E.styleTarget,E.stylePane,94,112+extra,330,27)
        anchor(E.hostLabel,E.stylePane,14,145+extra,80,25)
        anchor(E.styleHost,E.stylePane,94,145+extra,330,25)
        anchor(row,E.stylePane,14,(layer and 179 or 150)+extra,410,36)
        anchor(row.title,row,0,0,80,36); row.title:SetText(L("Flavor"))
        anchor(row.choice,row,80,0,330,36)
        anchor(row.choice.caption,row.choice,9,1,289,19)
    else
        anchor(row,rowParent,16,55,390,30)
        anchor(row.title,row,0,0,166,30); row.title:SetText(L("Default flavor"))
        anchor(row.choice,row,174,0,216,30)
        anchor(row.choice.caption,row.choice,9,0,177,30)
        anchor(E.previewBox,E.stylePane,0,0,E.globalStyle:GetWidth(),E.globalStyle:GetHeight())
    end
    ui.paint(E.previewBox,"SetBackdropBorderColor",bar and "line" or "deep")
    ui.paint(E.previewBox,"SetBackdropColor",bar and "panel" or "deep")
    row.source:SetShown(bar~=nil)
    E.targetLabel:SetShown(bar~=nil); E.styleTarget:SetShown(bar~=nil)
    E.styleTarget:Label(layer and H.F("{1} layer",H.layers[layer].name) or L("Whole bar"))
    E.hostLabel:SetShown(layer~=nil); E.styleHost:SetShown(layer~=nil)
    E.styleHost:Label(H.widgetName(E.widgetIndex)); E.styleHost:SetEnabled(layer~=1)
    row.choice:Label(ui.flavorName(value))
    local status=L("Global default")
    if layer and source~="layer" then
        status=H.F("Inherited from {1}{2}",H.widgetName(E.widgetIndex), (source=="defaults" and L(" (Global)") or ""))
    elseif bar and source=="defaults" then
        status=L("Inherited from Global")
    elseif bar then
        status=source=="layer" and L("Overridden on this layer") or L("Overridden on this bar")
    end
    row.source:SetText(status)
    local deck,art=E.previewDeck,E.previewArt
    if art.settings~=bar or art.previewLayer~=layer or art.layout~=layout then H.clearWrapperPeel(art) end
    art.settings,art.previewLayer=bar,layer
    -- The preview can replay the full wrapper even when automatic peels are off.
    local w,h=layout.wrapWidth*36,H.deviceHeight(layout,true)*36
    local headroom=H.wrapperHeaderHeight*36
    local head=wrapped and headroom or 0
    if H.db.titleBars=="hidden" and head==0 then headroom=0 end
    if attached then w=w+layout.thumbBar.width*36 end
    local cuffWidth=layout.family=="tartarus" and 2*H.samplerCuff*36 or 0
    local gutter=E.previewReplay:GetWidth()+4
    local scale=math.min((E.previewBox:GetWidth()-gutter-12)/(w+cuffWidth),(E.previewBox:GetHeight()-8)/(headroom+h))
    deck:SetSize(w,h); deck:SetScale(scale)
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
    local shown=layer or (bar and H.widgetHome(H.viewSettings(H.db.layout),bar)) or 1
    local stance=shown==1 and H.currentStance() or 0
    E.previewCaption:SetShown(head>0)
    local inset=((layout.seam or .30)+(E.previewArt.tornLeft and 1.05 or .14))*36
    anchor(E.previewCaption,deck,inset,-head+3,180,20)
    local printWidth=(E.previewArt.wrappedRight and layout.wrapWidth or (layout.seam or 0)+(layout.dockPitch or layout.width))*36
    H.fitWrapperTitle(E.previewCaption,H.layerName(shown,stance),printWidth-inset-(E.previewArt.tornRight and 36 or 8),head>0)
    local function paintKeys(keys,parent,pool,keyLayer,keyStance)
        for i,k in ipairs(keys) do
            local b=pool[i]
            if not b then b=H.makeTile(parent,false); b:EnableMouse(false); pool[i]=b end
            local r=records[k.id]
            b.input=inputs[k.id]; b.baked=H.hasChocolateArtwork(); b.displayLayer=keyLayer; b.displayStance=keyStance
            H.placeTile(b,parent,k,36,keyLayer)
            b.displayAction=H.displayCellAction(r,keyLayer,keyStance); H.paintAction(b,b.displayAction)
            H.styleTile(b,b.displayAction,H.cellMovement(r,keyLayer,keyStance),false,false,H.cellBinding(r,keyLayer),r and r.canReplaceMove)
        end
        for i=#keys+1,#pool do pool[i]:Hide() end
    end
    paintKeys(layout.keys,deck,E.previewKeys,shown,stance)
    if attached then paintKeys(layout.thumbBar.keys,thumbDeck,E.previewThumbKeys,1,0) end
    previewTitles(E.previewBox:IsMouseOver())
    H.refreshWrapperPeel(art,appearanceEdit)
end

local function guideOverlay()
    local overlay=CreateFrame("Button",nil,E.body)
    overlay:SetAllPoints(); overlay:SetFrameLevel(E.body:GetFrameLevel()+45)
    overlay:SetScript("OnClick",closePopup)
    return overlay
end

local function showProGuide()
    closePopup()
    if not E.proGuide then
        E.proGuide=guideOverlay()
        local card=ui.box(E.proGuide,63,80,594,304,"deep"); card:EnableMouse(true)
        local model=H.layouts.tartarusV2Pro
        ui.text(card,16,10,562,30,19,"accent",H.F("{1} setup",model.name))
        ui.text(card,16,46,562,44,14,"ink",L("In Synapse 4, start with the default keymap. Change only these controls, in the order shown."))
        local function line(i,label,inputs)
            local y=94+(i-1)*39
            ui.rect(card,16,y,562,1,"line")
            ui.text(card,16,y+2,315,35,14,"ink",label)
            ui.text(card,336,y+2,242,35,14,"accent",inputs,"RIGHT")
        end
        local function signals(ids)
            local values={}
            for i,id in ipairs(ids) do values[i]=model.byID["K"..id].profileInput end
            return table.concat(values," / ")
        end
        line(1,"7 / 13 / 19 / 24",signals({7,13,19,24}))
        line(2,L("Side buttons 28–30, top to bottom"),signals({28,29,30}))
        line(3,L("Thumbstick press (31)"),signals({31}))
        line(4,L("Thumbstick directions"),L("4-way, arrow keys"))
        ui.button(card,458,264,120,27,L("Done"),closePopup,"quiet",L("Close the setup guide and return to ChocolateBars settings."))
    end
    E.proGuide:Show()
end

local function showProfileGuide()
    if H.db.layout=="tartarusV2Pro" then return showProGuide() end
    local model=H.db.tartarusModel
    if not model then deviceMenu(E.device); return end
    closePopup()
    if not E.profileGuide then
        local overlay=guideOverlay()
        E.profileGuide=overlay
        local card=ui.box(overlay,63,119,594,222,"deep"); card:EnableMouse(true)
        E.profileTitle=ui.text(card,16,8,562,30,19,"accent")
        ui.text(card,16,42,562,42,14,"ink",L("Press Ctrl+C and paste the link into your browser. In Razer Synapse 4, open your keypad, choose Import from the profile menu, then select ChocolateBars."))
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
        ui.button(card,458,183,120,27,L("Done"),closePopup,"quiet",L("Close the setup guide and return to ChocolateBars settings."))
    end
    local file="ChocolateBars-Tartarus-"..model..".synapse4"
    E.profileTitle:SetText(H.F("{1} setup",H.tartarusModels[model]))
    E.profilePath:SetText("Interface/AddOns/chocolatebars/profiles/"..file)
    E.profileLink.url="https://github.com/AlexAllocated/chocolatebars/raw/refs/heads/main/profiles/"..file
    E.profileLink:SetText(E.profileLink.url)
    E.profileGuide:Show(); E.profileLink:SetFocus(); E.profileLink:HighlightText()
end

local function buildWidgets()
    local f=E.widgets
    local list=ui.box(f,0,0,256,366,"deep")
    local d=ui.box(f,266,0,438,366,"deep"); E.widgetDetails=d
    ui.text(list,12,10,120,28,16,"accent",L("Your bars"))
    ui.rect(list,12,44,232,1,"line")
    E.widgetAdd=ui.button(list,148,12,96,25,L("Add bar"),function()
        H.addWidget(H.db.layout); local message=H.changed()
        chooseBar(#H.viewSettings(H.db.layout).widgets,nil,"layout"); say(message)
    end,"quiet",L("Add a bar for this device. Choose the layers it should display, then place it in Edit Mode."))
    E.widgetRows={}
    for i=1,pageSize do
        local row=ui.button(list,12,52+(i-1)*46,232,42,"",function(self) chooseBar(self.index) end,"quiet")
        row.caption:ClearAllPoints(); row.caption:SetPoint("TOPLEFT",8,-1); row.caption:SetSize(216,19); row.caption:SetJustifyH("LEFT")
        row.summary=ui.text(row,8,20,216,19,12,"muted"); E.widgetRows[i]=row
    end
    E.widgetPrev=ui.button(list,12,321,109,27,L("Previous"),function()
        chooseBar(math.max(1,E.widgetIndex-pageSize))
    end,nil,L("Show the previous group of bars on this device."))
    E.widgetNext=ui.button(list,135,321,109,27,L("Next"),function()
        local _,g=selectedWidget(); chooseBar(math.min(#g.widgets,E.widgetIndex+pageSize))
    end,nil,L("Show the next group of bars on this device."))
    local modes={{"attached",L("Attached right")},{"detached",L("Detached")},{"hidden",L("Hidden")}}
    E.thumbMode=ui.button(list,12,280,232,25,L("Thumb bar"),function(button)
        local choices={}
        for _,entry in ipairs(modes) do
            choices[#choices+1]={entry[2],function() say(H.setThumbMode(entry[1])); refresh() end,entry[1]==H.thumbMode()}
        end
        menu(button,choices)
    end,"dropdown",L("The thumb bar keeps the same controls across layers and stances. Attach it on the right, move it separately or hide it without disabling its inputs. Position is saved per Edit Mode profile."))
    E.wheelToggle=ui.button(list,12,307,232,25,L("Show keypad wheel"),function()
        local group=H.viewSettings(H.db.layout)
        group.wheel=group.wheel==false
        saved(true)
    end,"quiet",L("Hide the wheel to narrow the bar and free F6, F7 and F8. Show it again to restore your wheel mappings."))
    ui.text(E.wheelToggle,6,0,176,25,14,"ink",L("Show keypad wheel"))
    E.thumbModeLabels={}
    for _,entry in ipairs(modes) do E.thumbModeLabels[entry[1]]=entry[2] end
    E.widgetTitle=ui.text(d,14,4,250,28,18,"accent")
    E.styleScope=ui.text(d,260,7,163,22,12,"muted","","RIGHT")
    E.stylePage=ui.button(d,14,34,151,25,L("Appearance"),function() chooseBar(E.widgetIndex,E.styleLayer) end,"quiet",
        L("Preview this bar and change its appearance or customize a layer."))
    E.layoutPage=ui.button(d,171,34,212,25,L("Layers & placement"),function() chooseBar(E.widgetIndex,nil,"layout") end,"quiet",
        L("Assign layers, select the resting layer, adjust size and opacity, or move the bar in Edit Mode."))
    buildStyle(d)
    local layout=CreateFrame("Frame",nil,d); E.layoutPane=layout; anchor(layout,d,0,65,438,301)
    E.widgetLayerLabel=ui.text(layout,14,0,290,21,14,"ink",L("Layers on this bar"))
    E.widgetRemove=ui.button(layout,325,0,99,22,L("Remove bar"),function()
        local _,g=selectedWidget(); H.removeWidget(g,E.widgetIndex); local message=H.changed(); chooseBar(1); say(message)
    end,"quiet",L("Remove this display and return its layers to the Base bar. Their assignments and layer styles are preserved."))
    E.widgetLayers={}
    for n,layer in ipairs(H.layers) do
        local b=ui.button(layout,14+((n-1)%2)*207,27+math.floor((n-1)/2)*23,202,21,layer.name,function()
            local w,g=selectedWidget()
            if H.toggleWidgetLayer(g,w,n) then saved(true) end
        end,"quiet",function()
            local w,g=selectedWidget()
            if n==1 then return L("Base always belongs to the Base bar and appears there without a modifier.") end
            if w==g.widgets[1] then return H.F("Layers without another bar appear here. Select {1} to return it to the Base bar.",layer.name) end
            return H.F("Select {1} to display it here. Deselect it to return it to the Base bar.",layer.name)
        end)
        b.check=b:CreateTexture(nil,"ARTWORK"); b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.check:SetSize(17,17); b.check:SetPoint("LEFT",6,0)
        b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",28,0); b.caption:SetPoint("BOTTOMRIGHT",-4,0); b.caption:SetJustifyH("LEFT")
        E.widgetLayers[n]=b
    end
    local label=ui.text(layout,14,124,139,25,14,"ink",L("Resting layer"))
    E.widgetHome=ui.button(layout,159,124,265,25,"",function(button)
        local w,g=selectedWidget()
        local items={}
        for n,l in ipairs(H.layers) do
            if H.ownsLayer(g,w,n) then items[#items+1]={l.name,function() w.home=n; saved(true) end,n==w.home,
                help=H.F("Display {1} when another bar owns the active layer.",l.name)} end
        end
        menu(button,items)
    end,"dropdown",L("Choose the layer shown while another bar owns the active modifier combination. Mouse clicks and drops use the layer shown."))
    ui.helpLabel(label,E.widgetHome)
    E.viewSliders=CreateFrame("Frame",nil,layout); anchor(E.viewSliders,layout,0,153,345,93)
    E.widgetSliders={slider(E.viewSliders,0,L("Bar size"),H.minViewScale,H.maxViewScale,H.viewScaleStep,
        function() local w=selectedWidget(); return H.viewScale(w) end,
        function(v) local w=selectedWidget(); H.setViewScale(w,v) end,
        L("Scale the bar, its icons, key labels and cooldowns in the active Edit Mode profile. Snapped bars resize together.")),
        slider(E.viewSliders,45,L("Bar opacity"),.3,1,.05,function() local w=selectedWidget(); return w.opacity end,
        function(v) local w=selectedWidget(); w.opacity=v; H.applyAppearance() end,
        L("Set this bar's opacity on every layer. Global HUD opacity and inactive fading in Global can dim it further. Wrapper peels briefly bring every bar to full opacity."))}
    E.widgetMove=ui.button(layout,14,258,200,29,L("Move in Edit Mode"),function() local w=selectedWidget(); H.openEditMode(w) end,"primary",
        L("Open the current Edit Mode profile and select this bar. Drag to move it or snap it to another bar. Size and position are saved with the profile."))
    ui.button(layout,221,258,203,29,L("Reset bar positions"),function() H.resetEditPositions(); saved(true) end,nil,
        L("Return every bar on this device to its default position in the active Edit Mode profile. Sizes and key mappings are preserved."))
end

local function refreshWidgets(layout,inputs,records,appearanceEdit)
    local w,g=selectedWidget()
    local start=math.floor((E.widgetIndex-1)/pageSize)*pageSize
    local keypad=layout.family=="tartarus"
    local wheel=H.layouts[H.db.layout].compact~=nil
    E.thumbMode:SetShown(keypad); E.wheelToggle:SetShown(wheel)
    if wheel then ui.toggle(E.wheelToggle,g.wheel~=false,true) end
    local navY=wheel and 335 or 321
    anchor(E.widgetPrev,E.widgetPrev:GetParent(),12,navY,109,27)
    anchor(E.widgetNext,E.widgetNext:GetParent(),135,navY,109,27)
    if keypad then E.thumbMode:Label(H.F("Thumb bar / {1}",E.thumbModeLabels[H.thumbMode()])) end
    for i,row in ipairs(E.widgetRows) do
        local index=start+i
        local item=g.widgets[index]
        row:SetShown(item~=nil)
        if item then
            row.index=index; row:Label(H.widgetName(index)); row:Tone(index==E.widgetIndex)
            local brief,help=H.widgetLayers(g,item)
            row.summary:SetText(brief); ui.help(row,H.widgetName(index),help)
        end
    end
    E.widgetPrev:SetShown(start>0); E.widgetNext:SetShown(start+pageSize<#g.widgets)
    E.widgetTitle:SetText(H.widgetName(E.widgetIndex))
    styleContext()
    E.styleScope:SetText(E.styleLayer and L("Layer across devices") or L("This device"))
    local manage=E.barPage=="layout"
    E.stylePage:Tone(not manage); E.layoutPage:Tone(manage)
    if E.stylePane:GetParent()~=E.widgetDetails then E.stylePane:SetParent(E.widgetDetails) end
    anchor(E.stylePane,E.widgetDetails,0,65,438,301)
    E.stylePane:SetShown(not manage); E.layoutPane:SetShown(manage)
    if not manage then refreshStyle(layout,inputs,records,appearanceEdit); return end
    local base=w==g.widgets[1]
    E.widgetRemove:SetShown(not base); E.widgetRemove:SetEnabled(not base)
    E.widgetLayerLabel:SetText(base and L("Base and unassigned layers") or L("Layers on this bar"))
    for n,b in ipairs(E.widgetLayers) do
        local owned=H.ownsLayer(g,w,n)
        b:Tone(owned); b:SetEnabled(n~=1 and (not base or not owned)); b.check:SetShown(owned)
    end
    local home=H.widgetHome(g,w)
    E.widgetMove:SetEnabled(home~=nil and H.db.enabled)
    E.widgetHome:SetEnabled(not base and home~=nil)
    E.widgetHome:Label(home and H.layers[home].name or L("Choose layers"))
    for _,sync in ipairs(E.widgetSliders) do sync() end
end

local function build(panel)
    local root=CreateFrame("Frame",nil,panel); E.body=root; E.frame=panel
    root:SetPoint("TOP",panel,"TOP",0,-4); root:SetSize(W,HEIGHT)
    ui.rect(root,0,0,W,HEIGHT,"panel")
    ui.image(root,"Panel",0,0,W,HEIGHT,"BORDER"):SetAlpha(.08)
    ui.paint(ui.image(root,"Mark",12,5,34,34),"SetVertexColor","accent")
    ui.text(root,55,4,325,36,23,"ink","ChocolateBars")
    E.profileHint=ui.text(root,382,8,176,27,13,"muted",L("Requires Synapse 4"),"RIGHT")
    E.getProfile=ui.button(root,568,8,142,27,"",showProfileGuide,"quiet",function()
        return H.db.layout=="tartarusV2Pro" and proHelp or L("Tartarus requires its ChocolateBars input profile in Razer Synapse 4. Open the guide to copy the model's download link or find the file included with the addon.")
    end)

    local rowY,rowHeight=45,32
    -- The device field spans the sidebar. The tabs span the detail heading below it.
    local tabX,tabGap=306,6
    local tabWidth=(detailWidth-2*tabGap)/3
    E.device=ui.button(root,12,rowY,sidebarWidth,rowHeight,"",deviceMenu,"dropdown")
    E.device.caption:ClearAllPoints()
    E.device.caption:SetPoint("TOPLEFT",15,0); E.device.caption:SetPoint("BOTTOMRIGHT",-28,0)
    E.device.caption:SetJustifyH("LEFT"); E.device.caption:SetWordWrap(false)
    ui.help(E.device,L("Input device"),deviceHelp)
    E.globalTab=ui.button(root,tabX,rowY,tabWidth,rowHeight,L("Global"),function() selectTab("global") end,"tab",L("Choose the default flavor and artwork for your bars, adjust visibility and activity cues, and set animation and sound preferences."))
    E.widgetTab=ui.button(root,tabX+tabWidth+tabGap,rowY,tabWidth,rowHeight,L("Bars"),function() selectTab("bars") end,"tab",L("Preview individual bars, assign their layers and arrange them for the selected device."))
    E.controlTab=ui.button(root,tabX+2*(tabWidth+tabGap),rowY,tabWidth,rowHeight,L("Key mappings"),function() selectTab("controls") end,"tab",L("Select a key, layer and stance to assign spells or WoW bindings. Choose how this character shares assignments across specs and loadouts."))
    ui.rect(root,8,pageTop-9,704,1,"line")
    local selectors=CreateFrame("Frame",nil,root); E.controlSelectors=selectors
    anchor(selectors,root,0,pageTop,720,30)
    local scopeLabel=ui.text(selectors,10,0,65,28,13,"muted",L("Mappings"))
    E.scope=ui.button(selectors,80,0,217,30,"",scopeMenu,"dropdown")
    ui.help(E.scope,L("Mapping scope"),function()
        local id=H.char.mappingScope or "shared"
        return H.F("{1} is selected. {2} Physical input bindings are shared account-wide.",H.scopeNames[id], scopeHelp[id])
    end)
    ui.helpLabel(scopeLabel,E.scope)
    local layerLabel=ui.text(selectors,320,0,48,28,13,"muted",L("Layer"))
    E.layerChoice=ui.button(selectors,372,0,180,30,"",layerMenu,"dropdown")
    ui.help(E.layerChoice,L("Layer"),L("Choose the modifier combination to edit. Base uses the unmodified input. For example, assigning Shift+F changes what F does while Shift is held."))
    ui.helpLabel(layerLabel,E.layerChoice)
    E.stanceChoice=ui.button(selectors,559,0,149,30,"",stanceMenu,"dropdown")
    ui.help(E.stanceChoice,L("Stance"),L("Choose the Base assignments to edit for this character. Follow the current form, edit Default Base, or select a learned stance. Modifier layers use the same assignments in every stance."))
    E.assigned=ui.text(selectors,559,0,149,30,12,"muted","","RIGHT")
    E.controls=CreateFrame("Frame",nil,root); anchor(E.controls,root,8,pageTop+41,704,336)
    E.widgets=CreateFrame("Frame",nil,root); anchor(E.widgets,root,8,pageTop,704,366)
    E.global=CreateFrame("Frame",nil,root); anchor(E.global,root,8,pageTop,704,366)
    E.canvas=ui.box(E.controls,0,0,408,295,"deep")
    H.registerDragSurface(E.canvas)
    E.canvasArt=ui.image(E.canvas,"Panel",0,0,408,295,"BACKGROUND"); E.canvasArt:SetAlpha(.10)
    E.fingerKeys,E.thumbKeys={},{}
    E.thumbDeck=CreateFrame("Frame",nil,E.canvas); ui.registerDevice(E.thumbDeck); E.thumbArt=H.makeDeviceArt(E.thumbDeck)
    E.deck=CreateFrame("Frame",nil,E.canvas); ui.registerDevice(E.deck); E.art=H.makeDeviceArt(E.deck)
    E.mappingTitle=makeMappingTitle(E.deck)
    E.mappingThumbTitle=makeMappingTitle(E.thumbDeck)
    E.inspector=ui.box(E.controls,420,0,284,295,"deep")
    E.keyTitle=ui.text(E.inspector,14,10,175,31,20,"accent")
    E.more=ui.button(E.inspector,190,12,82,25,L("Options"),more,"quiet",L("Manage the selected key. Available actions depend on its assignment and stance. Open this menu to copy, move, swap, remove, reset or choose its temporary vehicle slot."))
    E.drop=CreateFrame("Button",nil,E.inspector,"BackdropTemplate"); ui.surfaceFrame(E.drop,"surface")
    H.registerDragTarget(E.drop,E.drop)
    H.registerDragSurface(E.drop)
    E.drop:SetScript("OnReceiveDrag",function(self)
        if not H.dropAbilityOn(self) and H.hasDropPayload() then drop(E.id) end
    end)
    E.drop:RegisterForDrag("LeftButton")
    ui.help(E.drop,L("Selected assignment"),function()
        if E.assignmentBlock then return E.assignmentBlock end
        if InCombatLockdown() then return L("Assign an ability after combat. The selected key keeps its current mapping while you fight.") end
        return H.F("Drop an ability from your spellbook or action bar here, or click to browse mappings for the selected key and layer. {1}",replaceHelp)
    end)
    E.drop:SetScript("OnClick",function(self)
        if H.dropAbilityOn(self) then return end
        if H.hasDropPayload() then drop(E.id) else H.openMappingPicker() end
    end)
    E.dropIcon=ui.image(E.drop,"Mark",8,8,36,36)
    E.dropName=ui.text(E.drop,52,5,142,26,14,"ink")
    E.dropHint=ui.text(E.drop,52,29,148,19,11,"muted")
    E.choose=ui.button(E.inspector,14,116,256,32,L("Choose Mapping"),function()
        if E.transfer then
            local t=E.transfer
            if t.id==E.id and t.layer==E.layer and t.stance==H.editorStance() then say(L("Select a different destination.")); return end
            local ok,why=H.transferAbility(t.id,t.layer,E.id,E.layer,t.kind,t.stance,H.editorStance())
            if ok then E.transfer=nil end
            say(why); refresh()
        else H.openMappingPicker() end
    end,"primary",function()
        if E.assignmentBlock then return E.assignmentBlock end
        if E.transfer then return transferHelp[E.transfer.kind] end
        if InCombatLockdown() then return L("Open Choose Mapping after combat to assign a spell, macro, bag item, collection action or WoW key binding.") end
        return H.F("Browse spells, macros, bag items, collection actions and WoW key bindings for the selected key and layer. {1}",replaceHelp)
    end)
    E.inputInfo=CreateFrame("Frame",nil,E.inspector)
    E.inputInfo:SetMouseMotionEnabled(true)
    E.inputLabel=ui.text(E.inputInfo,0,0,255,19,12,"muted",L("Physical input"))
    E.mapping=ui.button(E.inspector,14,185,256,32,L("Bind input"),capture)
    ui.help(E.mapping,L("Physical input"),function()
        return InCombatLockdown() and H.F("{1} Capture is available after combat.",inputHelp) or inputHelp
    end)
    ui.help(E.inputInfo,L("Physical input"),function()
        return H.current().refill and L("The ChocolateBars Synapse profile sends this input to WoW. Your regular keyboard and equivalent keypad inputs share the same bindings.") or inputHelp
    end)
    E.status=ui.text(root,12,HEIGHT-31,696,28,12,"muted")
    buildGlobal(); buildWidgets(); makeCapture()
    E.ready=true
end
local function resizePanel(_,width,height)
    if not E.ready then return end
    E.body:SetScale(math.min(1.18,math.max(.1,(width-8)/W),math.max(.1,(height-8)/HEIGHT)))
end
refresh=function(appearanceEdit)
    if not E.ready or not E.panel:IsShown() then return end
    if E.tab=="controls" or E.tab=="bars" and E.barPage=="layout" then H.clearWrapperPeel(E.previewArt) end
    local layout,inputs,records=H.current()
    local k=layout.byID[E.id] or layout.keys[1]; E.id=k.id
    E.controlSelectors:SetShown(E.tab=="controls"); E.controls:SetShown(E.tab=="controls"); E.global:SetShown(E.tab=="global"); E.widgets:SetShown(E.tab=="bars")
    E.controlTab:Tone(E.tab=="controls"); E.globalTab:Tone(E.tab=="global"); E.widgetTab:Tone(E.tab=="bars")
    E.device:Label(H.deviceName(layout)); E.scope:Label(H.scopeNames[H.char.mappingScope or "shared"]); E.layerChoice:Label(k.fixedThumb and L("Thumb (all layers)") or H.layers[E.layer].name); E.layerChoice:SetEnabled(not k.fixedThumb)
    inputs=H.effectiveInputs(layout,inputs,records)
    local resolved=H.resolveRecords(layout,inputs,records)
    local stance=H.editorStance()
    local chooseStance=E.tab=="controls" and not k.fixedThumb and E.layer==1 and #H.stances>0
    E.stanceChoice:SetShown(chooseStance); E.assigned:SetShown(not chooseStance)
    E.stanceChoice:Label(H.stanceNames[stance] or L("Default Base"))
    local used=0
    for _,key in ipairs(layout.keys) do local r=resolved[key.id]; if r and (H.cellMovement(r,E.layer,stance) or H.cellAction(r,E.layer,stance) or H.cellBinding(r,E.layer)) then used=used+1 end end
    E.assigned:SetText(H.F("{1} / {2} assigned",used, #layout.keys))
    if E.tab=="controls" then
        updateCanvas(layout,inputs,resolved,stance)
        local r=resolved[k.id]
        local a=H.displayCellAction(r,E.layer,stance)
        local move=H.moves[H.cellMovement(r,E.layer,stance)]
        E.drop.key,E.drop.fixedLayer,E.drop.displayStance=k,E.layer,stance
        E.selectedAction=a
        local binding=H.cellBinding(r,E.layer)
        local modifier=H.modKeys[inputs[k.id]]
        local replaceMove=r and r.canReplaceMove
        local reserved=k.pair or modifier or (move and not replaceMove)
        E.assignmentBlock=k.pair and H.diagonalHelp or reservedHelp(modifier,move,k.fixedThumb,replaceMove)
        E.keyTitle:SetText(ui.controlName(k,layout.family))
        E.choose:SetEnabled(not reserved); E.drop:SetEnabled(not reserved)
        E.dropName:SetText(a and H.actionLabel(a) or move and move[2] or binding and GetBindingName(binding) or modifier and L("Modifier") or k.pair and L("Thumbstick diagonal") or L("Drop an ability"))
        local hint=k.fixedThumb and L("Shared by all layers and stances") or a and H.layers[E.layer].name or L("From your bar or spellbook")
        if stance~=0 then
            local variant=r and r.stances and r.stances[stance]
            hint=variant==false and L("Empty in this stance") or variant and L("Stance override") or L("Uses default Base")
        end
        E.dropHint:SetText(k.pair and L("Both arrow directions together") or move and (replaceMove and L("Drop to replace movement") or L("Movement protected")) or (a and a.kind=="native") and L("Linked to WoW action bar") or binding and L("Drop to replace shortcut") or modifier and L("All modifier layers") or hint)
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
            page:SetShown(id==E.globalSection); E.sectionButtons[id]:Tone(id==E.globalSection)
        end
        E.stylePane:Show()
        refreshStyle(layout,inputs,resolved,appearanceEdit)
        E.keyboardLayout:SetShown(layout.family=="keyboard")
        E.keyboardLayoutTitle:SetShown(layout.family=="keyboard")
        E.keyboardLayout:RefreshLabel()
        E.bg:RefreshLabel(); E.titleBars:RefreshLabel()
        E.hudOpacitySlider()
        ui.toggle(E.enabled,H.db.enabled,true)
        ui.toggle(E.rankUpgrade,H.db.autoUpgradeRanks,true)
        E.nativeBars:SetEnabled(H.db.enabled)
        E.nativeBars:RefreshLabel(); E.arrangeMode:RefreshLabel()
        for _,id in ipairs(H.inactiveCueOrder) do ui.toggle(E.inactiveCues[id],H.db.inactiveCues[id],true) end
        E.matteSlider(H.db.inactiveCues.matte)
        E.inactiveSlider(H.db.inactiveCues.fade)
        ui.toggle(E.peelToggle,H.db.wrapperAnimations,true)
        ui.toggle(E.soundsToggle,H.db.soundEffects,true)
        E.tearSlider(H.db.soundEffects and H.db.wrapperAnimations)
        E.breakSlider(H.db.soundEffects)
    end
    local keypadSetup=layout.family=="tartarus"
    E.profileHint:SetShown(keypadSetup); E.getProfile:SetShown(keypadSetup)
    E.patchNotes:SetShown(E.tab=="global")
    E.status:SetWidth(E.tab=="global" and 528 or 696)
    if keypadSetup then
        local model=H.db.tartarusModel
        E.getProfile:Label(layout.model and L("Setup guide") or model and (H.F("Get {1} profile",model)) or L("Choose model"))
    end
    E.status:SetText(E.notice~="" and E.notice or (E.tab=="controls" and L("Drag an ability to move it, or select a key to choose its mapping.") or ""))
    ui.refreshHelp()
end
H.refreshEditor=refresh
function H.registerEditor()
    local panel=CreateFrame("Frame"); E.panel=panel
    panel:SetScript("OnShow",function(self)
        if not E.body then build(self) end
        resizePanel(self,self:GetWidth(),self:GetHeight())
        refresh()
    end)
    panel:SetScript("OnSizeChanged",resizePanel)
    panel:SetScript("OnHide",function()
        if E.previewArt then H.clearWrapperPeel(E.previewArt) end
        cancelCapture(); closePopup(); E.transfer=nil
        if not H.displacedAbility(H.cursorPayload()) then H.cancelAbilityDrag() end
    end)
    E.category=Settings.RegisterCanvasLayoutCategory(panel,"ChocolateBars")
    Settings.RegisterAddOnCategory(E.category)
end
local function openEditor(id,layer,bar,globalSettings)
    if not E.category then return end
    local needsOpen=not editorVisible()
    if needsOpen and InCombatLockdown() then
        H.feedback(L("Open ChocolateBars settings after combat."),false)
        return
    end
    if id or layer then E.stance=nil end
    if id then closePopup(); selected(id); E.tab="controls" end
    if globalSettings or (needsOpen and not id and not layer and not bar) then
        E.tab="global"
        E.globalSection="appearance"
        closePopup()
    elseif bar then
        E.tab="bars"; E.barPage="style"; E.styleLayer=layer
        E.widgetIndex=1
        local group=H.viewSettings(H.db.layout)
        local owner=H.barForLayer(group,layer)
        for i,w in ipairs(group.widgets) do
            if w==owner then E.widgetIndex=i end
            if w==bar then E.widgetIndex=i; break end
        end
        closePopup()
    elseif layer and not E.fingerLayer then E.layer=layer end
    if needsOpen then Settings.OpenToCategory(E.category:GetID()) end
    refresh()
end
H.openEditor=openEditor
function H.openGlobalSettings()
    openEditor(nil,nil,nil,true)
end
