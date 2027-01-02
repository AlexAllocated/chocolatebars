local addon,H=...
local L=H.L
local ui=H.ui
ui.media="Interface\\AddOns\\"..addon.."\\Media\\"
ui.compactMedia=ui.media.."Compact\\"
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
-- Relief and glyph masks are neutral. Register their tint with the same
-- live palette as the window text, including pooled and hidden controls.
local finishes={
    Cabinet="line",Head="surface",Rail="deep",Panel="panel",Stage="line",
    Choice="hover",Chosen="accent",Active="accent",Gold="primary",Field="line",Dark="line",
}
function ui.studioTexture(t,kind)
    t:SetTexture(ui.media.."Studio"..kind..".blp")
    ui.paint(t,"SetVertexColor",finishes[kind] or "accent")
end
function ui.image(parent,name,x,y,w,h,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    t:SetPoint("TOPLEFT",x,-y); t:SetSize(w,h)
    local kind=name:match("^Studio(%a+)%.blp$")
    if kind then ui.studioTexture(t,kind) else t:SetTexture(ui.media..name) end
    return t
end
function ui.text(parent,x,y,w,h,size,color,text,align)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    t:SetPoint("TOPLEFT",x,-y); t:SetSize(w,h)
    t:SetFont(STANDARD_TEXT_FONT,size,""); t:SetJustifyH(align or "LEFT"); t:SetJustifyV("MIDDLE")
    ui.paint(t,"SetTextColor",color or "ink"); t:SetText(text or "")
    return t
end
-- Settings headings use the wrapper typeface when it has the required glyphs.
-- Fit against the actual font and available space, including translated labels.
function ui.fitLine(t,n,heading)
    local cjk=H.locale=="koKR" or H.locale=="zhCN" or H.locale=="zhTW"
    local face=heading and not cjk and ui.media.."Fonts\\DejaVuSerif-Bold.ttf" or STANDARD_TEXT_FONT
    t:SetFont(face,n,"")
    t:SetWordWrap(false)
    t:SetShadowOffset(0,0)
    if t.GetUnboundedStringWidth and t:GetWidth()>1 then
        local raw=t:GetUnboundedStringWidth()
        if raw>t:GetWidth() then t:SetFont(face,math.max(10,math.floor(n*t:GetWidth()/raw)),"") end
    end
end
function ui.heading(parent,x,y,w,h,title)
    local t=ui.text(parent,x,y,w,h,18,"ink",title)
    ui.fitLine(t,18,true)
    return t
end
function ui.box(parent,x,y,w,h,color)
    local f=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    f:SetPoint("TOPLEFT",x,-y); f:SetSize(w,h)
    ui.surfaceFrame(f,color); return f
end
function ui.dialog(parent,w,h)
    local card=ui.box(parent,0,0,w,h,"deep")
    card:ClearAllPoints(); card:SetPoint("CENTER",parent,"CENTER",0,0)
    card:EnableMouse(true)
    ui.image(card,"StudioPanel.blp",1,1,w-2,h-2,"BORDER"):SetPoint("BOTTOMRIGHT",-1,1)
    ui.image(card,"StudioHead.blp",1,1,w-2,46,"BORDER")
    ui.rect(card,15,47,w-30,1,"line","ARTWORK"):SetAlpha(.5)
    return card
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
    -- An icon-only control may have no caption, or an empty FontString
    -- whose GetText returns nil. GameTooltip:SetText requires a title.
    if not title or title=="" then title=frame.caption and frame.caption:GetText() end
    if not title or title=="" then title="ChocolateBars" end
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
-- Blizzard recycles the candy menu's rows and releases attached textures.
-- Our own dropdown rows keep their chips when reused for a different menu.
local swatchRoles={"chocolateColor","wrapperColor","accent"}
function ui.flavorSwatches(row,palette,inset)
    if not palette then
        if row.swatches then
            for _,chip in pairs(row.swatches) do chip:Hide() end
        end
        return 0
    end
    for i,role in ipairs(swatchRoles) do
        local chip
        if row.AttachTexture then
            chip=row:AttachTexture()
        else
            row.swatches=row.swatches or {}
            chip=row.swatches[role] or row:CreateTexture(nil,"ARTWORK")
            row.swatches[role]=chip
            chip:ClearAllPoints()
            chip:Show()
        end
        chip:SetSize(11,12)
        chip:SetPoint("RIGHT",-inset-9-(#swatchRoles-i)*13,0)
        chip:SetColorTexture(unpack(palette[role]))
    end
    return 46
end

-- The bundled font includes the die and both hearts in every locale.
-- Pooled rows can switch between either action as favorites change.
local actionFont
function ui.flavorAction(button,glyph)
    if not actionFont then
        actionFont=CreateFont("ChocolateBarsFlavorAction")
        actionFont:SetFont(ui.media.."Fonts\\DejaVuSans-Bold.ttf",18,"")
    end
    local marked,roll
    glyph:SetFontObject(actionFont)
    glyph:SetAllPoints(button)
    glyph:SetJustifyH("CENTER")
    glyph:SetJustifyV("MIDDLE")
    local function paint(hover)
        local role=roll and "accent" or marked and "secondary" or "muted"
        ui.paint(glyph,"SetTextColor",hover and "ink" or role)
    end
    button:SetScript("OnEnter",function() paint(true) end)
    button:SetScript("OnLeave",function() paint(false) end)
    return function(choice)
        roll=not ui.themes[choice.id]
        marked=H.db.favoriteFlavors[choice.id]
        glyph:SetText(roll and "⚄" or marked and "♥" or "♡")
        paint(false)
        if roll then
            return ui.rerollTip(choice),L("All bars and layers using this option share the new pick.")
        end
        local tip=marked and H.F("Remove {1} from favorites",choice.name) or H.F("Add {1} to favorites",choice.name)
        return tip,L("Favorites are shared across all characters and devices.")
    end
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
    local navigation=style=="tab" or style=="section" or style=="row"
    b.finish=b:CreateTexture(nil,"BACKGROUND",nil,1)
    b.finish:SetAllPoints(b)
    ui.smoothTexture(b.finish)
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
        b.caption:SetPoint("TOPLEFT",10,0); b.caption:SetPoint("BOTTOMRIGHT",-28,0)
        b.caption:SetJustifyH("LEFT")
    end
    function b:Label(value)
        self.caption:SetText(value)
        ui.fitLine(self.caption,13)
    end
    b:Label(title)
    function b:Tone(active)
        self.selected=active
        if navigation then
            self.bg:SetAlpha(style=="section" and active and .3 or 0)
            self.edge:SetShown(active and style~="row")
        end
        if not navigation then self.edge:Hide() end
        local primary=style=="primary"
        local finish=primary and "Gold" or active and "Chosen" or style=="dropdown" and "Field" or "Dark"
        ui.studioTexture(self.finish,finish)
        self.finish:SetAlpha(navigation and (active and .38 or 0) or style=="quiet" and .62 or 1)
        if not navigation then self.bg:SetAlpha(0) end
        local bg=primary and "primary" or active and "selected" or style=="quiet" and "quiet" or "surface"
        ui.paint(self.bg,"SetColorTexture",bg)
        ui.paint(self.caption,"SetTextColor",primary and "onPrimary" or active and "accent" or "ink")
        ui.paint(self.edge,"SetColorTexture",(active or primary) and "accent" or "line")
    end
    b:Tone(false)
    b:SetScript("OnEnter",function(self)
        if self:IsEnabled() then
            self.bg:SetAlpha(navigation and .5 or .85)
            self.finish:SetAlpha(navigation and .35 or .68)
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
    if k.controlName then return k.controlName end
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
        if b.finish then b.finish:Hide() end
    end
    b.switch:SetTexture(ui.media..(state and "ToggleOn" or "ToggleOff"))
    ui.paint(b.switch,"SetVertexColor",state and "accent" or "white")
    b.switchThumb:ClearAllPoints(); b.switchThumb:SetPoint("CENTER",b.switch,"CENTER",state and 9.4 or -9.4,0)
    ui.paint(b.switchThumb,"SetVertexColor",state and "onPrimary" or "hudMuted")
    b:SetAlpha(enabled and 1 or .35)
end
