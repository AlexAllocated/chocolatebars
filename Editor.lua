local _,H=...
local E={layer=1,keys={},notice=""}
H.editor=E
local refresh
local function label(parent,x,y,width,size)
    local s=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    s:SetPoint("TOPLEFT",x,-y); s:SetWidth(width); s:SetJustifyH("LEFT")
    s:SetFont(STANDARD_TEXT_FONT,size or 12,"")
    return s
end
local function button(parent,x,y,width,title,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(width,24); b:SetPoint("TOPLEFT",x,-y); b:SetText(title)
    b:SetScript("OnClick",fn)
    return b
end
local function say(msg) E.notice=msg or ""; refresh() end
local function save(ok,msg)
    if ok then say(H.changed()) else say(msg) end
end
local function cancelCapture()
    if E.capture then E.capture:Hide(); E.capture:EnableKeyboard(false) end
end
local function selectKey(id)
    E.id=id; E.proposal=nil; E.confirm=nil; E.notice=""; cancelCapture()
end
local function drop(id)
    local a,msg=H.cursorAction()
    if not a then say(msg); return end
    local ok,why=H.put(id,E.layer,a)
    if ok then ClearCursor(); selectKey(id) end
    save(ok,why)
end
local function cycle(values,value)
    for i,v in ipairs(values) do if v==value then return values[i%#values+1] end end
    return values[1]
end
local function currentSettings()
    local p=H.viewSettings(H.db.layout)
    return H.db.mode=="dynamic" and p.dynamic or p.fixed[E.layer],p
end
local function beginCapture()
    if InCombatLockdown() then say("Input capture is available after combat."); return end
    E.proposal=nil; E.confirm=nil
    E.capture:Show(); E.capture:EnableKeyboard(true)
    E.capture:SetPropagateKeyboardInput(false)
    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus and focus.ClearFocus then focus:ClearFocus() end
end
local function proposal(value)
    if not value or value=="UNKNOWN" then cancelCapture(); say("WoW could not identify that input."); return end
    cancelCapture()
    E.proposal=value:upper()
    say("Detected "..E.proposal..". Confirm to map this control. Assigning an action takes over all eight chords.")
end
local function validateTransfer()
    if not E.transfer then return end
    if E.transfer.family~=H.layouts[H.db.layout].family then E.transfer=nil end
end
local function transfer(kind)
    if E.transfer then
        local source=E.transfer
        local ok,why=H.transfer(source.id,source.layer,E.id,E.layer,source.kind)
        if ok then E.transfer=nil end
        save(ok,why)
    elseif H.record(E.id)[E.layer] then
        E.transfer={id=E.id,layer=E.layer,kind=kind,family=H.layouts[H.db.layout].family}
        say("Select a destination control and layer, then press Apply "..kind..".")
    else say("Select a cell with an assigned action first.") end
end
local function confirmClear(kind)
    if E.confirm~=kind then
        E.confirm=kind; say("Press again to clear "..(kind=="layer" and "this layer across the device." or "this control's input, movement and all actions.")); return
    end
    E.confirm=nil
    local _,inputs,records=H.current()
    if kind=="layer" then for _,r in pairs(records) do r[E.layer]=nil end
    else inputs[E.id]=nil; records[E.id]=nil end
    save(true)
end
local function buildCapture(f)
    local c=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    E.capture=c
    c:SetAllPoints(UIParent); c:SetFrameStrata("TOOLTIP"); c:EnableMouse(true); c:EnableMouseWheel(true)
    c:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}); c:SetBackdropColor(.025,.045,.055,.92)
    local prompt=c:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    prompt:SetPoint("CENTER",0,30); prompt:SetText("Press the input for this physical control")
    local desc=c:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    desc:SetPoint("TOP",prompt,"BOTTOM",0,-12)
    desc:SetText("Press a single key, side button, or wheel direction. Configure modifier layers separately.")
    local cancel=CreateFrame("Button",nil,c,"UIPanelButtonTemplate")
    cancel:SetSize(100,24); cancel:SetPoint("TOP",desc,"BOTTOM",0,-18); cancel:SetText("Cancel"); cancel:SetScript("OnClick",cancelCapture)
    c:SetScript("OnKeyDown",function(_,key)
        local focused=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        if focused then cancelCapture(); return end
        proposal(key)
    end)
    c:SetScript("OnMouseDown",function(_,which)
        local mapped=({MiddleButton="BUTTON3",Button4="BUTTON4",Button5="BUTTON5"})[which]
        if not mapped then local n=which:match("^Button(%d+)$"); mapped=n and ("BUTTON"..n) end
        if mapped then proposal(mapped) end
    end)
    c:SetScript("OnMouseWheel",function(_,delta) if delta~=0 then proposal(delta>0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end end)
    c:Hide()
    f:HookScript("OnHide",cancelCapture)
end
local function build()
    local f=CreateFrame("Frame","HandCasterEditor",UIParent,"BackdropTemplate")
    E.frame=f
    f:SetSize(840,572); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    f:SetBackdropColor(.055,.074,.089,.98); f:SetBackdropBorderColor(.29,.44,.48)
    local top=CreateFrame("Frame",nil,f)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(35); top:EnableMouse(true)
    top:RegisterForDrag("LeftButton")
    top:SetScript("OnDragStart",function() f:StartMoving() end)
    top:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    label(top,16,9,250,18):SetText("HandCaster")
    local close=CreateFrame("Button",nil,top,"UIPanelCloseButton")
    close:SetPoint("RIGHT",-5,0); close:SetScript("OnClick",function() f:Hide() end)
    tinsert(UISpecialFrames,"HandCasterEditor")
    E.deviceButtons={}
    for i,id in ipairs(H.layoutOrder) do
        E.deviceButtons[i]=button(f,14+(i-1)*150,39,146,H.layouts[id].name,function()
            H.db.layout=id; selectKey(H.layouts[id].keys[1].id); validateTransfer(); save(true)
        end)
    end
    E.mode=button(f,618,39,206,"",function()
        H.db.mode=H.db.mode=="dynamic" and "fixed" or "dynamic"; save(true)
    end)
    E.layerButtons={}
    for i,l in ipairs(H.layers) do
        E.layerButtons[i]=button(f,14+(i-1)*102,72,98,l.name,function()
            E.layer=i; E.confirm=nil; E.notice=""; refresh()
        end)
    end
    E.deck=CreateFrame("Frame",nil,f)
    E.deck:SetPoint("TOP",f,"TOP",0,-104)
    E.selection=label(f,16,303,810,14)
    E.mapping=button(f,14,329,113,"Capture input",beginCapture)
    E.confirmInput=button(f,131,329,110,"Confirm input",function()
        if E.proposal then
            local ok,why=H.map(E.id,E.proposal)
            if ok then E.proposal=nil end
            save(ok,why)
        end
    end)
    button(f,245,329,102,"Clear input",function() E.proposal=nil; save(H.map(E.id,nil)) end)
    E.move=button(f,352,329,160,"",function()
        local keys={false}
        for _,m in ipairs(H.movement) do keys[#keys+1]=m[1] end
        save(H.setMovement(E.id,cycle(keys,H.record(E.id).move or false) or nil))
    end)
    button(f,517,329,112,"Reset control",function() confirmClear("control") end)
    button(f,634,329,107,"Clear layer",function() confirmClear("layer") end)
    E.drop=button(f,14,362,188,"Drop action here",function() drop(E.id) end)
    E.drop:SetScript("OnReceiveDrag",function() drop(E.id) end)
    button(f,206,362,110,"Clear action",function() save(H.put(E.id,E.layer,nil)) end)
    E.transferButtons={}
    for i,kind in ipairs({"copy","move","swap"}) do
        E.transferButtons[i]=button(f,321+(i-1)*100,362,96,kind,function() transfer(kind) end)
    end
    button(f,625,362,116,"Cancel transfer",function() E.transfer=nil; say("") end)
    E.detail=label(f,16,397,808,12)
    E.enabled=button(f,14,431,105,"",function() H.db.enabled=not H.db.enabled; save(true) end)
    E.lock=button(f,123,431,128,"",function() H.db.locked=not H.db.locked; save(true) end)
    E.palm=button(f,255,431,128,"",function() H.db.palm=not H.db.palm; save(true) end)
    E.visible=button(f,387,431,151,"",function()
        if H.db.mode=="fixed" then
            local _,p=currentSettings(); p.shown[E.layer]=not p.shown[E.layer]; save(true)
        end
    end)
    E.bg=button(f,542,431,138,"",function()
        local s=currentSettings(); s.background=not s.background; save(true)
    end)
    button(f,684,431,140,"Reset positions",function()
        H.resetPositions(); save(true)
    end)
    E.scale=button(f,14,462,150,"",function()
        local s=currentSettings(); s.scale=cycle({0.55,0.7,0.85,1,1.15,1.3,1.5},s.scale); save(true)
    end)
    E.opacity=button(f,168,462,150,"",function()
        local s=currentSettings(); s.opacity=cycle({0.4,0.6,0.8,1},s.opacity); save(true)
    end)
    E.inactive=button(f,322,462,184,"",function()
        H.db.inactive=cycle({0.35,0.52,0.7,0.85,1},H.db.inactive); save(true)
    end)
    E.status=label(f,16,506,808,13)
    E.status:SetTextColor(.64,.92,.87)
    buildCapture(f)
end

refresh=function()
    if not E.frame or not E.frame:IsShown() then return end
    local layout,inputs,records=H.current()
    if not layout.byID[E.id] then E.id=layout.keys[1].id end
    local k=layout.byID[E.id]
    local r=records[E.id] or {}
    local s,p=currentSettings()
    E.frame:SetScale(math.min(1,UIParent:GetWidth()/854,UIParent:GetHeight()/586))
    for i,id in ipairs(H.layoutOrder) do E.deviceButtons[i]:SetEnabled(id~=H.db.layout) end
    for i,b in ipairs(E.layerButtons) do b:SetEnabled(i~=E.layer) end
    E.mode:SetText(H.db.mode=="dynamic" and "View: changing device" or "View: simultaneous layers")
    local size=math.min(806/layout.width,192/layout.height)
    E.deck:SetSize(layout.width*size,layout.height*size)
    for i,key in ipairs(layout.keys) do
        local b=E.keys[i]
        if not b then
            b=H.makeTile(E.deck,false)
            b:SetScript("OnClick",function(self)
                if GetCursorInfo() then drop(self.key.id)
                else selectKey(self.key.id); refresh() end
            end)
            b:SetScript("OnReceiveDrag",function(self) drop(self.key.id) end)
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnDragStart",function(self)
                if not GetCursorInfo() and H.record(self.key.id)[E.layer] then
                    E.dragSource=self.key.id
                end
            end)
            b:SetScript("OnDragStop",function(self)
                local from=E.dragSource
                E.dragSource=nil
                if not from then return end
                for _,dest in ipairs(E.keys) do
                    if dest:IsShown() and MouseIsOver(dest) then
                        local ok,why=H.transfer(from,E.layer,dest.key.id,E.layer,"swap")
                        if ok then selectKey(dest.key.id) end
                        save(ok,why)
                        break
                    end
                end
            end)
            E.keys[i]=b
        end
        b.key=key; H.placeTile(b,E.deck,key,size)
        local rec=records[key.id] or {}
        H.paintAction(b,rec[E.layer])
        b.symbol:SetText(rec.move and H.moves[rec.move][3] or "")
        if key.id==E.id then b.border:SetColorTexture(.43,1,.83,1); b.fill:SetColorTexture(.12,.32,.30,1)
        else b.border:SetColorTexture(.28,.36,.40,1); b.fill:SetColorTexture(.11,.14,.17,1) end
    end
    for i=#layout.keys+1,#E.keys do E.keys[i]:Hide() end
    E.selection:SetText(k.label.."   /   "..H.layers[E.layer].name.."     Input: "..(inputs[k.id] or "unmapped").."     Action: "..H.actionLabel(r[E.layer]))
    E.confirmInput:SetEnabled(E.proposal~=nil)
    E.move:SetText("Move: "..(r.move and H.moves[r.move][2] or "none"))
    E.enabled:SetText(H.db.enabled and "HUD: on" or "HUD: off")
    E.lock:SetText(H.db.locked and "Position: locked" or "Position: unlocked")
    E.palm:SetEnabled(layout.family=="tartarus"); E.palm:SetText(H.db.palm and "Palm rest: on" or "Palm rest: off")
    E.visible:SetEnabled(H.db.mode=="fixed"); E.visible:SetText(p.shown[E.layer] and "Layer view: shown" or "Layer view: hidden")
    E.bg:SetText(s.background and "Housing: shown" or "Housing: hidden")
    E.scale:SetText(("View size: %.0f%%"):format(s.scale*100))
    E.opacity:SetText(("View opacity: %.0f%%"):format(s.opacity*100))
    E.inactive:SetText(("Inactive opacity: %.0f%%"):format(H.db.inactive*100))
    local detail=k.pair and "Map a unique diagonal input, or leave it unmapped when the pad sends its two cardinal inputs." or
        "Map the physical input, then drop a spell, item, or macro on its cell. Unlock positions to drag a HUD header."
    E.detail:SetText(detail)
    for i,kind in ipairs({"copy","move","swap"}) do
        local active=E.transfer and E.transfer.kind==kind
        E.transferButtons[i]:SetEnabled(not E.transfer or active)
        E.transferButtons[i]:SetText(active and "Apply "..kind or kind:gsub("^%l",string.upper))
    end
    E.status:SetText(E.notice~="" and E.notice or "An assigned input reserves every modifier combination. Empty layers do nothing.")
end
function H.openEditor(id,layer)
    if not H.db then return end
    if not E.frame then build() end
    if id then selectKey(id) end
    if layer then E.layer=layer end
    E.frame:Show(); refresh()
end
H.refreshEditor=refresh
H.cancelCapture=cancelCapture
