local _, H = ...
local active

-- WoW has one shared color dialog. Leave it alone if another owner took it.
local function owns(picker,info)
    return picker.swatchFunc==info.swatchFunc
end

function H.closeButtonColor()
    local picker,info=ColorPickerFrame,active
    if info and picker and owns(picker,info) and picker:IsShown() then
        info.cancelFunc()
        picker:Hide()
    end
    active=nil
end

function H.pickButtonColor(rgb,preview,cancel)
    local picker=ColorPickerFrame
    if not (picker and picker.SetupColorPickerAndShow and picker.GetColorRGB) then return false end
    H.closeButtonColor()
    if picker:IsShown() then return false end
    local info={r=rgb[1],g=rgb[2],b=rgb[3],hasOpacity=false}
    local function byte(v) return math.max(0,math.min(255,math.floor(v*255+.5))) end
    -- Setup can fire OnColorSelect before the user makes a choice.
    info.swatchFunc=function()
        if active~=info or not owns(picker,info) or not picker:IsShown() then return end
        local r,g,b=picker:GetColorRGB()
        preview(("%02X%02X%02X"):format(byte(r),byte(g),byte(b)))
    end
    info.cancelFunc=function()
        if active==info and owns(picker,info) then
            active=nil
            cancel()
        end
    end
    picker:SetupColorPickerAndShow(info)
    active=info
    return true
end
