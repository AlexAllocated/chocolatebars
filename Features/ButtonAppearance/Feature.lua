local _, H = ...
-- Only explicit choices are saved. An absent field follows Global, then
-- the artwork's own default. Projections are replaced, never edited in place.
local fields={borderWidth=true,borderColor=true,labelSize=true,labelColor=true,labelOutline=true}
local styles={}
local function normalize(key,v)
    if key=="borderColor" or key=="labelColor" then
        if type(v)=="string" and #v==6 and v:match("^%x+$") then return v:upper() end
    elseif type(v)=="number" and v==v then
        if key=="labelSize" then return math.max(75,math.min(150,math.floor(v/5+.5)*5)) end
        return math.max(0,math.min(key=="borderWidth" and 3 or 2,math.floor(v+.5)))
    end
end

local function validLayer(layer)
    return type(layer)=="number" and H.layers[layer]~=nil
end

local function clean(owner)
    local values=owner.buttonAppearance
    if type(values)=="table" then
        local colors=values.layerColors
        for key,v in pairs(values) do values[key]=fields[key] and normalize(key,v) or nil end
        if type(colors)=="table" then
            for layer,v in pairs(colors) do colors[layer]=validLayer(layer) and normalize("labelColor",v) or nil end
            if next(colors) then values.layerColors=colors end
        end
        if next(values) then return end
    end
    owner.buttonAppearance=nil
end

function H.loadButtonStyles(account)
    styles={}
    clean(account)
    for id,group in pairs(account.views) do if H.layouts[id] then clean(group) end end
end

function H.buttonChoice(device,key,layer)
    local owner=device and H.db.views[device] or H.db
    local values=owner.buttonAppearance
    if layer then return values and values.layerColors and values.layerColors[layer] end
    return values and values[key]
end

local function rgb(hex)
    if hex then return {tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255} end
end

-- The layer number is the exact chord on display. An inherited action
-- still takes its label from that chord, even in a different stance.
function H.buttonLabel(style,layer)
    return style.layers[layer] or style
end

-- Isolated samples use the same color conversion and layer projection as
-- the HUD, without borrowing a device or writing to its cached style.
function H.projectButtonStyle(choice)
    local style={layers={}}
    for key in pairs(fields) do style[key]=choice(key) end
    style.borderRGB=rgb(style.borderColor)
    style.labelRGB=rgb(style.labelColor)
    for layer=1,#H.layers do
        local hex=choice("labelColor",layer)
        if hex then style.layers[layer]={labelColor=hex,labelRGB=rgb(hex)} end
    end
    return style
end

function H.buttonStyle(device)
    local owner=device and H.db.views[device] or H.db
    if not styles[owner] then
        local uniform=device and H.buttonChoice(device,"labelColor")
        styles[owner]=H.projectButtonStyle(function(key,layer)
            local explicit=H.buttonChoice(device,key,layer)
            -- A device-wide color takes precedence over Global's per-layer colors.
            if explicit or not device or layer and uniform then return explicit end
            return H.buttonChoice(nil,key,layer)
        end)
    end
    return styles[owner]
end

H.registerFeature({
    name = "ButtonAppearance", depends = { "Devices" },
    start = function(f)
        function H.setButtonChoice(device,key,value,layer)
            if not fields[key] or device and not H.db.views[device] then return false end
            if layer~=nil and (key~="labelColor" or not validLayer(layer)) then return false end
            local v=normalize(key,value)
            if value~=nil and not v or v==H.buttonChoice(device,key,layer) then return false end
            local owner=device and H.db.views[device] or H.db
            local values=owner.buttonAppearance or {}
            if layer then
                local colors=values.layerColors or {}
                colors[layer]=v
                values.layerColors=next(colors) and colors or nil
            else
                values[key]=v
            end
            owner.buttonAppearance=next(values) and values or nil
            styles[owner]=nil
            if not device then
                for id,group in pairs(H.db.views) do
                    if H.layouts[id] and not H.buttonChoice(id,key) and not H.buttonChoice(id,key,layer) then
                        styles[group]=nil
                    end
                end
            end
            if InCombatLockdown() then H.pending=true end
            f:Changed("style")
            return true
        end
        f:Own(function()
            H.closeButtonColor()
            H.setButtonChoice=nil
            styles={}
        end)
    end,
})
