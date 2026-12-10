local _,H=...
local ui=H.ui
ui.media="Interface\\AddOns\\HandCaster\\Media\\"
function ui.rect(parent,x,y,w,h,color,layer)
    local t=parent:CreateTexture(nil,layer or "BACKGROUND")
    t:SetPoint("TOPLEFT",x,-y); t:SetSize(w,h); ui.paint(t,"SetColorTexture",color)
    return t
end
function ui.image(parent,name,x,y,w,h,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    t:SetPoint("TOPLEFT",x,-y); t:SetSize(w,h); t:SetTexture(ui.media..name)
    return t
end
function ui.text(parent,x,y,w,h,size,color,text,align)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    t:SetPoint("TOPLEFT",x,-y); t:SetSize(w,h)
    t:SetFont(STANDARD_TEXT_FONT,size,""); t:SetJustifyH(align or "LEFT"); t:SetJustifyV("MIDDLE")
    ui.paint(t,"SetTextColor",color or "ink"); t:SetText(text or "")
    return t
end
function ui.box(parent,x,y,w,h,color)
    local f=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    f:SetPoint("TOPLEFT",x,-y); f:SetSize(w,h)
    ui.surfaceFrame(f,color); return f
end
function ui.surfaceFrame(f,color)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    ui.paint(f,"SetBackdropColor",color or "deep"); ui.paint(f,"SetBackdropBorderColor","line")
end
function ui.tooltipLine(text,role,wrap)
    local color=ui.palette[role]
    GameTooltip:AddLine(text,color[1],color[2],color[3],wrap)
end
function ui.setDirection(texture,index,role)
    ui.paint(texture,"SetVertexColor",role or "hudSecondary")
    local col,row=index%4,math.floor(index/4)
    texture:SetTexCoord(col/4,(col+1)/4,row/2,(row+1)/2)
end
function ui.button(parent,x,y,w,h,title,fn,style)
    local b=CreateFrame("Button",nil,parent)
    b:SetPoint("TOPLEFT",x,-y); b:SetSize(w,h)
    b.bg=ui.rect(b,0,0,w,h,"surface")
    b.edge=ui.rect(b,0,h-1,w,1,"line","BORDER")
    b.caption=ui.text(b,6,0,w-12,h,13,"ink",title,"CENTER")
    b.bg:ClearAllPoints(); b.bg:SetAllPoints()
    b.edge:ClearAllPoints(); b.edge:SetPoint("BOTTOMLEFT"); b.edge:SetPoint("BOTTOMRIGHT"); b.edge:SetHeight(1)
    b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",5,0); b.caption:SetPoint("BOTTOMRIGHT",-5,0)
    if style=="dropdown" then
        b.caret=b:CreateTexture(nil,"ARTWORK")
        b.caret:SetTexture(ui.media.."DropdownCaret")
        ui.paint(b.caret,"SetVertexColor","ink")
        b.caret:SetSize(12,12); b.caret:SetPoint("RIGHT",-10,0)
        b.caption:ClearAllPoints()
        b.caption:SetPoint("TOPLEFT",8,0); b.caption:SetPoint("BOTTOMRIGHT",-28,0)
    end
    function b:Label(value) self.caption:SetText(value) end
    function b:Tone(active)
        self.selected=active
        local primary=style=="primary"
        local bg=primary and "primary" or active and "selected" or style=="quiet" and "quiet" or "surface"
        ui.paint(self.bg,"SetColorTexture",bg)
        ui.paint(self.caption,"SetTextColor",primary and "onPrimary" or active and "accent" or "ink")
        ui.paint(self.edge,"SetColorTexture",(active or primary) and "accent" or "line")
    end
    b:Tone(false)
    b:SetScript("OnEnter",function(self) ui.paint(self.bg,"SetColorTexture",style=="primary" and "primaryHover" or "hover") end)
    b:SetScript("OnLeave",function(self) self:Tone(self.selected) end)
    b:SetScript("OnDisable",function(self) self:SetAlpha(.43) end)
    b:SetScript("OnEnable",function(self) self:SetAlpha(1); self:Tone(self.selected) end)
    b:SetScript("OnClick",fn)
    return b
end
function ui.controlName(k,family)
    if family=="tartarus" then
        if k.id:match("^K%d+$") then return "Key "..k.label end
        local names={WU="Wheel up",WD="Wheel down",WC="Wheel click",THUMB="Thumb button"}
        if names[k.id] then return names[k.id] end
        return "D-pad "..k.label
    end
    if k.id:match("^NUMPAD") then return "Numpad "..k.label end
    return k.label
end


function ui.toggle(b,state,enabled)
    if not b.switch then
        b.switch=b:CreateTexture(nil,"ARTWORK"); b.switch:SetPoint("RIGHT",-4,0); b.switch:SetSize(40,20)
        b.switchThumb=b:CreateTexture(nil,"ARTWORK",nil,1)
        b.switchThumb:SetTexture(ui.media.."ToggleThumb"); b.switchThumb:SetSize(12,12)
        b.caption:Hide(); b.bg:Hide(); b.edge:Hide()
    end
    b.switch:SetTexture(ui.media..(state and "ToggleOn" or "ToggleOff"))
    ui.paint(b.switch,"SetVertexColor",state and "accent" or "white")
    b.switchThumb:ClearAllPoints(); b.switchThumb:SetPoint("CENTER",b.switch,"CENTER",state and 9.4 or -9.4,0)
    ui.paint(b.switchThumb,"SetVertexColor",state and "onPrimary" or "hudMuted")
    b:SetAlpha(enabled and 1 or .35)
end
