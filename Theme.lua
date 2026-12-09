local _,H=...
local ui={}
H.ui=ui
ui.media="Interface\\AddOns\\HandCaster\\Media\\"
ui.gold={.90,.76,.52}
ui.ink={.95,.91,.84}
ui.muted={.70,.69,.68}
ui.line={.28,.26,.24}
ui.surface={.16,.16,.175}
ui.deep={.085,.09,.105}
function ui.rect(parent,x,y,w,h,color,layer)
    local t=parent:CreateTexture(nil,layer or "BACKGROUND")
    t:SetPoint("TOPLEFT",x,-y); t:SetSize(w,h); t:SetColorTexture(unpack(color))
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
    t:SetTextColor(unpack(color or ui.ink)); t:SetText(text or "")
    return t
end
function ui.box(parent,x,y,w,h,color)
    local f=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    f:SetPoint("TOPLEFT",x,-y); f:SetSize(w,h)
    ui.surfaceFrame(f,color); return f
end
function ui.surfaceFrame(f,color)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    f:SetBackdropColor(unpack(color or ui.deep)); f:SetBackdropBorderColor(unpack(ui.line))
end
function ui.setDirection(texture,index)
    local col,row=index%4,math.floor(index/4)
    texture:SetTexCoord(col/4,(col+1)/4,row/2,(row+1)/2)
end
function ui.button(parent,x,y,w,h,title,fn,style)
    local b=CreateFrame("Button",nil,parent)
    b:SetPoint("TOPLEFT",x,-y); b:SetSize(w,h)
    b.bg=ui.rect(b,0,0,w,h,ui.surface)
    b.edge=ui.rect(b,0,h-1,w,1,ui.line,"BORDER")
    b.caption=ui.text(b,6,0,w-12,h,13,ui.ink,title,"CENTER")
    b.bg:ClearAllPoints(); b.bg:SetAllPoints()
    b.edge:ClearAllPoints(); b.edge:SetPoint("BOTTOMLEFT"); b.edge:SetPoint("BOTTOMRIGHT"); b.edge:SetHeight(1)
    b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",5,0); b.caption:SetPoint("BOTTOMRIGHT",-5,0)
    if style=="dropdown" then
        b.caret=b:CreateTexture(nil,"ARTWORK")
        b.caret:SetTexture(ui.media.."DropdownCaret")
        b.caret:SetSize(12,12); b.caret:SetPoint("RIGHT",-10,0)
        b.caption:ClearAllPoints()
        b.caption:SetPoint("TOPLEFT",8,0); b.caption:SetPoint("BOTTOMRIGHT",-28,0)
    end
    function b:Label(value) self.caption:SetText(value) end
    function b:Tone(active)
        self.selected=active
        local primary=style=="primary"
        local bg=primary and {.73,.59,.39} or active and {.23,.20,.17} or style=="quiet" and {.11,.115,.13} or ui.surface
        local fg=primary and {.08,.075,.07} or active and ui.gold or ui.ink
        self.bg:SetColorTexture(unpack(bg)); self.caption:SetTextColor(unpack(fg))
        self.edge:SetColorTexture(unpack((active or primary) and ui.gold or ui.line))
    end
    b:Tone(false)
    b:SetScript("OnEnter",function(self) self.bg:SetColorTexture(unpack(style=="primary" and {.87,.72,.50} or {.27,.25,.23})) end)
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
        b.caption:Hide(); b.bg:Hide(); b.edge:Hide()
    end
    b.switch:SetTexture(ui.media..(state and enabled and "ToggleOn" or "ToggleOff"))
    b:SetAlpha(enabled and 1 or .35)
end
