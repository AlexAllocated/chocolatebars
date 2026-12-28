local _,H=...
local ui,L=H.ui,H.L
H.buttonAppearanceHelp=L("Adjust key labels on all bars and button borders in minimal styles. Each device can override individual settings.")
local resetGlobal=L("Restore the original setting for this control.")
local resetDevice=L("Use the Global setting for this control again.")
local borderHelp=L("Borders follow the flavor's key shape. Only Outlined slots has a border by default. Actions only keeps empty keys hidden.")
local outlineHelp=L("Choose the dark outline around key labels. Automatic follows the artwork.")
local defaultColor=L("Default")
local layerHelp=L("Choose Default for a shared label color, or select a layer to give it its own color in every stance.")
local resetLayer=L("Remove the color override for this layer.")
local weights={[0]=L("Off"),L("Thin"),L("Regular"),L("Thick")}
local outlines={[0]=weights[0],weights[2],weights[3]}

-- The same controls serve the Global page and the selected device. Each
-- reset removes just that choice, even when its value matches its parent.
function H.buildButtonOptions(parent,x,y,width,perDevice,slider,menu)
    local root=CreateFrame("Frame",nil,parent)
    root:SetPoint("TOPLEFT",x,-y); root:SetSize(width,273)
    local panel={root=root,controls={},resets={}}
    root:SetScript("OnHide",function()
        H.closeButtonColor()
        panel.layer=nil
    end)
    local updates={}
    local function device() if perDevice then return H.db.layout end end
    local function target(key) if key=="labelColor" then return panel.layer end end
    local function save(key,value) H.setButtonChoice(device(),key,value,target(key)) end
    local function palette()
        return ui.flavorPalette(H.flavorValue(nil,nil,device())) or ui.palette
    end
    local function group(top,height,title)
        local frame=CreateFrame("Frame",nil,root)
        frame:SetPoint("TOPLEFT",0,-top); frame:SetSize(width,height)
        ui.rect(frame,0,0,width,height,"deep"):SetAlpha(.65)
        ui.rect(frame,0,0,2,height,"accent","BORDER"):SetAlpha(.85)
        local header=ui.text(frame,15,2,width-28,24,14,"accent",title)
        ui.fitLine(header,14,true)
        return frame
    end
    local labels=group(0,151,L("Key labels"))
    local borders=group(159,114,L("Minimal styles"))
    local function register(parent,key,control,top,update)
        panel.controls[key]=control
        local reset=ui.button(parent,width-42,top,30,28,"",function()
            H.closeButtonColor()
            save(key,nil)
        end,"quiet")
        ui.image(reset,"StudioReplay.blp",7,6,16,16)
        ui.help(reset,L("Reset this control"),function()
            return target(key) and resetLayer or perDevice and resetDevice or resetGlobal
        end)
        panel.resets[key]=reset
        updates[key]=function(style)
            reset:SetEnabled(H.buttonChoice(device(),key,target(key))~=nil)
            update(style)
        end
    end
    local function track(frame,key,title,lo,hi,step,read,help,format)
        local box=CreateFrame("Frame",nil,frame)
        box:SetPoint("TOPLEFT",0,-25); box:SetSize(width-38,38)
        local sync,control=slider(box,0,title,lo,hi,step,function()
            return read(H.buttonStyle(device()))
        end,function(value)
            save(key,math.floor(value+.5))
        end,help,{format=format,compact=true})
        register(frame,key,control,30,function() sync() end)
    end
    track(labels,"labelSize",L("Label size"),75,150,5,function(style) return style.labelSize or 100 end,
        L("Scale the key text without changing cooldowns or stack counts."),function(v) return ("%d%%"):format(v) end)
    track(borders,"borderWidth",L("Border thickness"),0,3,1,function(style)
        return style.borderWidth or (H.presentation(device())=="outlined" and 2 or 0)
    end,borderHelp,function(v) return weights[math.floor(v+.5)] end)

    -- Keep the layer, its color and its reset together on one line.
    local layerX=math.floor(width*.31)
    local colorX=math.floor(width*.62)
    local function fixedMouse()
        local id=device()
        return id and H.layouts[id].mouse and not H.db.views[id].follow
    end
    local scope=ui.button(labels,layerX,69,colorX-layerX-5,29,"",function(button)
        H.closeButtonColor()
        local style=H.buttonStyle(device())
        local items={}
        for i=0,fixedMouse() and 1 or #H.layers do
            local layer=i>0 and i or nil
            local label=H.buttonLabel(style,layer)
            items[#items+1]={layer and H.layers[layer].name or defaultColor,function()
                panel.layer=layer
                H.refreshEditor()
            end,layer==panel.layer,help=layerHelp,swatch=label.labelRGB or palette().hotkeyInk}
        end
        menu(button,items)
    end,"dropdown",layerHelp)
    scope.field="labelLayer"
    panel.controls.labelLayer=scope
    local function field(frame,top,title,fn,help,dropdown,layered)
        local left=layered and colorX or math.floor(width*.49)
        local caption=ui.text(frame,16,top,(layered and layerX or left)-22,29,13,"ink",title)
        ui.fitLine(caption,13)
        local b=ui.button(frame,left,top,width-left-49,29,"",fn,dropdown and "dropdown" or "quiet")
        ui.help(b,title,help); ui.helpLabel(caption,b)
        return b
    end
    local function color(frame,key,title,rgbKey,role,help)
        local layered=key=="labelColor"
        local function choose()
            H.closeButtonColor()
            local id,layer=device(),target(key)
            local owner=id and H.db.views[id] or H.db
            local before=H.buttonChoice(id,key,layer)
            local function edit(hex)
                if owner==(id and H.db.views[id] or H.db) then H.setButtonChoice(id,key,hex,layer) end
            end
            local rgb=H.buttonLabel(H.buttonStyle(id),layer)[rgbKey] or palette()[role]
            if not H.pickButtonColor(rgb,edit,function() edit(before) end) then
                H.feedback(L("The color picker is unavailable. Close any open color picker and try again."),false)
            end
        end
        local button=field(frame,69,title,choose,help,false,layered)
        ui.rect(button,10,5,19,19,"line","ARTWORK")
        local swatch=button:CreateTexture(nil,"OVERLAY")
        swatch:SetPoint("TOPLEFT",11,-6); swatch:SetSize(17,17)
        button.caption:ClearAllPoints(); button.caption:SetPoint("TOPLEFT",34,0); button.caption:SetPoint("BOTTOMRIGHT",-5,0)
        register(frame,key,button,69,function(style)
            if layered then
                scope:Label(panel.layer and H.layers[panel.layer].name or defaultColor)
                style=H.buttonLabel(style,panel.layer)
            end
            swatch:SetColorTexture(unpack(style[rgbKey] or palette()[role]))
            button:Label(style[key] and "#"..style[key] or L("Automatic"))
        end)
    end
    color(labels,"labelColor",L("Label color"),"labelRGB","hotkeyInk",L("Choose a text color that stands out against your ability icons."))
    color(borders,"borderColor",L("Border color"),"borderRGB","hudMuted",borderHelp)
    local outline=field(labels,108,L("Text outline"),function(button)
        local choice=H.buttonChoice(device(),"labelOutline")
        local items={{perDevice and L("Inherited from Global") or L("Automatic"),function() save("labelOutline",nil) end,choice==nil,help=outlineHelp}}
        for index=0,2 do
            items[#items+1]={outlines[index],function() save("labelOutline",index) end,choice==index,help=outlineHelp}
        end
        menu(button,items)
    end,outlineHelp,true)
    outline.field="labelOutline"
    register(labels,"labelOutline",outline,108,function(style) outline:Label(outlines[style.labelOutline] or L("Automatic")) end)
    if not perDevice then
        ui.text(root,2,280,width-4,56,12,"muted",borderHelp)
    end
    function panel.refresh()
        if fixedMouse() and panel.layer~=1 then panel.layer=nil end
        local style=H.buttonStyle(device())
        for _,refresh in pairs(updates) do refresh(style) end
    end
    return panel
end

function H.refreshButtonOptions()
    local e=H.editor
    if not e.ready or not e.panel:IsVisible() then return end
    local panel=e.page=="buttons" and e.studio.buttonOptions or e.buttonOptions
    if panel and panel.root:IsVisible() then panel.refresh() end
end
