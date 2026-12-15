local addon,H=...
local L=H.L
local ui=H.ui
ui.media="Interface\\AddOns\\"..addon.."\\Media\\"
-- Adjacent pieces share subpixel coordinates. Rounding the two textures
-- separately can expose the background at fractional UI or bar scales.
function ui.smoothTexture(texture)
    if texture.SetSnapToPixelGrid then
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
    end
end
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
    local color=ui.paletteFor(GameTooltip:GetOwner())[role]
    GameTooltip:AddLine(text,color[1],color[2],color[3],wrap)
end
-- Keep Blizzard's tooltip tied to the hovered control, even when a dropdown
-- reuses its rows or a dialog disappears without a mouse-leave event.
local helpOwner
local function hideHelp(frame)
    if helpOwner~=frame then return end
    helpOwner=nil
    if GameTooltip:GetOwner()==frame then GameTooltip:Hide() end
end
local function showHelp(frame)
    local body=frame.helpText
    if type(body)=="function" then body=body(frame) end
    if not body then hideHelp(frame); return end
    local title=frame.helpTitle
    if type(title)=="function" then title=title(frame) end
    title=title or frame.caption:GetText()
    if GameTooltip:GetOwner()~=frame or not GameTooltip:IsShown() then
        GameTooltip:SetOwner(frame,"ANCHOR_RIGHT")
    elseif helpOwner==frame and frame.lastHelpTitle==title and frame.lastHelpText==body then
        return
    end
    helpOwner=frame
    frame.lastHelpTitle,frame.lastHelpText=title,body
    GameTooltip:SetText(title)
    GameTooltip:AddLine(body,1,1,1,true)
    GameTooltip:Show()
end
function ui.refreshHelp(keysOnly)
    if keysOnly and not (helpOwner and helpOwner.feedbackMarks) then return end
    if helpOwner and GameTooltip:IsShown() and GameTooltip:GetOwner()==helpOwner then showHelp(helpOwner) end
end
function ui.help(frame,title,body)
    if not frame.helpText then
        if frame.SetMotionScriptsWhileDisabled then frame:SetMotionScriptsWhileDisabled(true) end
        frame:HookScript("OnEnter",showHelp)
        frame:HookScript("OnLeave",hideHelp)
        frame:HookScript("OnHide",hideHelp)
    end
    frame.helpTitle,frame.helpText=title,body
    return frame
end
-- Hovering a setting's label or percentage shows the same help as its control.
function ui.helpLabel(label,control)
    label:SetMouseMotionEnabled(true)
    label:SetScript("OnEnter",function() showHelp(control) end)
    label:SetScript("OnLeave",function() hideHelp(control) end)
end
function ui.setDirection(texture,index,role)
    ui.paint(texture,"SetVertexColor",role or "hudSecondary")
    local col,row=index%4,math.floor(index/4)
    texture:SetTexCoord(col/4,(col+1)/4,row/2,(row+1)/2)
end
function ui.button(parent,x,y,w,h,title,fn,style,help)
    local b=CreateFrame("Button",nil,parent)
    b:SetPoint("TOPLEFT",x,-y); b:SetSize(w,h)
    b.bg=ui.rect(b,0,0,w,h,"surface")
    b.edge=ui.rect(b,0,h-1,w,1,"line","BORDER")
    b.caption=ui.text(b,6,0,w-12,h,13,"ink",title,"CENTER")
    b.bg:ClearAllPoints(); b.bg:SetAllPoints()
    b.edge:ClearAllPoints(); b.edge:SetPoint("BOTTOMLEFT"); b.edge:SetPoint("BOTTOMRIGHT"); b.edge:SetHeight(1)
    b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",5,0); b.caption:SetPoint("BOTTOMRIGHT",-5,0)
    local navigation=style=="tab" or style=="section"
    if style=="tab" then
        b.edge:SetHeight(2)
    elseif style=="section" then
        b.caption:ClearAllPoints(); b.caption:SetPoint("TOPLEFT",15,0); b.caption:SetPoint("BOTTOMRIGHT",-6,0)
        b.caption:SetJustifyH("LEFT")
        b.edge:ClearAllPoints(); b.edge:SetPoint("TOPLEFT"); b.edge:SetPoint("BOTTOMLEFT"); b.edge:SetWidth(2)
    elseif style=="dropdown" then
        b.caret=b:CreateTexture(nil,"ARTWORK")
        b.caret:SetTexture(ui.media.."DropdownCaret")
        ui.paint(b.caret,"SetVertexColor","ink")
        b.caret:SetSize(12,12); b.caret:SetPoint("RIGHT",-10,0)
        b.caption:ClearAllPoints()
        b.caption:SetPoint("TOPLEFT",8,0); b.caption:SetPoint("BOTTOMRIGHT",-28,0)
    end
    function b:Label(value)
        self.caption:SetText(value)
        if H.locale~="enUS" and H.locale~="enGB" and self.caption.GetUnboundedStringWidth then
            local room=self.caption:GetWidth()
            if room>0 then
                self.caption:SetFont(STANDARD_TEXT_FONT,13,"")
                local width=self.caption:GetUnboundedStringWidth()
                if width>room then
                    self.caption:SetFont(STANDARD_TEXT_FONT,math.max(10,math.floor(13*room/width)),"")
                end
            end
        end
    end
    b:Label(title)
    function b:Tone(active)
        self.selected=active
        if navigation then
            self.bg:SetAlpha(style=="section" and active and .45 or 0)
            self.edge:SetShown(active)
        end
        local primary=style=="primary"
        local bg=primary and "primary" or active and "selected" or style=="quiet" and "quiet" or "surface"
        ui.paint(self.bg,"SetColorTexture",bg)
        ui.paint(self.caption,"SetTextColor",primary and "onPrimary" or active and "accent" or "ink")
        ui.paint(self.edge,"SetColorTexture",(active or primary) and "accent" or "line")
    end
    b:Tone(false)
    b:SetScript("OnEnter",function(self)
        if self:IsEnabled() then
            if navigation then self.bg:SetAlpha(.5) end
            ui.paint(self.bg,"SetColorTexture",style=="primary" and "primaryHover" or "hover")
        end
    end)
    b:SetScript("OnLeave",function(self) self:Tone(self.selected) end)
    b:SetScript("OnDisable",function(self) self:SetAlpha(.43) end)
    b:SetScript("OnEnable",function(self) self:SetAlpha(1); self:Tone(self.selected) end)
    b:SetScript("OnClick",fn)
    if help then ui.help(b,nil,help) end
    return b
end
function ui.controlName(k,family)
    if family=="tartarus" then
        if k.id=="K31" then return L("Thumbstick press (31)") end
        if k.id:match("^K%d+$") then return H.F("Key {1}",k.label) end
        local names={WU=L("Wheel up"),WD=L("Wheel down"),WC=L("Wheel click"),THUMB=L("Thumb button")}
        if names[k.id] then return names[k.id] end
        return H.F("D-pad {1}",k.label)
    end
    if k.id:match("^NUMPAD") then return H.F("Numpad {1}",k.label) end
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
