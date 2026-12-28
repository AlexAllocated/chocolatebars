-- Device tree, live preview and layer routing for the ChocolateBars settings window.
local _,H=...
local ui,L=H.ui,H.L
local cream,gold,muted,coffee={1,.94,.83},{1,.84,.56},{.88,.75,.64},{.24,.12,.06}
local order={1,2,3,5,4,6,7,8}
local function position(o,p,x,y,w,h)
    o:ClearAllPoints(); o:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y); o:SetSize(w,h)
end
local function panel(parent,x,y,w,h)
    local f=CreateFrame("Frame",nil,parent)
    position(f,parent,x,y,w,h)
    return f
end
local function texture(p,name,x,y,w,h,layer)
    local t=p:CreateTexture(nil,layer or "BACKGROUND")
    t:SetTexture(ui.media.."Studio"..name..".blp")
    ui.smoothTexture(t)
    position(t,p,x,y,w,h)
    return t
end
local function write(t,text,size,c,heading)
    t:SetText(text or "")
    t:SetTextColor(unpack(c or cream))
    ui.fitLine(t,size,heading)
end
local function text(p,x,y,w,h,s,size,color,align,title)
    local t=p:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    position(t,p,x,y,w,h)
    t:SetJustifyH(align or "LEFT"); t:SetJustifyV("MIDDLE")
    write(t,s,size,color,title)
    return t
end
local function button(s,id,x,y,w,h,caption,fn,style,small,icon,mark,help)
    local b=s.buttons[id]
    if not b then
        b=CreateFrame("Button",nil,s.root)
        b.bg=texture(b,"Field",0,0,w,h)
        b.icon=texture(b,"Controls",0,0,20,20,"ARTWORK")
        b.mark=texture(b,"Caret",0,0,13,13,"ARTWORK")
        b.caption=text(b,0,0,1,1,"",13)
        b.hint=text(b,0,0,1,1,"",12)
        b:SetScript("OnClick",function(self) if self.run then self.run(self) end end)
        b:SetScript("OnEnter",function(self)
            if self:IsEnabled() then
                if self.plate then self.bg:SetVertexColor(1,.9,.77)
                else self.bg:SetTexture(ui.media.."StudioChoice.blp"); self.bg:Show() end
            end
        end)
        b:SetScript("OnLeave",function(self)
            self.bg:SetShown(self.plate~=nil); self.bg:SetVertexColor(1,1,1)
        end)
        ui.help(b,nil,function() if type(b.tip)=="function" then return b.tip() end return b.tip end)
        s.buttons[id]=b
    end
    b.used=true; b:Show(); b:SetEnabled(fn~=nil); b:SetAlpha(fn and 1 or .58)
    b.tip=help; b.run=fn
    position(b,s.root,x,y,w,h)
    position(b.bg,b,0,0,w,h)
    b.plate=style; b.bg:SetShown(style~=nil); b.bg:SetVertexColor(1,1,1)
    if style then b.bg:SetTexture(ui.media.."Studio"..style..".blp") end
    local pad=icon and 43 or 11
    local room=math.max(1,w-pad-(mark and 27 or 8))
    b.icon:SetShown(icon~=nil)
    if icon then
        b.icon:SetTexture(ui.media.."Studio"..icon..".blp")
        position(b.icon,b,12,(h-21)/2,21,21)
    end
    b.mark:SetShown(mark~=nil)
    if mark then
        b.mark:SetTexture(ui.media.."Studio"..mark..".blp")
        position(b.mark,b,w-25,(h-13)/2,13,13)
    end
    local line=small and h*.53 or h
    position(b.caption,b,pad,small and 2 or 0,room,line)
    b.caption:SetJustifyH((icon or small or mark) and "LEFT" or "CENTER")
    write(b.caption,caption,15,style=="Gold" and coffee or style=="Dark" and gold or cream)
    b.hint:SetShown(small~=nil)
    if small then
        position(b.hint,b,pad,line-2,room,h-line-2)
        write(b.hint,small,12,muted)
    end
    return b
end
local function label(s,id,x,y,w,h,str,size,c,align,title)
    local t=s.labels[id]
    if not t then t=text(s.root,x,y,w,h,"",size); s.labels[id]=t end
    t.used=true; t:Show();position(t,s.root,x,y,w,h);t:SetJustifyH(align or "LEFT")
    write(t,str,size,c,title)
    return t
end
local function rule(s,id,x,y,w,h)
    local t=s.rules[id]
    if not t then t=s.root:CreateTexture(nil,"BORDER");t:SetColorTexture(.85,.61,.37,.24);s.rules[id]=t end
    position(t,s.root,x,y,w,h or 1);t:Show();t.used=true
end
local function deviceIcon(d)
    return d.mouse and "Mouse" or d.refill and "Keypad" or "Keyboard"
end
local function home(g,index)
    return H.widgetHome(g,g.widgets[index])
end
local function barName(g,i)
    local n=home(g,i)
    if i==1 then return L("Base bar") end
    return n and H.F("{1} bar",H.layers[n].name) or H.widgetName(i)
end
local function choice(list,value)
    for _,r in ipairs(list) do if r[1]==value then return r[2] end end
end
local function pageSize(s)
    return math.max(0,#s.nav-8)
end
local function tree(s,d,g,fixed)
    local a=s.api
    local page=H.editor.page
    label(s,"devices",21,149,95,38,L("Devices"),15,gold)
    button(s,"add",119,152,161,33,"+ "..L("Add device"),function() s.go("add") end,page=="add" and "Chosen" or "Dark",nil,nil,nil,a.deviceHelp)
    local items={}
    local function add(id,caption,fn,active,hint,icon,tip)
        items[#items+1]={id=id,caption=caption,fn=fn,active=active,hint=hint,icon=icon,tip=tip}
    end
    local selected
    for _,id in ipairs(H.activeDevices()) do
        local layout,profile=H.layouts[id],H.db.views[id]
        local mode,side=H.presentation(id)
        local art=choice(a.artworks,mode=="wrapped" and side or mode)
        local open=id==H.db.layout and page~="add"
        local summary=profile.disabled and L("Disabled") or layout.mouse and not profile.follow and L("All layers") or H.F("Bars  {1}",#profile.widgets)
        add(id,a.name(id),function() s.selectDevice(id) end,open and (page=="device" or page=="buttons"),summary.."  /  "..(art or ""),deviceIcon(layout),a.deviceHelp)
        if open then
            selected=#items
            for i,w in ipairs(g.widgets) do
                if not fixed or i==1 then
                    local title=barName(g,i)
                    local layers=H.widgetLayers(g,w)
                    add("bar"..i,title,function() s.go("bar",i) end,false,fixed and L("All layers") or layers,nil,layers)
                end
            end
            if d.refill then
                add("thumb",L("Thumb bar"),function() s.go("thumb") end,page=="thumb",g.thumbFollow and L("Follow modifiers") or L("Stay on Base"),nil,a.modifierHelp)
            end
            if not fixed and #g.widgets<#H.layers then
                add("addBar","+ "..L("Add bar"),function() s.go("addBar") end,page=="addBar",nil,nil,H.editor.widgetAdd.helpText)
            end
        end
    end
    s.nav=items
    if s.focus and selected then
        local focus=selected
        for index,item in ipairs(items) do if item.active then focus=index end end
        s.scroll=math.max(0,selected-4,focus-8)
    end
    s.focus=nil;s.scroll=math.min(s.scroll or 0,pageSize(s))
    for i=s.scroll+1,math.min(s.scroll+8,#items) do
        local item=items[i]
        local sub=not item.icon
        local y=194+(i-s.scroll-1)*42
        if sub then rule(s,"nest"..i,39,y,1,42) end
        button(s,"nav"..item.id,sub and 49 or 20,y,sub and 231 or 260,42,item.caption,item.fn,
            item.active and "Active" or nil,item.hint,item.icon,item.icon and "Caret" or nil,item.tip)
    end
    if #items>8 then
        button(s,"prev",20,535,126,29,L("Previous"),s.scroll>0 and function() s.scroll=s.scroll-1; H.refreshEditor() end or nil,"Dark")
        button(s,"next",154,535,126,29,L("Next"),s.scroll<pageSize(s) and function() s.scroll=s.scroll+1; H.refreshEditor() end or nil,"Dark")
    end
end


local function drawPreview(s,d,g,inputs,records,reason,topY)
    local count=1
    if d.mouse and g.follow then
        count=0
        for i=1,#g.widgets do if home(g,i) then count=count+1 end end
    end
    local attached=d.refill and (H.thumbMode()=="attached" or H.editor.page=="thumb")
    local layout=d.refill or d
    local head=H.wrapperHeaderHeight
    local width=d.mouse and (12.12+(count-1)*d.width) or layout.wrapWidth+(attached and d.thumbBar.width or 0)
    local height=H.deviceHeight(layout,true)
    if d.refill then width=width+2*H.samplerCuff end
    -- Give the preview the space left by this device's controls. Keep
    -- actions and replay on the same edge even as the device changes.
    local bottomY=H.editor.page=="buttons" and 558 or d.mouse and 464 or 506
    position(s.stage,s.root,322,topY,552,bottomY-topY)
    local scale=math.min((s.stage:GetWidth()-62)/width,(s.stage:GetHeight()-24)/(d.mouse and (d.extras and 9.5 or 8.1) or head+height+.55))/36
    s.stage:Show()
    local entries={}
    for i,w in ipairs(g.widgets) do
        local n=home(g,i)
        if n then entries[#entries+1]={layout,w,n} end
        if not d.mouse or not g.follow then break end
    end
    if attached then entries[2]={d.thumbBar,g.thumb,0} end
    local selected=H.editor.page=="buttons" and s.buttonOptions.layer
    if selected then
        -- For a layered mouse, show the color on the bar owning the chord.
        for _,entry in ipairs(entries) do
            if entry[3]~=0 and (not d.mouse or H.ownsLayer(g,entry[2],selected)) then entry[3]=selected end
        end
    end
    local frames=s.frames
    for i=1,#entries do
        if not frames[i] then
            local deck=CreateFrame("Frame",nil,s.stage)
            ui.registerDevice(deck)
            local art=H.makeDeviceArt(deck,true)
            art.root,art.isSettingsPreview,art.previewKeys=deck,true,{}
            art.titleLabel=ui.text(art.titleGroup,0,0,128,20,14,"wrapperInk","")
            frames[i]=art
        end
    end
    for i,v in ipairs(frames) do
        if i>#entries then
            if v.root:IsShown() then H.clearWrapperPeel(v); v.root:Hide() end
        else
            local shape,w,n=unpack(entries[i])
            if n==0 and H.editor.page=="thumb" then n=H.editor.styleLayer or 0 end
            if n==0 and selected and g.thumbFollow then n=selected end
            local deck=v.root
            if v.layout~=shape or v.settings~=w or v.previewLayer~=n then H.clearWrapperPeel(v) end
            v.settings,v.previewLayer=w,n
            v.devicePreview=true
            -- Show the selected device's defaults on the lead sample even
            -- if its first real bar has a pinned style. Other samples keep
            -- their individual finishes in the multi-mouse preview.
            v.previewDeviceDefaults=(H.editor.page=="device" or H.editor.page=="buttons") and (i==1 or shape.isThumb)
            v.leftBar=d.mouse and frames[i-1] or nil
            v.rightBar=d.mouse and i<count and frames[i+1] or nil
            v.thumbNeighbor=attached and i==1 and frames[2] or nil
            v.refillNeighbor=attached and i==2 and frames[1] or nil
            deck:SetScale(scale)
            local x=d.mouse and (i-1-count/2)*d.width or -(width-(d.refill and 2*H.samplerCuff or 0))/2
            if i==2 and attached then x=x+layout.width end
            local top=d.mouse and (d.extras and -3.05 or -2.4) or (head-height-.28)/2
            H.stopBiteRecoil(v)
            deck:ClearAllPoints(); deck:SetPoint("TOPLEFT",s.stage,"CENTER",x*36-13/scale,-top*36)
            deck:SetSize((shape.wrapWidth or shape.width)*36,height*36);deck:Show()
            ui.showDeviceLayer(deck,n)
            H.deviceArt(deck,v,shape,36,w)
            H.setBarJoins(v,i>1,i<#entries)
        end
    end
    for i,entry in ipairs(entries) do
        local shape,w,n=unpack(entry)
        local v=frames[i]
        local isThumb=n==0
        n=v.previewLayer
        H.updateJoinedWrapper(v)
        local stance=(not d.mouse or g.follow) and (not isThumb or g.thumbFollow) and H.currentStance() or 0
        v.titleLabel:SetShown(v.paperHeader and true or false)
        local px=((shape.seam or .14)+(v.tornLeft and 1.1 or .10))*36
        position(v.titleLabel,v.root,px,3-head*36,shape.width*36-px,22)
        H.fitWrapperTitle(v.titleLabel,isThumb and L("Thumb bar") or H.layerName(n,stance),shape.width*36-px-8,true)
        s.api.paintKeys(inputs,records,shape.keys,v.root,v.previewKeys,math.max(1,n),stance,v.artworkMode)
        if not isThumb then H.refreshWrapperPeel(v,reason) end
    end
    s.count=count
    local b=button(s,"replay",828,bottomY-44,38,36,"",function()
        if InCombatLockdown() then H.editor.notice=L("Wrapper previews are available after combat.");H.refreshEditor();return end
        H.replayBarPreview(frames[1])
        for i=2,s.count do H.carton(frames[i],"replay") end
    end,"Dark",nil,nil,nil,H.editor.previewReplay.helpText)
    b.helpTitle=H.editor.previewReplay.helpTitle
    b.icon:Show(); b.icon:SetTexture(ui.media.."StudioReplay.blp");position(b.icon,b,9,8,20,20)
    b:SetFrameLevel(s.stage:GetFrameLevel()+24)
end

local function row(s,id,y,str)
    label(s,id,322,y,232,36,str,15)
    rule(s,id,322,y+40,552)
end
local function options(s,id,y,str,items,current,change,help)
    row(s,id,y,str)
    local b=button(s,id,566,y,308,35,choice(items,current) or current,function(owner)
        local rows={}
        for _,v in ipairs(items) do
            rows[#rows+1]={v[2],function() change(v[1]) end,current==v[1],help=v[3]}
        end
        s.api.menu(owner,rows)
    end,"Field",nil,nil,"Caret",help)
    b.field=id
end
local function toggles(s,id,y,str,selected,change,help)
    row(s,id,y,str)
    for index,name in ipairs({L("Stay on Base"),L("Follow modifiers")}) do
        local yes=index==2
        button(s,id..index,566+(index-1)*155,y,153,35,name,function()
            change(yes); s.api.saved(true)
        end,selected==yes and "Gold" or "Dark",nil,nil,nil,help)
    end
end
local function status(s,id,x,y,enabled,fn,help)
    button(s,id,x,y,126,34,enabled and L("Enabled") or L("Disabled"),fn,enabled and "Chosen" or "Dark",nil,nil,enabled and "Tick" or nil,help)
end
local function toggle(s,id,y,str,value,fn,help)
    row(s,id,y,str)
    status(s,id,748,y,value,fn,help)
end
local function keyLabels(s,g,y)
    button(s,"buttonAppearance",322,y,228,35,L("Button appearance"),function() s.go("buttons") end,
        "Dark",nil,nil,"Caret",H.buttonAppearanceHelp)
    rule(s,"labels",322,y+40,552)
    local function choice(field,x,caption,help)
        local on=g[field]
        button(s,field,x,y,151,35,caption,function()
            g[field]=not g[field]
            s.api.saved(true)
        end,on and "Chosen" or "Dark",nil,nil,on and "Tick" or nil,help)
    end
    choice("mappedKeyLabels",566,L("Mapped keys"),L("Show the key label alongside abilities, movement arrows and shortcuts on this device."))
    choice("emptyKeyLabels",723,L("Empty keys"),L("Show the key label when the current layer has no action on that key."))
end
local function heading(s,compact,name)
    label(s,"title",322,72,compact and 340 or 418,39,name,23,cream,nil,true)
    rule(s,"title",322,120,552)
end
local function styleField(s,art,x,y,width,small)
    local id=art and "art" or "flavor"
    local info=s.api.styleInfo(art)
    local b=button(s,id,x,y,width,36,info.name,s.api.styleMenu,"Field",small and info.status or nil,nil,"Caret",info.help)
    b.field=art and "artwork" or "theme"
end
local function stylePair(s)
    label(s,"flavor",322,132,268,22,L("Flavor"),14,gold)
    label(s,"art",606,132,268,22,L("Bar artwork"),14,gold)
    styleField(s,false,322,155,268,true)
    styleField(s,true,606,155,268,true)
end
local function thumbTarget(s,g)
    local e=H.editor
    local n=e.styleLayer
    local b=button(s,"target",668,75,206,34,n and H.F("{1} layer",H.layers[n].name) or L("Whole bar"),function(owner)
        local function pick(layer)
            e.styleLayer=layer; H.refreshEditor()
        end
        local rows={{L("Whole bar"),function() pick(nil) end,not n}}
        for i,layer in ipairs(H.layers) do
            rows[#rows+1]={H.F("{1} layer",layer.name),function() pick(i) end,n==i}
        end
        s.api.menu(owner,rows)
    end,"Field",nil,nil,"Caret",e.styleTarget.helpText)
    b.field="target"
end
local function mapButton(s,x,y,w)
    button(s,"keys",x,y,w,35,L("Key mappings"),s.openMappings,"Gold",nil,nil,nil,H.editor.controlTab.helpText)
end
local function device(s,d,g,inputs,records,reason)
    local a=s.api
    local id=H.db.layout
    local thumb=H.editor.page=="thumb"
    heading(s,thumb,thumb and L("Thumb bar") or a.name(id))
    local previewTop=292
    if thumb then
        if g.thumbFollow then thumbTarget(s,g) end
        stylePair(s)
        options(s,"position",196,L("Thumb bar"),{{"attached",L("Attached right")},{"detached",L("Detached")},{"hidden",L("Hidden")}},
            H.thumbMode(),function(v) H.editor.notice=H.setThumbMode(v) or ""; H.refreshEditor() end,H.editor.thumbMode.helpText)
        toggles(s,"thumbFollow",243,L("Modifier keys"),g.thumbFollow==true,function(v) g.thumbFollow=v end,a.modifierHelp)
    else
        status(s,"enable",748,75,not g.disabled,function() H.setDeviceEnabled(id,g.disabled); a.saved(true) end,a.deviceHelp)
        stylePair(s)
        if d.mouse then
            local sides,inUse={},{}
            for _,active in ipairs(H.activeDevices()) do inUse[active]=true end
            for _,key in ipairs(H.mouseOrder) do
                if key==id or not inUse[key] then sides[#sides+1]={key,a.name(key),a.mouseHelp} end
            end
            options(s,"plates",196,L("Side buttons"),sides,id,function(key) s.change(key,"replace") end,a.mouseHelp)
            toggles(s,"follow",243,L("Modifier keys"),g.follow==true,function(v) g.follow=v end,a.modifierHelp)
            button(s,"mirror",322,475,268,33,L("Mirror mouse"),function() g.mirror=not g.mirror;a.saved(true) end,
                g.mirror and "Chosen" or "Dark",nil,nil,g.mirror and "Tick" or nil,a.mouseHelp)
            button(s,"extras",606,475,268,33,L("Wheel and extras"),function() g.extras=not g.extras;a.saved(true) end,
                g.extras and "Chosen" or "Dark",nil,nil,g.extras and "Tick" or nil,a.extraHelp)
        elseif d.refill then
            if H.layouts[id].compact then
                toggle(s,"wheel",201,L("Show keypad wheel"),g.wheel~=false,function() g.wheel=g.wheel==false;a.saved(true) end,H.editor.wheelToggle.helpText)
            end
        else
            options(s,"keyboard",196,L("Keyboard layout"),a.keyboards,H.db.keyboardLayout,function(code)
                H.setPreference("keyboardLayout",H.useKeyboardLayout(code));H.editor.transfer=nil;a.saved(true)
            end,H.editor.keyboardLayout.helpText)
        end
        local labelY=d.mouse and 289 or d.refill and not H.layouts[id].compact and 196 or 243
        local extra=H.outerKeyLabel(id)
        if extra then
            label(s,"extendedCaption",322,241,414,20,extra,15)
            label(s,"extendedWarning",322,261,414,18,a.extendedWarning,12,gold)
            status(s,"extendedKeys",748,243,g.extendedKeys,a.toggleExtended,a.extendedWarning)
            rule(s,"extendedKeys",322,283,552)
            labelY=289
        end
        keyLabels(s,g,labelY)
        previewTop=labelY+49
    end
    drawPreview(s,d,g,inputs,records,reason,previewTop)
    if thumb then
        button(s,"done",322,524,160,35,L("Back"),function() s.go("device") end,"Dark")
    else
        if #H.activeDevices()>1 then
            button(s,"remove",322,524,182,35,L("Remove device"),function() s.change(id,"remove") end,nil,nil,nil,nil,a.deviceHelp)
        end
        button(s,"change",514,524,171,35,L("Change device"),function(b) a.deviceMenu(b,"replace") end,"Dark",nil,nil,nil,a.deviceHelp)
    end
    mapButton(s,697,524,177)
end


local function addBar(s,g)
    local e=H.editor
    heading(s,false,L("Add bar"))
    label(s,"hint",322,133,552,48,L("Assign a modifier layer to show this bar on the HUD."),15,muted)
    label(s,"route",322,194,552,31,L("Resting layer"),16,gold)
    for i,n in ipairs(order) do
        local owner=H.barIndexForLayer(g,n)
        button(s,"layer"..n,322+284*((i-1)%2),232+math.floor((i-1)/2)*55,268,49,H.layers[n].name,n~=1 and function()
            local w=H.addWidget(H.db.layout)
            H.toggleWidgetLayer(g,w,n)
            e.page=nil; e.tab="bars"; e.barPage="style"; e.widgetIndex=#g.widgets
            s.api.saved(true)
        end or nil,"Dark",barName(g,owner),nil,n~=1 and "Plus" or nil,e.widgetLayerLabel.helpText)
    end
    button(s,"done",714,524,160,35,L("Back"),function() s.go("device") end,"Dark")
end
local function add(s)
    heading(s,false,L("Add device"))
    local active={}
    for _,id in ipairs(H.activeDevices()) do active[id]=true end
    local count=0
    for _,list in ipairs({H.layoutOrder,H.mouseOrder}) do
        for _,id in ipairs(list) do
            local d=H.layouts[id]
            button(s,"pick"..id,322+284*(count%2),135+math.floor(count/2)*60,268,53,s.api.name(id),function()
                if active[id] then s.selectDevice(id) else s.change(id,"add") end
            end,active[id] and "Chosen" or "Dark",nil,deviceIcon(d),active[id] and "Tick" or "Plus",
                d.mouse and s.api.mouseHelp or s.api.deviceHelp)
            count=count+1
        end
    end
end

function H.settingsBrand(parent)
    local home=CreateFrame("Button",nil,parent)
    position(home,parent,14,9,214,36)
    ui.image(home,"AddonIcon.tga",20,1,34,34)
    home.arrow=text(home,0,0,17,36,"<",16,gold,"CENTER")
    local name=text(home,59,0,155,36,"ChocolateBars",17,cream,nil,true)
    home:SetScript("OnEnter",function() name:SetTextColor(unpack(gold)) end)
    home:SetScript("OnLeave",function() name:SetTextColor(unpack(cream)) end)
    return home
end

function H.buildStudio(parent,api)
    local e=H.editor
    local root=CreateFrame("Frame",nil,parent)
    position(root,parent,0,0,900,575)
    root:SetScale(.8)
    local s={api=api,root=root,buttons={},labels={},rules={},frames={},focus=true}
    s.stage=panel(root,322,291,552,176)
    s.stage:SetClipsChildren(true)
    local stageArt=texture(s.stage,"Stage",0,0,552,176)
    stageArt:ClearAllPoints(); stageArt:SetAllPoints(s.stage)
    local rail=panel(root,10,190,280,342)
    rail:EnableMouseWheel(true)
    rail:SetScript("OnMouseWheel",function(_,delta)
        local pos=math.max(0,math.min(pageSize(s),(s.scroll or 0)-delta))
        if pos~=s.scroll then s.scroll=pos; H.refreshEditor() end
    end)
    local function stop()
        for _,v in ipairs(s.frames) do
            if v.root:IsShown() then H.clearWrapperPeel(v);v.root:Hide() end
        end
        s.stage:Hide()
    end
    root:SetScript("OnHide",stop)
    function s.go(page,index,layer)
        api.close(); e.notice=""; e.styleLayer=layer
        e.widgetIndex=index or 1; s.focus=true
        if page=="bar" then
            e.barPage="style"
            api.tab("bars")
            return
        end
        e.page=page; e.tab="devices"
        H.refreshEditor()
    end
    function s.openMappings()
        local thumb=e.page=="thumb"
        local d=H.current()
        e.mappingOrigin={layout=H.db.layout,page=e.page,index=e.widgetIndex,layer=e.styleLayer}
        if thumb then e.id=d.thumbBar.keys[1].id
        elseif d.byID[e.id] and d.byID[e.id].fixedThumb then e.id=d.keys[1].id end
        e.fingerLayer=nil
        e.layer=thumb and (e.styleLayer or 1) or home(H.db.views[H.db.layout],e.widgetIndex) or 1
        api.tab("controls")
    end
    function s.selectDevice(id)
        H.focusDevice(id); s.go("device")
    end
    function s.change(id,mode)
        if H.changeDevice(id,mode) then
            e.page="device";e.widgetIndex=1;e.styleLayer=nil;s.focus=true;api.saved(true)
        end
    end
    function s.draw(d,inputs,records,reason)
        local g=H.db.views[H.db.layout]
        local fixed=d.mouse and not g.follow
        if not g.widgets[e.widgetIndex] or (e.page=="thumb" and not d.refill) or
           (fixed and (e.page=="addBar" or e.widgetIndex>1)) then e.page="device"; e.widgetIndex=1 end
        local pools={s.buttons,s.labels,s.rules}
        for _,pool in ipairs(pools) do for _,item in pairs(pool) do item.used=false end end
        tree(s,d,g,fixed)
        if e.page~="device" and e.page~="thumb" and e.page~="buttons" then stop() end
        if s.buttonOptions then s.buttonOptions.root:SetShown(e.page=="buttons") end
        if e.page=="buttons" then
            heading(s,true,L("Button appearance"))
            button(s,"done",714,75,160,34,L("Back"),function() s.go("device") end,"Dark",nil,nil,nil,api.deviceHelp)
            s.buttonOptions=s.buttonOptions or H.buildButtonOptions(root,322,129,552,true,api.slider,api.menu)
            s.buttonOptions.refresh()
            drawPreview(s,d,g,inputs,records,reason,411)
        elseif e.page=="addBar" then addBar(s,g)
        elseif e.page=="add" then add(s)
        else device(s,d,g,inputs,records,reason) end
        for _,pool in ipairs(pools) do for _,item in pairs(pool) do if not item.used then item:Hide() end end end
    end
    return s
end

