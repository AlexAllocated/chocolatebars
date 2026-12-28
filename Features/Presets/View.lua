local _,H=...
local L,ui=H.L,H.ui
local W,HEIGHT,CW,CH=796,728,372,248
-- One fixed loadout for all four samples. These are inert textures, never
-- spells from the player's bars, secure buttons or live cooldown targets.
local icons={
    "spell_nature_rejuvenation","spell_nature_healingtouch","spell_arcane_starfire","spell_nature_stoneclawtotem",false,
    "ability_druid_ferociousbite",false,"spell_nature_starfall","spell_nature_resistnature",false,
    false,false,false,"spell_nature_tranquility","ability_druid_catform",
    "spell_nature_faeriefire",false,"spell_nature_stranglevines","spell_nature_lightning",false,
}
local moves={W="MOVEFORWARD",A="STRAFELEFT",S="MOVEBACKWARD",D="STRAFERIGHT"}
local function sample(key,i)
    if key.sector then return end
    local move=moves[key.id]
    if move then return nil,move end
    return icons[(i-1)%#icons+1] or nil
end

local function preview(card,entry)
    local values=entry.values
    local style=H.projectButtonStyle(function(key,layer) return values[layer or key] or nil end)
    local mode=values.artwork=="left" and "wrapped" or values.artwork
    local deck=CreateFrame("Frame",nil,card)
    ui.registerDevice(deck)
    local art=H.makeDeviceArt(deck,true)
    art.root=deck
    art.styles={[0]={mode=mode,side="left"}}
    local wrapped=mode=="wrapped"
    local caption=ui.text(art.titleGroup,0,0,140,20,13,wrapped and "wrapperInk" or "hudInk")
    if mode=="unwrapped" then art.sampleRail=ui.rect(art.titleGroup,0,0,1,20,"rail") end
    local tiles={}
    card.art,card.tiles=art,tiles
    function card:Paint(layer,id,palette)
        local layout=H.layouts[id]
        if layout.mouse and not H.hasChocolateArtwork(mode) then layout=layout.minimal end
        style.mappedKeyLabels,style.emptyKeyLabels=layout.family~="tartarus",true
        -- Keep the full device, foil and raised title inside the sample.
        -- Keypads use their single complete mold including the thumb keys.
        local cuff=wrapped and (layout.mouse or layout.family=="tartarus") and H.samplerCuff or 0
        local head=values.titleBars=="always" and H.wrapperHeaderHeight or 0
        local height=H.deviceHeight(layout,false,mode)
        local units=math.min(27,(CW-36)/(layout.wrapWidth+cuff),162/(height+head))
        local width=layout.wrapWidth*units
        deck:SetSize(width,height*units)
        deck:ClearAllPoints()
        deck:SetPoint("CENTER",self,"TOP",cuff*units/2,-121-head*units/2)
        art.previewLayoutID,art.previewPalette=id,palette
        H.deviceArt(deck,art,layout,units)
        caption:SetShown(head>0)
        if head>0 then
            local seam=(layout.seam or 0)*units
            local inset=seam+(wrapped and layout.rows and 14 or 7)
            local room=layout.dockPitch*units
            if art.sampleRail then
                art.sampleRail:ClearAllPoints()
                art.sampleRail:SetPoint("TOPLEFT",deck,"TOPLEFT",seam,head*units)
                art.sampleRail:SetSize(room,20)
            end
            caption:ClearAllPoints()
            caption:SetPoint("TOPLEFT",deck,"TOPLEFT",inset,head*units-1)
            H.fitWrapperTitle(caption,H.layers[layer].name,room-24,wrapped)
        end
        for i,key in ipairs(layout.keys) do
            local tile=tiles[i]
            if not tile then
                tile=H.makeTile(deck,false,nil,style)
                tiles[i]=tile
            end
            local icon,move=sample(key,i)
            if icon then tile.icon:SetTexture("Interface\\Icons\\"..icon) end
            tile.icon:SetShown(icon~=nil)
            tile.cellDevice,tile.input,tile.displayLayer=id,key.profileInput or key.label,layer
            H.placeTile(tile,deck,key,units,layer,mode)
            H.styleTile(tile,icon,move,false,false)
        end
        for i=#layout.keys+1,#tiles do tiles[i]:Hide() end
    end
end

local function details(card,entry)
    local v=entry.values
    local artwork={left=L("Left wrapped"),unwrapped=L("Unwrapped"),keycaps=L("Keycaps only"),outlined=L("Outlined slots")}
    local labels=L("Automatic")
    if v[1] then
        local swatches={}
        for layer=1,#H.layers do swatches[layer]="|cff"..v[layer].."■|r" end
        labels=table.concat(swatches," ")
    end
    local rows={
        {L("Bar artwork"),artwork[v.artwork]},
        {L("Title bars"),v.titleBars=="hover" and L("Show on hover") or L("Always show")},
        {L("Animate wrapper peels"),v.wrapperAnimations and L("Enabled") or L("Disabled")},
        {L("Label size"),(v.labelSize or 100).."%"},
        {L("Label color"),labels},
        {L("Text outline"),v.labelOutline==2 and L("Thick") or L("Automatic")},
        {L("Border thickness"),v.borderWidth and L("Thin").."  |cff"..v.borderColor.."#"..v.borderColor.."|r" or L("Automatic")},
    }
    local panel=ui.box(card,10,36,CW-20,170,"deep")
    for i,row in ipairs(rows) do
        local y=5+(i-1)*23
        ui.fitLine(ui.text(panel,10,y,161,22,12,"muted",row[1]),12)
        ui.fitLine(ui.text(panel,176,y,166,22,12,"ink",row[2],"RIGHT"),12)
    end
    panel:Hide()
    return panel
end

local function makeCard(frame,entry,i)
    local card=CreateFrame("Button",nil,frame,"BackdropTemplate")
    card:SetSize(CW,CH)
    card:SetPoint("TOPLEFT",20+((i-1)%2)*(CW+12),-141-math.floor((i-1)/2)*(CH+12))
    ui.surfaceFrame(card,"panel")
    local sample=ui.rect(card,10,36,CW-20,170,"deep","BORDER")
    sample:SetAlpha(.83)
    card.title=ui.heading(card,14,3,208,30,entry.title)
    card.expand=ui.button(card,CW-136,6,126,25,L("Details"),nil,"quiet")
    local text=ui.text(card,12,208,CW-24,36,13,"ink",entry.description,"CENTER")
    text:SetWordWrap(true)
    card.details=details(card,entry)
    card:SetScript("OnEnter",function() ui.paint(card,"SetBackdropBorderColor","accent") end)
    card:SetScript("OnLeave",function()
        ui.paint(card,"SetBackdropBorderColor",frame.selected==card.id and "accent" or "line")
    end)
    return card
end

function H.createStylePresets(chooser)
    local frame=ui.dialog(UIParent,W,HEIGHT)
    frame:Hide()
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableKeyboard(true)
    frame:SetPropagateKeyboardInput(true)
    H.editor.presetWindow=frame
    local title=ui.heading(frame,20,3,W-40,41,L("Style presets"))
    local intro=ui.text(frame,20,50,426,42,14,"ink",L("Choose a starting style. You can change it anytime."))
    intro:SetWordWrap(true)
    local function paint()
        for i,button in ipairs(frame.layers) do button:Tone(i==frame.previewLayer) end
        for _,card in ipairs(frame.cards) do
            card:Paint(frame.previewLayer,frame.previewDevice,frame.previewPalette)
        end
    end
    frame.layers={}
    ui.fitLine(ui.text(frame,450,55,114,32,12,"muted",L("Preview layer"),"RIGHT"),12)
    for i=1,3 do
        frame.layers[i]=ui.button(frame,574+(i-1)*68,56,64,30,H.layers[i].name,function()
            if chooser.policy.ready(frame) then frame.previewLayer=i; paint() end
        end,"tab")
    end
    function frame.closeMenu()
        if frame.popup then frame.popup:Hide() end
    end
    frame:HookScript("OnHide",frame.closeMenu)
    local function picker(x,title,field,choices)
        ui.fitLine(ui.text(frame,x,96,112,31,13,"muted",title),13)
        local button=ui.button(frame,x+118,96,CW-118,31,"",function(b)
            if not chooser.policy.ready(frame) then return end
            local rows={}
            local function add(name,value,palette)
                local function choose()
                    if not chooser.policy.ready(frame) then return end
                    frame[field]=value
                    b:Label(name)
                    paint()
                end
                rows[#rows+1]={name,choose,frame[field]==value,palette=palette}
            end
            choices(add)
            H.showPreviewMenu(frame,b,rows)
        end,"dropdown")
        button.field=field=="previewPalette" and "theme" or "device"
        return button
    end
    frame.device=picker(20,L("Preview device"),"previewDevice",function(add)
        for _,id in ipairs(H.layoutOrder) do add(H.editorDeviceLabel(id),id) end
        for _,id in ipairs(H.mouseOrder) do add(H.editorDeviceLabel(id),id) end
    end)
    frame.flavor=picker(20+CW+12,L("Preview flavor"),"previewPalette",function(add)
        -- Only concrete flavors. Rolling or favoriting would change saved state.
        for _,palette in ipairs(ui.themeOrder) do add(palette.name,palette,palette) end
    end)
    local function layout()
        for _,card in ipairs(frame.cards) do
            local selected=frame.selected==card.id
            local expanded=frame.expandedPreset==card.id
            local name=card.baseTitle..(card.id=="classic" and " ("..L("Default")..")" or "")
            card.title:SetText((selected and "|TInterface\\Buttons\\UI-CheckBox-Check:16|t " or "")..name)
            ui.fitLine(card.title,16,true)
            ui.paint(card.title,"SetTextColor",selected and "accent" or "ink")
            ui.paint(card,"SetBackdropBorderColor",selected and "accent" or "line")
            ui.paint(card,"SetBackdropColor",selected and "selected" or "panel")
            card.expand:Label(expanded and L("Preview") or L("Details"))
            card.details:SetShown(expanded)
            card.art.deck:SetShown(not expanded)
        end
        frame.apply:SetEnabled(frame.selected~=nil)
    end
    chooser:BindCards(frame,{create=function(entry,i) return makeCard(frame,entry,i) end,preview=preview,layout=layout})
    ui.rect(frame,20,660,W-40,1,"line","ARTWORK")
    local hint=ui.text(frame,20,666,428,54,12,"muted",
        L("Only global appearance changes. Your flavor, mappings, positions and device overrides stay as they are."))
    hint:SetWordWrap(true)
    local function cancel()
        if chooser.policy.ready(frame) and chooser:Dismiss(frame) then frame:Hide() end
    end
    local function apply()
        if chooser:Apply(frame) then frame:Hide() end
    end
    frame.cancel=ui.button(frame,462,676,148,34,L("Cancel"),cancel,"quiet")
    frame.apply=ui.button(frame,620,676,156,34,L("Apply preset"),apply,"primary")
    frame:SetScript("OnKeyDown",function(_,key)
        if not chooser.policy.ready(frame) then return end
        frame:SetPropagateKeyboardInput(true)
        if frame.popup and frame.popup:IsShown() then
            if key=="ESCAPE" then frame:SetPropagateKeyboardInput(false); frame.closeMenu() end
            return
        end
        if H.presetTextInputActive() then return end
        if key=="ESCAPE" then frame:SetPropagateKeyboardInput(false); cancel()
        elseif key=="ENTER" or key=="NUMPADENTER" then frame:SetPropagateKeyboardInput(false); apply()
        elseif chooser:Navigate(frame,key) then frame:SetPropagateKeyboardInput(false) end
    end)
    local function fit()
        frame:SetScale(math.max(.1,math.min(1.15,(UIParent:GetWidth()-24)/W,(UIParent:GetHeight()-24)/HEIGHT)))
    end
    frame:SetScript("OnEvent",function() if frame:IsShown() and not InCombatLockdown() then fit() end end)
    frame:RegisterEvent("UI_SCALE_CHANGED")
    frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    function frame:Present(first)
        title:SetText(first and L("Welcome to ChocolateBars") or L("Style presets"))
        self.cancel:Label(first and L("Keep defaults") or L("Cancel"))
        self:SetPropagateKeyboardInput(true)
        fit()
        self.previewLayer,self.previewDevice,self.previewPalette=1,H.db.layout,ui.palette
        self.device:Label(H.editorDeviceLabel(self.previewDevice))
        self.flavor:Label(self.previewPalette.name)
        paint()
        layout()
        self:Show()
        self:Raise()
    end
    return frame
end
