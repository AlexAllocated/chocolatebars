local _,H=...
local ui=H.ui
local E={layer=1,tab="controls",keys={},notice=""}
H.editor=E
local refresh
local W,HEIGHT=720,474

local deviceHelp="Choose the device shown on the HUD and in this editor. Keyboard views share their key assignments. Tartarus has its own controls and physical input bindings."
local deviceChoices={
    tartarus="Show the Tartarus keypad, wheel and thumb controls. Use Bind input to capture the key or mouse signal your device sends for each control.",
    ansi="Show letters, top-row digits, and the nine punctuation keys beside them on an ANSI keyboard. The letter and number mappings are shared with both half-keyboard views.",
    left="Show the left-hand letters and top-row digits. The full keyboard uses the same assignments. Keys on the other half drop out of this HUD and its input overrides.",
    right="Show the right-hand letters and top-row digits. The full keyboard uses the same assignments. Keys on the other half drop out of this HUD and its input overrides.",
}
local scopeHelp={
    shared="Use one set of assignments for this character across specializations and talent loadouts. Each device family still has its own keys.",
    spec="Keep a separate set of assignments for each specialization. A specialization starts with a copy of this character's Shared mappings and remembers subsequent edits.",
    loadout="Keep assignments for each saved talent loadout. A new loadout starts with its specialization's mappings. Switching back restores edits made in that loadout.",
    blizzard="Follow the talent loadout's Use Shared Action Bars choice. Shared loadouts use the specialization's mappings. A loadout with its own action bars gets its own ChocolateBars assignments.",
}
local transferHelp={
    copy="Pick an empty destination key and layer, then choose Apply copy. Both keys will have the source ability.",
    move="Pick an empty destination key and layer, then choose Apply move. The ability moves there and the source cell becomes empty.",
    swap="Pick a destination key and layer, then choose Apply swap. Occupied cells exchange abilities. An empty destination receives the source ability.",
}
local inputHelp="Capture the physical key, wheel direction or extra mouse button that WoW receives for this control. The captured input applies across its modifier layers and is shared across characters for this device family."
local replaceHelp="Replacing a mapped ability puts the previous ability on your cursor. Place it on another key or press Escape. Assigning an ability permanently clears the WoW shortcut on the same key and modifier combination. Restore that shortcut in WoW Keybindings if you want it back."

local function anchor(f,parent,x,y,w,h)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    if w then f:SetSize(w,h) end
end
local function say(msg)
    E.notice=msg or ""
    if E.status then E.status:SetText(E.notice) end
end
function H.feedback(msg,ok)
    if E.panel and E.panel:IsShown() and SettingsPanel and SettingsPanel:IsShown() then say(msg); refresh(); return end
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
end
local function selected(id)
    E.id=id; E.confirm=nil; say("")
end
local function saved(ok,why)
    say(ok and H.changed() or why); refresh()
end
function H.editorStance()
    if E.layer~=1 then return 0 end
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

local function menu(button,items,columns)
    closePopup()
    if not E.popup then
        E.popup=CreateFrame("Button",nil,E.body); E.popup:SetAllPoints(); E.popup:SetFrameLevel(E.body:GetFrameLevel()+45)
        E.popup:SetScript("OnClick",closePopup)
        E.menuBox=ui.box(E.popup,0,0,232,40,"deep"); E.menuBox:SetClampedToScreen(true)
        E.menuRows={}
    end
    local box=E.menuBox
    box:ClearAllPoints()
    columns=columns or 1
    local rows=math.ceil(#items/columns)
    local h=rows*27+8
    local side=(button==E.layerFlavor or button==E.layerWrapper) and "RIGHT" or "LEFT"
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
    local width=items[1] and items[1].palette and 252 or 218
    box:SetSize(width*columns,h)
    for i,item in ipairs(items) do
        local b=E.menuRows[i]
        if not b then
            b=ui.button(box,4,4+(i-1)*27,210,26,"",function(self) closePopup(); self.pick() end,"quiet")
            E.menuRows[i]=b
        end
        b:Label(item[1]); b.pick=item[2]; b:Tone(item[3]); ui.help(b,nil,item.help); b:Show()
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",4+math.floor((i-1)/rows)*width,-4-((i-1)%rows)*27)
        b:SetWidth(width-8)
        b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",6,0)
        b.caption:SetPoint("BOTTOMRIGHT",item.palette and -52 or -6,0)
        b.caption:SetJustifyH(item.palette and "LEFT" or "CENTER")
        themeSwatches(b,item.palette)
    end
    for i=#items+1,#E.menuRows do E.menuRows[i]:Hide() end
    E.popup:Show(); ui.refreshHelp()
end
local function themeMenu(button)
    local items={}
    local layer=button==E.layerFlavor and E.layer or nil
    local selectedID=H.db.theme
    if layer then
        selectedID=H.db.layerThemes[layer]
        items[1]={"Use global flavor",function() H.selectLayerTheme(layer,nil); refresh() end,
            selectedID==nil,palette=ui.palette,help="Follow the global Flavor setting, including future changes. Currently "..ui.palette.name.."."}
    end
    for _,palette in ipairs(ui.themeOrder) do
        items[#items+1]={palette.name,function()
            if layer then H.selectLayerTheme(layer,palette.id) else H.selectTheme(palette.id) end
            refresh()
        end,palette.id==selectedID,palette=palette,
            help=palette.description..(layer and (" Use on the "..H.layers[layer].name.." layer across devices and characters.")
                or " Applies to settings and layers using the global flavor. Choose Wrapper separately.")}
    end
    menu(button,items,#items>10 and 2 or 1)
end
local function wrapperMenu(button)
    local layer=button==E.layerWrapper and E.layer or nil
    local selected=H.db.wrapped
    local items={}
    if layer then
        selected=H.db.layerWrappers[layer]
        items[1]={"Use global wrapper",function() H.selectWrapper(nil,layer); refresh() end,
            selected==nil,help="Follow the global Wrapper setting, including future changes. Currently "..(H.db.wrapped and "Wrapped." or "Unwrapped.")}
    end
    for _,wrapped in ipairs({true,false}) do
        items[#items+1]={wrapped and "Wrapped" or "Unwrapped",function()
            H.selectWrapper(wrapped,layer); refresh()
        end,selected==wrapped,help=wrapped and "Show the selected flavor's paper and foil on the device body."
            or "On keyboards, trim the bare chocolate to the playable rows. On Tartarus, show the bare device and matching palm rest."}
    end
    menu(button,items)
end
local function deviceMenu(b)
    local items={}
    for _,id in ipairs(H.layoutOrder) do
        items[#items+1]={H.layouts[id].name,function()
            if H.layouts[H.db.layout].family~=H.layouts[id].family then E.transfer=nil end
            H.db.layout=id; selected(H.layouts[id].keys[1].id); saved(true)
        end,id==H.db.layout,help=deviceChoices[id]}
    end
    menu(b,items)
end
local function layerMenu(b)
    local items={}
    for n,l in ipairs(H.layers) do
        local gesture=n==1 and "when no modifier is held" or ("while holding "..l.name)
        local purpose=E.tab=="appearance" and "Choose the flavor and wrapper used by every bar showing this layer."
            or "Select a control on the diagram to edit its assignment on this layer."
        items[#items+1]={l.name,function() E.layer=n; E.confirm=nil; say(""); refresh() end,n==E.layer,
            help="This layer is active "..gesture..". "..purpose}
    end
    menu(b,items)
end
local function stanceMenu(b)
    local function selectStance(id)
        E.stance=id; E.confirm=nil; say(""); refresh()
    end
    local items={{"Follow current stance",function() selectStance(nil) end,E.stance==nil,
        help="Edit the Base mappings for the stance or form you are currently in. The editor follows you when you change form."},
        {"Default Base",function() selectStance(0) end,E.stance==0,
        help="Edit the Base abilities used outside a stance and inherited by any stance without its own assignment for that key."}}
    for _,form in ipairs(H.stances) do
        items[#items+1]={form.name,function() selectStance(form.id) end,E.stance==form.id,
            help="Edit Base overrides for "..form.name.." without entering that stance. Unedited keys inherit Default Base. Modifier layers are shared across stances."}
    end
    menu(b,items)
end
local function startTransfer(kind)
    E.transfer={kind=kind,id=E.id,layer=E.layer,stance=H.editorStance()}
    say("Select the destination key and layer, then choose Apply "..kind.."."); refresh()
end
local function assignedCells(id,r)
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
    if E.confirm~=confirm then E.confirm=confirm; say("Choose the same command again to confirm."); return end
    E.confirm=nil
    local layout,inputs,records=H.current()
    local cells={}
    if kind=="layer" then
        for _,key in ipairs(H.familyLayouts[layout.family].keys) do
            local r=records[key.id]
            if r and stance==0 and r[E.layer] then cells[#cells+1]={key.id,E.layer}
            elseif r and r.stances and r.stances[stance]~=nil then
                cells[#cells+1]={key.id,r.stances[stance] and E.layer or nil}
            end
        end
    else cells=assignedCells(E.id,records[E.id]) end
    local _,msg=H.commitAssignments(cells,function()
        if kind=="layer" then
            for _,key in ipairs(H.familyLayouts[layout.family].keys) do
                local r=records[key.id]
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
    local items={{"Automatic",function() choose(nil) end,selected==nil,
        help="Use the main action-bar slot this shortcut replaced, or the usual unmodified number-row slot. Other keys keep their normal ability."},
        {"Keep normal ability",function() choose(false) end,selected==false,
        help="Use the assigned ability on this layer even when a vehicle, possession or override action page is active."}}
    for slot=1,12 do
        items[#items+1]={"Temporary slot "..slot,function() choose(slot) end,selected==slot,
            help="While a temporary action page is active, use its slot "..slot.." for this control and layer. Leaving the page returns the key to its normal ability."}
    end
    menu(button,items)
end
local function more(b)
    local items={}
    if E.transfer then items[#items+1]={"Cancel "..E.transfer.kind,function() E.transfer=nil; say(""); refresh() end,
        help="Cancel the pending transfer before applying it. Both key assignments stay as they are."} end
    local record=H.record(E.id)
    local stance=H.editorStance()
    if E.layer==1 and record.move then
        items[#items+1]={"Use WoW binding",function() saved(H.setMovement(E.id,nil)) end,
            help="Release the saved ChocolateBars movement override on this control. The movement command currently assigned in WoW then controls the key."}
    end
    if H.cellAction(record,E.layer,stance) then
        items[#items+1]={"Vehicle / possession slot",function() temporarySlotMenu(b) end,
            help="Choose what this control and layer do on a temporary action page. Pick a numbered vehicle slot, follow the original shortcut, or keep the assigned ability."}
        if E.selectedAction then
            for _,kind in ipairs({"copy","move","swap"}) do
                items[#items+1]={kind:gsub("^%l",string.upper).." assignment",function() startTransfer(kind) end,help=transferHelp[kind]}
            end
        end
        items[#items+1]={E.selectedAction and "Remove ability" or "Remove saved ability",function() local _,msg=H.assignAbility(E.id,E.layer,nil,stance); say(msg); refresh() end,
            help=stance~=0 and "Leave this key empty in the selected stance, including when Default Base has an ability. Use default Base restores inheritance."
                or "Remove the saved ability from this key on the selected layer. A previously cleared WoW shortcut must be reassigned in Keybindings to use it again."}
    end
    if stance~=0 and record.stances and record.stances[stance]~=nil then
        items[#items+1]={"Use default Base",function()
            local _,msg=H.commitAssignments({{E.id,record.stances[stance] and 1 or nil}},function()
                record.stances[stance]=nil; return true
            end)
            say(msg); refresh()
        end,help="Remove this stance override so the key follows its Default Base assignment, including future changes to Base."}
    end
    items[#items+1]={"Clear input binding",function()
        local _,msg=H.commitAssignments(assignedCells(E.id,record),function() return H.map(E.id,nil) end)
        say(msg); refresh()
    end,help="Clear the account-wide physical input for this control across its layers. Its abilities stay assigned and can be clicked on the HUD. Capture an input to use them from the device again."}
    items[#items+1]={"Reset this control",function() clearGroup("control",stance) end,
        help="Choose twice to clear this control's assignments on every layer and stance in the current mapping scope, and reset its account-wide input. Other controls keep their assignments."}
    items[#items+1]={stance~=0 and "Reset this stance to Base" or "Clear this layer",function() clearGroup("layer",stance) end,
        help=stance~=0 and "Choose twice to remove all overrides for this stance in the current device family and mapping scope. Its keys will inherit Default Base again."
            or "Choose twice to clear this layer's assignments across the current device family and mapping scope. For a keyboard, this includes both halves. Separate stance overrides are kept."}
    menu(b,items)
end

local function cancelCapture()
    E.afterCapture=nil
    if E.capture then E.capture:EnableKeyboard(false); E.capture:Hide() end
end
H.cancelCapture=cancelCapture
local function capture()
    if InCombatLockdown() then say("Capture an input after combat."); return end
    closePopup()
    E.proposal=nil
    E.captureTitle:SetText("Press the physical input")
    E.captureHint:SetText("Use a key, wheel direction, or extra mouse button.")
    E.confirmInput:Hide(); E.retry:Hide(); E.capture:Show()
    E.capture:EnableKeyboard(true); E.capture:SetPropagateKeyboardInput(false)
end
function H.captureForMapping(after)
    capture(); E.afterCapture=after
end
local function propose(token)
    if not token or token=="UNKNOWN" then E.captureHint:SetText("WoW could not identify that input. Try another."); return end
    E.proposal=token:upper()
    E.capture:EnableKeyboard(false)
    E.captureTitle:SetText(E.proposal)
    E.captureHint:SetText("Use this input for "..ui.controlName(H.layouts[H.db.layout].byID[E.id],H.layouts[H.db.layout].family).."?")
    E.confirmInput:Show(); E.retry:Show()
end
local function makeCapture()
    local c=CreateFrame("Frame",nil,E.body); E.capture=c
    c:SetAllPoints(); c:SetFrameLevel(E.body:GetFrameLevel()+55); c:EnableMouse(true); c:EnableMouseWheel(true)
    ui.rect(c,0,0,W,HEIGHT,"scrim")
    local card=ui.box(c,170,150,380,172,"deep")
    E.captureTitle=ui.text(card,18,18,344,37,21,"accent","","CENTER")
    E.captureHint=ui.text(card,18,60,344,40,13,"ink","","CENTER")
    ui.button(card,16,121,98,32,"Cancel",cancelCapture,"quiet","Close input capture and keep the previous physical input. The proposed key takes effect only after you choose Use this input.")
    E.retry=ui.button(card,121,121,108,32,"Try again",capture,nil,"Discard the proposed signal and listen for another key, wheel direction or extra mouse button for this same control.")
    E.confirmInput=ui.button(card,236,121,128,32,"Use this input",function()
        local ok,why=H.map(E.id,E.proposal)
        if ok then
            local after=E.afterCapture
            cancelCapture(); saved(true)
            if after then after() end
        else E.captureHint:SetText(why) end
    end,"primary",function() return "Bind "..(E.proposal or "the captured input").." to this control across its layers. The abilities already assigned to the control will use that input." end)
    c:SetScript("OnKeyDown",function(_,key) if not E.proposal then propose(key) end end)
    c:SetScript("OnMouseDown",function(_,key)
        local n=key=="MiddleButton" and 3 or tonumber(key:match("^Button(%d+)$"))
        if n and n>=3 and not E.proposal then propose("BUTTON"..n) end
    end)
    c:SetScript("OnMouseWheel",function(_,n) if n~=0 and not E.proposal then propose(n>0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end end)
    c:Hide()
end

local function reservedHelp(modifier,move)
    if modifier then return modifier.." selects modifier layers across the device. Bind a different physical input to assign abilities to this control." end
    if move then return move[2].." is protected on Base. Select a modifier layer to assign an ability to this key, or change the movement shortcut in WoW Keybindings." end
end
local function keyHelp(key)
    if H.isDraggingAbility() then return end
    local a,move=key.displayAction,key.displayMove
    local display=a and H.actionLabel(a) or move and move[2] or key.displayBinding and GetBindingName(key.displayBinding) or "Empty"
    local subtext=H.keySpellSubtext(key)
    if subtext then display=display.." ("..subtext..")" end
    local detail=reservedHelp(H.modKeys[key.input],move)
    if not detail then
        detail=a and "Drag to another key to move this ability, or onto an occupied key to swap. Right-click off the layer to remove it. Press Escape to cancel."
            or "Select this key to choose a mapping, or drop an ability here from your spellbook or action bar."
        if key.displayBinding then detail=detail.." Dropping an ability clears this WoW shortcut." end
    end
    return H.layerName(E.layer,key.displayStance).." / "..display.."\n"..(key.input or "Input unbound").."\n\n"..detail
end
local function updateCanvas(layout,inputs,records,stance)
    local wide=layout==H.layouts.ansi
    local width,height=wide and 704 or 408,wide and 217 or 295
    anchor(E.canvas,E.controls,0,0,width,height)
    E.canvasArt:SetSize(width,height)
    local deviceHeight=H.deviceHeight(layout)
    local bar=H.barForLayer(H.viewSettings(H.db.layout),E.layer)
    local side=H.wrapSide(bar,H.db.layout)
    local wrapped=H.db.layerWrappers[E.layer]
    if wrapped==nil then wrapped=H.db.wrapped end
    local previewWidth=(H.db.artwork and wrapped and side~="left") and layout.wrapWidth or layout.width
    local headroom=(H.db.artwork and wrapped) and H.wrapperHeaderHeight or 0
    local units=math.min((width-22)/previewWidth,(height-18)/(deviceHeight+headroom))
    E.deck:ClearAllPoints(); E.deck:SetPoint("CENTER",E.canvas,"CENTER",0,-headroom*units/2)
    E.deck:SetSize(previewWidth*units,deviceHeight*units)
    ui.showDeviceLayer(E.deck,E.layer)
    H.deviceArt(E.deck,E.art,layout,units,bar)
    for i,k in ipairs(layout.keys) do
        local b=E.keys[i]
        if not b then
            b=H.makeTile(E.deck,false); E.keys[i]=b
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
        b.input=inputs[k.id]; b.displayLayer=E.layer; b.baked=H.db.artwork
        H.placeTile(b,E.deck,k,units,E.layer)
        local r=records[k.id]
        b.displayStance=stance
        b.displayAction=H.cellAction(r,E.layer,stance)
        H.paintAction(b,b.displayAction)
        H.styleTile(b,b.displayAction,E.layer==1 and r and r.move,k.id==E.id,false,H.cellBinding(r,E.layer))
    end
    for i=#layout.keys+1,#E.keys do E.keys[i]:Hide() end
    if wide then
        anchor(E.inspector,E.controls,0,225,704,110)
        anchor(E.keyTitle,E.inspector,12,4,180,28)
        anchor(E.drop,E.inspector,12,38,284,54)
        anchor(E.choose,E.inspector,308,49,182,32)
        anchor(E.mapping,E.inspector,502,49,186,32)
        anchor(E.more,E.inspector,555,4,128,26)
        E.inputLabel:Hide()
    else
        anchor(E.inspector,E.controls,420,0,284,239)
        anchor(E.keyTitle,E.inspector,14,10,176,31)
        anchor(E.more,E.inspector,190,12,82,25)
        anchor(E.drop,E.inspector,14,53,256,54)
        anchor(E.choose,E.inspector,14,116,256,32)
        E.inputLabel:Show(); anchor(E.inputLabel,E.inspector,14,163,255,19)
        anchor(E.mapping,E.inspector,14,185,256,32)
    end
end

local function toggleRow(parent,y,title,fn,help)
    local button=ui.button(parent,16,y,316,30,"",fn,"quiet")
    ui.text(button,0,0,258,30,14,"ink",title)
    return ui.help(button,title,help)
end
local function slider(f,y,title,min,max,step,get,set,help)
    local label=ui.text(f,16,y,232,21,14,"ink",title)
    local value=ui.text(f,242,y,75,21,13,"accent","","RIGHT")
    local s=CreateFrame("Slider",nil,f)
    s:SetPoint("TOPLEFT",17,-y-25); s:SetSize(302,17); s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(min,max); s:SetValueStep(step); s:SetObeyStepOnDrag(true)
    ui.rect(s,0,7,302,3,"line")
    local thumb=s:CreateTexture(nil,"ARTWORK"); thumb:SetSize(12,15); ui.paint(thumb,"SetColorTexture","accent"); s:SetThumbTexture(thumb)
    s:SetScript("OnValueChanged",function(_,v)
        value:SetText(("%d%%"):format(math.floor(v*100+.5)))
        if not E.syncSliders then set(v) end
    end)
    ui.help(s,title,help)
    ui.helpLabel(label,s); ui.helpLabel(value,s)
    return function()
        E.syncSliders=true
        local v=get()
        s:SetValue(v); value:SetText(("%d%%"):format(math.floor(v*100+.5)))
        E.syncSliders=false
    end
end
local function buildAppearance()
    local f=E.appearance
    local global=ui.box(f,0,0,348,366,"deep")
    local layer=ui.box(f,358,0,346,262,"deep")
    local positions=ui.box(f,358,272,346,94,"deep")
    ui.text(global,16,8,316,32,18,"accent","Global settings")
    local nextY=41
    local function reserveRow(height,gap)
        local y=nextY
        nextY=y+height+gap
        return y
    end
    local function dropdownRow(title,choose,help)
        local left=122
        local y=reserveRow(25,2)
        local label=ui.text(global,16,y,left-19,25,14,"ink",title)
        local button=ui.button(global,left,y,332-left,25,"",choose,"dropdown")
        ui.helpLabel(label,button)
        return ui.help(button,title,help)
    end
    E.theme=dropdownRow("Flavor",themeMenu,"Choose the default chocolate for every character and device. Settings and layers set to Use global flavor follow this choice. You can give an individual layer its own flavor in Layer settings.")
    E.theme.caption:ClearAllPoints(); E.theme.caption:SetPoint("TOPLEFT",8,0); E.theme.caption:SetPoint("BOTTOMRIGHT",-24,0)
    E.theme.caption:SetJustifyH("LEFT")
    E.wrapper=dropdownRow("Wrapper",wrapperMenu,"Choose the default wrapper for every character and device. Layers set to Use global wrapper follow this choice. With Device artwork off, only the keycaps are visible and your wrapper choice is saved.")
    E.appearanceDevice=dropdownRow("Device",deviceMenu,deviceHelp)
    E.scope=dropdownRow("Mappings",function(b)
        local rows={}
        for _,id in ipairs({"shared","spec","loadout","blizzard"}) do
            rows[#rows+1]={H.scopeNames[id],function() H.char.mappingScope=id; saved(true) end,(H.char.mappingScope or "shared")==id,help=scopeHelp[id]}
        end
        menu(b,rows)
    end,function()
        local scope=H.char.mappingScope or "shared"
        return H.scopeNames[scope].." is selected. "..scopeHelp[scope].."\n\nPhysical inputs stay account-wide. Positions and sizes follow the active Edit Mode profile."
    end)
    ui.rect(global,16,reserveRow(1,4),316,1,"line")
    E.bg=toggleRow(global,reserveRow(30,2),"Device artwork",function() H.db.artwork=not H.db.artwork; saved(true) end,
        "Show the illustrated keyboard or Tartarus body behind the keys on every layer. Switch it off to show individual keycaps and ability icons.")
    E.palm=toggleRow(global,reserveRow(30,4),"Tartarus palm rest",function() H.db.palm=not H.db.palm; saved(true) end,function()
        local text="Extend the Tartarus artwork to include its palm rest. The HUD and diagram grow to fit the illustration."
        if H.layouts[H.db.layout].family~="tartarus" then return text.." Select Tartarus V2 under Device to use this option." end
        if not H.db.artwork then return text.." Turn on Device artwork to use this option." end
        return text
    end)
    local inactiveOpacityY=reserveRow(42,6)
    ui.rect(global,16,reserveRow(1,4),316,1,"line")
    E.enabled=toggleRow(global,reserveRow(30,3),"ChocolateBars HUD",function() H.db.enabled=not H.db.enabled; saved(true) end,
        "Enable the device displays and their ChocolateBars input overrides. Turning this off releases the overrides and restores Blizzard bar visibility. Your saved mappings are available when you enable it again.")
    E.nativeBars=toggleRow(global,reserveRow(30,0),"Show Blizzard bars",function()
        H.db.hideBlizzardBars=not H.db.hideBlizzardBars; saved(true)
    end,function()
        local text="Let Blizzard display action bars 1 through 8 alongside ChocolateBars. Turn this off to use the device HUD as your main bars. Temporary vehicle and possession controls remain available."
        return H.db.enabled and text or text.." Enable ChocolateBars HUD to change this setting."
    end)

    E.viewTitle=ui.text(layer,16,8,314,32,18,"accent")
    E.viewLayerLabel=ui.text(layer,16,40,104,25,14,"ink","Layer")
    E.viewLayerChoice=ui.button(layer,131,40,199,25,"",layerMenu,"dropdown")
    ui.help(E.viewLayerChoice,"Layer","Select Base or a modifier combination to edit its flavor and wrapper.")
    ui.helpLabel(E.viewLayerLabel,E.viewLayerChoice)
    local function layerChoice(y,title,choose,help)
        local label=ui.text(layer,16,y,112,25,13,"ink",title)
        local button=ui.button(layer,131,y,199,25,"",choose,"dropdown")
        ui.helpLabel(label,button)
        return ui.help(button,title,help)
    end
    E.layerFlavor=layerChoice(67,"Flavor override",themeMenu,"Choose a flavor for this layer on every device and character. Bars use the flavor of the layer they display. Use global flavor follows the global setting.")
    E.layerWrapper=layerChoice(94,"Wrapper override",wrapperMenu,"Choose Wrapped or Unwrapped for this layer, independently of its flavor. Use global wrapper follows the global setting. Bars switch wrappers as their displayed layer changes. Turning off Device artwork hides the wrapper and preserves this choice.")
    E.inactiveSlider=slider(global,inactiveOpacityY,"Inactive bar opacity",.2,1,.05,function() return H.db.inactive end,
        function(v) H.db.inactive=v; H.applyAppearance() end,
        "Dim bars when the current modifier combination is outside their assigned layers. Each bar's own opacity still applies.")
    ui.button(layer,16,145,314,30,"Configure bars",function() selectTab("bars") end,nil,
        "Choose which bars display each layer. Position, size and opacity belong to the bar.")
    ui.text(positions,16,4,314,26,17,"accent","Edit Mode layout")
    ui.text(positions,16,30,314,19,12,"muted","Positions for this device in the current profile.")
    ui.button(positions,16,54,169,29,"Move in Edit Mode",function() H.openEditMode() end,"primary","Open Blizzard Edit Mode outside combat. Select and drag a ChocolateBars bar to move it, or use its Size buttons. Position and size are saved with the active Edit Mode profile.")
    ui.button(positions,194,54,136,29,"Reset positions",function() H.resetEditPositions(); saved(true) end,nil,"Immediately return every bar for this device to their default positions in the current Edit Mode profile. Their sizes and key mappings are preserved.")
end
local pageSize=5
local function selectedWidget()
    local group=H.viewSettings(H.db.layout)
    E.widgetIndex=math.min(math.max(E.widgetIndex or 1,1),math.max(#group.widgets,1))
    return group.widgets[E.widgetIndex],group
end
local function buildWidgets()
    local f=E.widgets
    local list=ui.box(f,0,0,256,366,"deep")
    local d=ui.box(f,266,0,438,366,"deep"); E.widgetDetails=d
    ui.text(list,12,8,128,29,18,"accent","HUD bars")
    E.widgetAdd=ui.button(list,148,9,96,26,"Add bar",function()
        H.addWidget(H.db.layout)
        E.widgetIndex=#H.viewSettings(H.db.layout).widgets; saved(true)
    end,"primary","Add a bar, choose its layers, then place it in Edit Mode. Bars share your existing mappings.")
    E.widgetRows={}
    for i=1,pageSize do
        local row=ui.button(list,12,46+(i-1)*49,232,44,"",function(self)
            E.widgetIndex=self.index; say(""); refresh()
        end,"quiet")
        row.caption:ClearAllPoints(); row.caption:SetPoint("TOPLEFT",8,-2); row.caption:SetSize(216,20); row.caption:SetJustifyH("LEFT")
        row.summary=ui.text(row,8,22,216,20,12,"muted"); E.widgetRows[i]=row
    end
    E.widgetPrev=ui.button(list,12,316,108,28,"Previous",function()
        E.widgetIndex=math.max(1,E.widgetIndex-pageSize); refresh()
    end,nil,"Show the preceding page of bars.")
    E.widgetNext=ui.button(list,136,316,108,28,"Next",function()
        local _,g=selectedWidget(); E.widgetIndex=math.min(#g.widgets,E.widgetIndex+pageSize); refresh()
    end,nil,"Show the next page of bars.")
    E.widgetTitle=ui.text(d,14,7,240,30,18,"accent")
    E.widgetRemove=ui.button(d,320,8,104,25,"Remove",function()
        local _,g=selectedWidget(); H.removeWidget(g,E.widgetIndex); saved(true)
    end,"quiet","Return all its layers to the Base bar and remove this display. Your spells and bindings stay available.")
    E.widgetLayerLabel=ui.text(d,14,45,408,22,14,"ink","Layers on this bar")
    E.widgetLayers={}
    for n,layer in ipairs(H.layers) do
        E.widgetLayers[n]=ui.button(d,14+((n-1)%2)*208,70+math.floor((n-1)/2)*27,202,25,layer.name,function()
            local w,g=selectedWidget()
            if H.toggleWidgetLayer(g,w,n) then saved(true) end
        end,"quiet",function()
            local w,g=selectedWidget()
            if n==1 then return "Base always belongs to the Base bar." end
            if w==g.widgets[1] then return "Unassigned layers appear here. Select "..layer.name.." to return it to the Base bar." end
            return "Select "..layer.name.." to move it here. Deselect it to return it to the Base bar."
        end)
        local b=E.widgetLayers[n]
        b.check=b:CreateTexture(nil,"ARTWORK")
        b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); b.check:SetSize(19,19); b.check:SetPoint("LEFT",7,0)
        b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",30,0); b.caption:SetPoint("BOTTOMRIGHT",-4,0)
        b.caption:SetJustifyH("LEFT")
    end
    local label=ui.text(d,14,185,176,25,14,"ink","Default layer")
    E.widgetHome=ui.button(d,197,185,225,25,"",function(button)
        local w,g=selectedWidget()
        local items={}
        for n,l in ipairs(H.layers) do
            if H.ownsLayer(g,w,n) then items[#items+1]={l.name,function() w.home=n; saved(true) end,n==w.home,
                help="Display "..l.name.." when none of this bar's modifier layers is active."} end
        end
        menu(button,items)
    end,"dropdown","Choose the layer shown while another modifier combination is active. Mouse clicks and drops use the layer shown.")
    ui.helpLabel(label,E.widgetHome)
    E.viewSliders=CreateFrame("Frame",nil,d); anchor(E.viewSliders,d,0,220,346,101)
    E.widgetSliders={
        slider(E.viewSliders,0,"Bar size",H.minViewScale,H.maxViewScale,H.viewScaleStep,
            function() local w=selectedWidget(); return H.viewScale(w) end,
            function(v) local w=selectedWidget(); H.setViewScale(w,v) end,
            "Scale this bar and its key labels, icons and cooldowns in the current Edit Mode profile. Joined bars resize together."),
        slider(E.viewSliders,48,"Bar opacity",.3,1,.05,function() local w=selectedWidget(); return w.opacity end,
            function(v) local w=selectedWidget(); w.opacity=v; H.applyAppearance() end,
            "Adjust this bar's opacity on all its layers. Inactive opacity can dim it further.")}
    local ends=ui.text(d,212,324,94,29,13,"ink","Wrapper ends")
    E.wrapSide=ui.button(d,309,324,115,29,"",function(button)
        local w=selectedWidget()
        local choices={}
        for _,side in ipairs({"left","right","both"}) do
            local label=side:gsub("^%l",string.upper)
            choices[#choices+1]={label,function() w.wrapSide=side; saved(true) end,H.wrapSide(w,H.db.layout)==side,
                help="Wrap "..(side=="both" and "both ends" or "the "..side.." end").." when the displayed layer uses a wrapper."}
        end
        menu(button,choices)
    end,"dropdown","Choose the wrapped ends of this bar. Both connects the cuffs with thin top and bottom folds. Joined edges uncover automatically. The right-hand keyboard starts wrapped on the right.")
    ui.helpLabel(ends,E.wrapSide)
    E.widgetMove=ui.button(d,14,324,190,29,"Move in Edit Mode",function() local w=selectedWidget(); H.openEditMode(w) end,"primary",
        "Open Edit Mode and drag this bar near either side of another to snap their rows together. Drag the attached bar away to separate it.")
end
local function refreshWidgets()
    local w,g=selectedWidget()
    local start=math.floor((E.widgetIndex-1)/pageSize)*pageSize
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
    local base=w==g.widgets[1]
    E.widgetRemove:SetEnabled(not base)
    E.widgetLayerLabel:SetText(base and "Base and layers without another bar" or "Layers on this bar")
    E.widgetTitle:SetText(H.widgetName(E.widgetIndex))
    for n,b in ipairs(E.widgetLayers) do
        local owned=H.ownsLayer(g,w,n)
        b:Tone(owned); b:SetEnabled(n~=1 and (not base or not owned))
        b.check:SetShown(owned)
    end
    local home=H.widgetHome(g,w)
    E.wrapSide:Label((H.wrapSide(w,H.db.layout):gsub("^%l",string.upper)))
    E.widgetMove:SetEnabled(home~=nil and H.db.enabled)
    E.widgetHome:SetEnabled(not base and home~=nil)
    E.widgetHome:Label(home and H.layers[home].name or "Choose layers")
    for _,sync in ipairs(E.widgetSliders) do sync() end
end
local function build(panel)
    local root=CreateFrame("Frame",nil,panel); E.body=root; E.frame=panel
    root:SetPoint("TOP",panel,"TOP",0,-4); root:SetSize(W,HEIGHT)
    ui.rect(root,0,0,W,HEIGHT,"panel")
    ui.image(root,"Panel",0,0,W,HEIGHT,"BORDER"):SetAlpha(.08)
    ui.paint(ui.image(root,"Mark",12,9,38,38),"SetVertexColor","accent")
    ui.text(root,61,8,325,40,23,"ink","ChocolateBars")
    E.controlTab=ui.button(root,352,10,112,36,"Controls",function() selectTab("controls") end,"quiet","Select a device key, layer and stance to edit its assignment. Use this tab to choose abilities, transfer them between keys or capture physical inputs.")
    E.widgetTab=ui.button(root,470,10,104,36,"Bars",function() selectTab("bars") end,"quiet","Create HUD bars, choose their layers and adjust each bar's size, opacity and Edit Mode placement.")
    E.appearanceTab=ui.button(root,580,10,130,36,"Appearance",function() selectTab("appearance") end,"quiet","Choose the device, mapping scope, artwork and global visibility. Set flavor and wrapper overrides for individual layers.")
    ui.rect(root,8,54,704,1,"line")
    local selectors=CreateFrame("Frame",nil,root); E.controlSelectors=selectors
    selectors:SetAllPoints(root)
    local deviceLabel=ui.text(selectors,10,66,56,28,13,"muted","Device")
    E.device=ui.button(selectors,66,65,218,30,"",deviceMenu,"dropdown")
    ui.help(E.device,"Device",deviceHelp); ui.helpLabel(deviceLabel,E.device)
    local layerLabel=ui.text(selectors,320,66,48,28,13,"muted","Layer")
    E.layerChoice=ui.button(selectors,372,65,180,30,"",layerMenu,"dropdown")
    ui.help(E.layerChoice,"Layer","Choose the modifier combination to edit. Base uses the unmodified input. For example, assigning Shift+F changes what F does while Shift is held.")
    ui.helpLabel(layerLabel,E.layerChoice)
    E.stanceChoice=ui.button(selectors,559,65,149,30,"",stanceMenu,"dropdown")
    ui.help(E.stanceChoice,"Stance","Choose the Base assignments to edit for this character. Follow the current form, edit Default Base, or select a learned stance. Modifier layers use the same assignments in every stance.")
    E.assigned=ui.text(selectors,559,65,149,30,12,"muted","","RIGHT")
    E.controls=CreateFrame("Frame",nil,root); anchor(E.controls,root,8,108,704,336)
    E.widgets=CreateFrame("Frame",nil,root); anchor(E.widgets,root,8,67,704,366)
    E.appearance=CreateFrame("Frame",nil,root); anchor(E.appearance,root,8,67,704,366)
    E.canvas=ui.box(E.controls,0,0,408,295,"deep")
    H.registerDragSurface(E.canvas)
    E.canvasArt=ui.image(E.canvas,"Panel",0,0,408,295,"BACKGROUND"); E.canvasArt:SetAlpha(.10)
    E.deck=CreateFrame("Frame",nil,E.canvas); ui.registerDevice(E.deck); E.art=H.makeDeviceArt(E.deck)
    E.inspector=ui.box(E.controls,420,0,284,295,"deep")
    E.keyTitle=ui.text(E.inspector,14,10,175,31,20,"accent")
    E.more=ui.button(E.inspector,190,12,82,25,"Options",more,"quiet","Manage the selected key. Available actions depend on its assignment and stance. Open this menu to copy, move, swap, remove, reset or choose its temporary vehicle slot.")
    E.drop=CreateFrame("Button",nil,E.inspector,"BackdropTemplate"); ui.surfaceFrame(E.drop,"surface")
    H.registerDragTarget(E.drop,E.drop)
    H.registerDragSurface(E.drop)
    E.drop:SetScript("OnReceiveDrag",function(self)
        if not H.dropAbilityOn(self) and H.hasDropPayload() then drop(E.id) end
    end)
    E.drop:RegisterForDrag("LeftButton")
    ui.help(E.drop,"Selected assignment",function()
        if E.assignmentBlock then return E.assignmentBlock end
        if InCombatLockdown() then return "Assign an ability after combat. The selected key keeps its current mapping while you fight." end
        return "Drop an ability from your spellbook or action bar here, or click to browse mappings for the selected key and layer. "..replaceHelp
    end)
    E.drop:SetScript("OnClick",function(self)
        if H.dropAbilityOn(self) then return end
        if H.hasDropPayload() then drop(E.id) else H.openMappingPicker() end
    end)
    E.dropIcon=ui.image(E.drop,"Mark",8,8,36,36)
    E.dropName=ui.text(E.drop,52,5,142,26,14,"ink")
    E.dropHint=ui.text(E.drop,52,29,148,19,11,"muted")
    E.choose=ui.button(E.inspector,14,116,256,32,"Choose Mapping",function()
        if E.transfer then
            local t=E.transfer
            if t.id==E.id and t.layer==E.layer and t.stance==H.editorStance() then say("Select a different destination."); return end
            local ok,why=H.transferAbility(t.id,t.layer,E.id,E.layer,t.kind,t.stance,H.editorStance())
            if ok then E.transfer=nil end
            say(why); refresh()
        else H.openMappingPicker() end
    end,"primary",function()
        if E.assignmentBlock then return E.assignmentBlock end
        if E.transfer then return transferHelp[E.transfer.kind] end
        if InCombatLockdown() then return "Open Choose Mapping after combat to assign a spell, macro, bag item, collection action or WoW key binding." end
        return "Browse spells, macros, bag items, collection actions and WoW key bindings for the selected key and layer. "..replaceHelp
    end)
    E.inputLabel=ui.text(E.inspector,0,0,200,20,12,"muted","Physical input")
    E.mapping=ui.button(E.inspector,14,185,256,32,"Bind input",capture)
    ui.help(E.mapping,"Physical input",function()
        return InCombatLockdown() and inputHelp.." Capture is available after combat." or inputHelp
    end)
    ui.helpLabel(E.inputLabel,E.mapping)
    E.status=ui.text(root,12,443,696,28,12,"muted")
    buildAppearance(); buildWidgets(); makeCapture()
    E.ready=true
end
local function resizePanel(_,width,height)
    if not E.ready then return end
    E.body:SetScale(math.min(1.18,math.max(.1,(width-8)/W),math.max(.1,(height-8)/HEIGHT)))
end
refresh=function()
    if not E.ready or not E.panel:IsShown() then return end
    local layout,inputs,records=H.current()
    local k=layout.byID[E.id] or layout.keys[1]; E.id=k.id
    E.controlSelectors:SetShown(E.tab=="controls"); E.controls:SetShown(E.tab=="controls"); E.appearance:SetShown(E.tab=="appearance"); E.widgets:SetShown(E.tab=="bars")
    E.controlTab:Tone(E.tab=="controls"); E.appearanceTab:Tone(E.tab=="appearance"); E.widgetTab:Tone(E.tab=="bars")
    E.device:Label(layout.name); E.layerChoice:Label(H.layers[E.layer].name)
    inputs=H.effectiveInputs(layout,inputs,records)
    local resolved=H.resolveRecords(layout,inputs,records)
    local stance=H.editorStance()
    local chooseStance=E.tab=="controls" and E.layer==1 and #H.stances>0
    E.stanceChoice:SetShown(chooseStance); E.assigned:SetShown(not chooseStance)
    E.stanceChoice:Label(H.stanceNames[stance] or "Default Base")
    local used=0
    for _,key in ipairs(layout.keys) do local r=resolved[key.id]; if r and ((E.layer==1 and r.move) or H.cellAction(r,E.layer,stance) or H.cellBinding(r,E.layer)) then used=used+1 end end
    E.assigned:SetText(used.." / "..#layout.keys.." assigned")
    if E.tab=="controls" then
        updateCanvas(layout,inputs,resolved,stance)
        local r=resolved[k.id]
        local a=H.cellAction(r,E.layer,stance)
        local move=E.layer==1 and r and H.moves[r.move]
        E.drop.key,E.drop.fixedLayer,E.drop.displayStance=k,E.layer,stance
        E.selectedAction=a
        local binding=H.cellBinding(r,E.layer) or (not a and E.layer>1 and r and r.native and r.native[E.layer])
        local modifier=H.modKeys[inputs[k.id]]
        local reserved=modifier or move
        E.assignmentBlock=reservedHelp(modifier,move)
        E.keyTitle:SetText(ui.controlName(k,layout.family))
        E.choose:SetEnabled(not reserved); E.drop:SetEnabled(not reserved)
        E.dropName:SetText(a and H.actionLabel(a) or move and move[2] or binding and GetBindingName(binding) or modifier and "Modifier" or "Drop an ability")
        local hint=a and H.layers[E.layer].name or "From your bar or spellbook"
        if stance~=0 then
            local variant=r and r.stances and r.stances[stance]
            hint=variant~=nil and "Stance override" or "Uses default Base"
        end
        E.dropHint:SetText(move and "Movement protected" or binding and "Drop to replace shortcut" or modifier and "All modifier layers" or hint)
        if move and move.direction then
            E.dropIcon:SetTexture(ui.media.."Directions"); ui.setDirection(E.dropIcon,move.direction,"secondary")
        elseif binding then H.showBindingIcon(E.dropIcon,binding,"secondary")
        else
            ui.paint(E.dropIcon,"SetVertexColor",a and "white" or "accent")
            E.dropIcon:SetTexture(a and H.actionIcon(a) or ui.media.."Mark"); E.dropIcon:SetTexCoord(0,1,0,1)
        end
        E.choose:Label(E.transfer and ("Apply "..E.transfer.kind) or "Choose Mapping")
        E.mapping:Label(inputs[k.id] and ("Rebind / "..inputs[k.id]) or "Bind input")
    elseif E.tab=="bars" then
        refreshWidgets()
    else
        E.theme:Label(ui.palette.name)
        E.wrapper:Label(H.db.wrapped and "Wrapped" or "Unwrapped")
        E.appearanceDevice:Label(layout.name)
        E.scope:Label(H.scopeNames[H.char.mappingScope or "shared"])
        E.viewTitle:SetText("Layer settings")
        local override=ui.themes[H.db.layerThemes[E.layer]]
        E.layerFlavor:Label(override and override.name or "Use global flavor")
        local wrapper=H.db.layerWrappers[E.layer]
        E.layerWrapper:Label(wrapper==nil and "Use global wrapper" or (wrapper and "Wrapped" or "Unwrapped"))
        E.viewLayerChoice:Label(H.layers[E.layer].name)
        ui.toggle(E.bg,H.db.artwork,true)
        local canShowPalm=layout.family=="tartarus" and H.db.artwork
        E.palm:SetEnabled(canShowPalm); ui.toggle(E.palm,H.db.palm,canShowPalm)
        ui.toggle(E.enabled,H.db.enabled,true)
        E.nativeBars:SetEnabled(H.db.enabled); ui.toggle(E.nativeBars,not H.db.enabled or not H.db.hideBlizzardBars,H.db.enabled)
        E.inactiveSlider()
    end
    E.status:SetText(E.notice~="" and E.notice or (E.tab=="controls" and "Drag between keys to move or swap abilities, or select a key to choose its mapping." or ""))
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
        cancelCapture(); closePopup(); E.transfer=nil
        if not H.displacedAbility(H.cursorPayload()) then H.cancelAbilityDrag() end
    end)
    E.category=Settings.RegisterCanvasLayoutCategory(panel,"ChocolateBars")
    Settings.RegisterAddOnCategory(E.category)
end
function H.openEditor(id,layer)
    if not E.category then return end
    if id or layer then E.stance=nil end
    if id then selected(id); E.tab="controls" end
    if layer then E.layer=layer end
    Settings.OpenToCategory(E.category:GetID()); refresh()
end
